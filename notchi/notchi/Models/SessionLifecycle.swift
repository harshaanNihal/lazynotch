import Foundation

/// Where an agent runs, merged from each hook's context and "kept once known", as the old per-field setters did.
struct SessionRuntime: Equatable {
    /// Two start times this close are the same process.
    static let processStartTolerance: TimeInterval = 1

    /// The agent's own pid (Claude, Codex or Devin: the session's provider says which).
    var processId: Int?
    /// When that process started (seconds since epoch), read by the store the first time it sees the pid. A different
    /// value later means the pid was reused. Nil when unreadable: the check fails open.
    var processStartedAt: TimeInterval?
    var codexOrigin: CodexOrigin?
    var herdrPaneId: String?
    var terminal: [String: String]?
    /// Raw `CLAUDE_CONFIG_DIR` the session ran with; nil for the default Claude account.
    var claudeConfigDir: String?
    /// The session's Claude config directory on disk; nil when unknown.
    var claudeConfigDirectory: URL?
    /// Resolved once by the store (Claude's derived fallback included).
    var transcriptPath: String?
}

/// How a finished turn ended, kept until the user has seen it (a "new" mark on the creature). Persisted as its raw value.
enum UnseenFinish: String, Codable, Equatable, Sendable {
    case finished, failed
}

/// Everything a transition reads or writes. A value: the reducer returns a new one.
/// The old SessionData mutators live here as `mutating` funcs with an explicit `now:`.
struct SessionLifecycle {
    var task: NotchiTask = .idle
    /// When the session last began waiting on you; nil while it is not waiting.
    var waitingSince: Date?
    var isProcessing = false
    /// Local turn history that feeds the mascot's emotion; no prompt text.
    var turnStartedAt: Date?
    var lastTurnEndedAt: Date?
    var lastTurnWasClean = false
    /// Set when an interactive turn ends while the user is elsewhere; cleared by anything that counts as seeing it
    /// (see `SessionReducer`). While set the creature stays awake. Changes rarely, so it is safe to persist.
    var unseen: UnseenFinish?
    var cleanTurnStreak = 0
    var lastActivity: Date
    var recentEvents: [SessionEvent] = []
    var recentAssistantMessages: [AssistantMessage] = []
    var recentAnswers: [SessionAnswer] = []
    var lastUserPrompt: String?
    var lastUserPromptHasAttachments = false
    var lastUserPromptImageAttachments: [UserPromptImageAttachment] = []
    var lastUserPromptHasOtherAttachments = false
    var promptSubmitTime: Date?
    var permissionMode = "default"
    var pendingQuestions: [PendingQuestion] = []
    var pendingQuestionResponseContext: PendingQuestionResponseContext?
    var runningHelpers: Set<String> = []
    var helperLastSeen: [String: Date] = [:]
    var plan = PlanTracker()
    var touchedFiles: [String: Date] = [:]
    var runtime = SessionRuntime()
    /// Holds `.compacting` against a `.working` write.
    var compactionSignal: CodexCompactionSignal?
    /// Tool-use ids of `git push` / `gh pr` calls that are in flight; their PostToolUse invalidates the PR cache.
    var armedPullRequestTools: Set<String> = []
    var promptBackfillAttempted = false
    /// Fixed at creation, but the reducer reads them: they decide watchers, usage triggers and the transcript revive.
    var cwd: String
    var isInteractive: Bool

    init(cwd: String, isInteractive: Bool = true, lastActivity: Date) {
        self.cwd = cwd
        self.isInteractive = isInteractive
        self.lastActivity = lastActivity
    }

    private static let maxEvents = 20
    private static let maxTouchedFiles = 200
    private static let maxAssistantMessages = 10
    private static let maxAnswers = 5
    static let anonymousHelperPrefix = "anon:"
    /// A helper silent this long is assumed gone when the parent stops; any later event re-adds it.
    static let staleHelperInterval: TimeInterval = 10 * 60

    var isWaitingOnUser: Bool { task == .waiting || !pendingQuestions.isEmpty }

    // MARK: Task and turn

    /// Returns true when the task left `.waiting` for something other than `.sleeping`: the sleep timer must re-arm.
    @discardableResult
    mutating func updateTask(_ newTask: NotchiTask, now: Date) -> Bool {
        if newTask == .working, task == .compacting, hasActiveCompactionSignal {
            lastActivity = now
            return false
        }

        if newTask == .waiting {
            if task != .waiting { waitingSince = now }
        } else {
            waitingSince = nil
        }
        let wasWaiting = task == .waiting
        task = newTask
        lastActivity = now
        return wasWaiting && newTask != .waiting && newTask != .sleeping
    }

    private var hasActiveCompactionSignal: Bool {
        guard isProcessing, let signal = compactionSignal, signal.tokenLimitReached else { return false }
        if let promptSubmitTime, signal.observedAt < promptSubmitTime { return false }
        return true
    }

    mutating func updateProcessingState(isProcessing newValue: Bool, now: Date) {
        if newValue, !isProcessing { turnStartedAt = now; unseen = nil }
        if !newValue, isProcessing { finishTurn(now: now) }
        isProcessing = newValue
        lastActivity = now
    }

    private mutating func finishTurn(now: Date) {
        let started = turnStartedAt ?? .distantPast
        lastTurnWasClean = !recentEvents.contains { $0.status == .error && $0.timestamp >= started }
        cleanTurnStreak = lastTurnWasClean ? cleanTurnStreak + 1 : 0
        lastTurnEndedAt = now
    }

    // MARK: Prompt

    /// Fills the label from the transcript for a session first seen mid-flight; never overrides a live prompt.
    mutating func backfillUserPrompt(_ prompt: String) {
        guard lastUserPrompt == nil else { return }
        lastUserPrompt = String(prompt.trimmingCharacters(in: .whitespacesAndNewlines).prefix(SessionData.storedPromptMaxLength))
    }

    mutating func recordUserPrompt(_ record: PromptRecord, now: Date) {
        if SessionData.isHarnessInjectedPrompt(record.text) {
            promptSubmitTime = now
            lastActivity = now
            compactionSignal = nil
            return
        }
        if let trimmedPrompt = record.text?.trimmingCharacters(in: .whitespacesAndNewlines),
           !trimmedPrompt.isEmpty {
            lastUserPrompt = String(trimmedPrompt.prefix(SessionData.storedPromptMaxLength))
        } else {
            lastUserPrompt = nil
        }
        lastUserPromptHasAttachments = record.hasAttachments
        lastUserPromptImageAttachments = record.imageAttachments
        lastUserPromptHasOtherAttachments = record.hasOtherAttachments
        promptSubmitTime = now
        compactionSignal = nil
        if plan.progress?.isComplete == true { plan = PlanTracker() }
        lastActivity = now
    }

    // MARK: Tools and feed

    mutating func recordPreToolUse(tool: String?, toolInput: [String: Any]?, toolUseId: String?, now: Date) {
        plan.apply(tool: tool, input: toolInput)
        let description = SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
        recentEvents.append(SessionEvent(
            timestamp: now,
            type: "PreToolUse",
            tool: tool,
            status: .running,
            toolUseId: toolUseId,
            description: description
        ))
        trimEvents()
        lastActivity = now
    }

    mutating func noteTouchedFile(_ path: String, at date: Date) {
        guard let resolved = MergeGuard.resolvePath(path, relativeTo: cwd) else { return }
        touchedFiles[resolved] = date
        if touchedFiles.count > Self.maxTouchedFiles {
            let excess = touchedFiles.count - Self.maxTouchedFiles
            for key in touchedFiles.sorted(by: { $0.value < $1.value }).prefix(excess).map(\.key) {
                touchedFiles.removeValue(forKey: key)
            }
        }
    }

    mutating func recordPostToolUse(tool: String?, toolUseId: String?, success: Bool, now: Date) {
        if let toolUseId,
           let index = recentEvents.lastIndex(where: { $0.toolUseId == toolUseId && $0.status == .running }) {
            recentEvents[index].status = success ? .success : .error
        } else {
            recentEvents.append(SessionEvent(
                timestamp: now,
                type: "PostToolUse",
                tool: tool,
                status: success ? .success : .error,
                toolUseId: toolUseId,
                description: nil
            ))
            trimEvents()
        }
        lastActivity = now
    }

    mutating func recordAssistantMessages(_ messages: [AssistantMessage], now: Date) {
        recentAssistantMessages.append(contentsOf: messages)
        while recentAssistantMessages.count > Self.maxAssistantMessages {
            recentAssistantMessages.removeFirst()
        }
        lastActivity = now
    }

    mutating func clearAssistantMessages() {
        recentAssistantMessages = []
    }

    mutating func clearRecentEvents() {
        recentEvents = []
        recentAnswers = []
    }

    mutating func recordAnswer(_ answer: SessionAnswer) {
        recentAnswers.append(answer)
        if recentAnswers.count > Self.maxAnswers {
            recentAnswers.removeFirst(recentAnswers.count - Self.maxAnswers)
        }
    }

    private mutating func trimEvents() {
        while recentEvents.count > Self.maxEvents {
            recentEvents.removeFirst()
        }
    }

    // MARK: Cards

    mutating func setPendingQuestions(
        _ questions: [PendingQuestion],
        responseContext: PendingQuestionResponseContext? = nil,
        now: Date
    ) {
        pendingQuestions = questions
        pendingQuestionResponseContext = responseContext
        lastActivity = now
    }

    /// Returns true when a card was cleared: the sleep timer must re-arm.
    @discardableResult
    mutating func clearPendingQuestions() -> Bool {
        let hadQuestions = !pendingQuestions.isEmpty
        pendingQuestions = []
        pendingQuestionResponseContext = nil
        return hadQuestions
    }

    // MARK: Helpers

    mutating func insertRunningHelper(_ id: String, now: Date, seenAt: Date? = nil) {
        runningHelpers.insert(id)
        helperLastSeen[id] = seenAt ?? now
        lastActivity = now
    }

    mutating func removeRunningHelper(_ id: String, now: Date) {
        runningHelpers.remove(id)
        helperLastSeen[id] = nil
        lastActivity = now
    }

    mutating func clearRunningHelpers() {
        runningHelpers.removeAll()
        helperLastSeen.removeAll()
    }

    /// Background helpers outlive the parent's turn, so Stop only drops ones silent for `staleAfter`.
    mutating func pruneStaleHelpers(now: Date, staleAfter: TimeInterval) {
        for id in runningHelpers where now.timeIntervalSince(helperLastSeen[id] ?? .distantPast) > staleAfter {
            runningHelpers.remove(id)
            helperLastSeen[id] = nil
        }
    }

    // MARK: Runtime

    nonisolated static func isValidProcessId(_ processId: Int) -> Bool {
        processId > 0 && processId <= Int(pid_t.max)
    }

    /// Merges a hook's context into the runtime. Each field is "kept once known", except Claude's config dir,
    /// which every Claude hook restates.
    mutating func mergeRuntime(_ context: ObservedContext, capabilities: ProviderCapabilities) {
        if let processId = context.processId, Self.isValidProcessId(processId) {
            runtime.processId = processId
        }
        // Only Codex hooks report an origin.
        if let origin = context.codexOrigin { runtime.codexOrigin = origin }
        if let paneId = context.herdrPaneId, !paneId.isEmpty { runtime.herdrPaneId = paneId }
        if let terminal = context.terminal, !terminal.isEmpty { runtime.terminal = terminal }
        if capabilities.accounts {
            runtime.claudeConfigDir = context.claudeConfigDir
            runtime.claudeConfigDirectory = SessionData.claudeConfigDirectory(
                transcriptPath: context.reportedTranscriptPath,
                rawConfigDir: context.claudeConfigDir
            )
        }
        if let path = context.transcriptPath?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty {
            runtime.transcriptPath = path
        }
    }

    // MARK: End

    /// What ending or dismissing a session leaves behind. The sleep timer is the runner's to cancel.
    mutating func end() {
        unseen = nil
        isProcessing = false
        plan = PlanTracker()
        clearRunningHelpers()
    }
}
