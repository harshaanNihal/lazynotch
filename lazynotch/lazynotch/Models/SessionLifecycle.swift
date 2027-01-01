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
    /// A Claude Code background session: no terminal of its own, opened with `claude attach`.
    var isBackground = false
    /// The T3 Code thread the session runs in; a delegate's starts with `T3ThreadLineageReader.delegatedThreadPrefix`.
    var t3ThreadId: String?
    /// Set for a session on Devin's servers; its title and pull request come from Devin's API.
    var devinCloud: DevinCloudSessionInfo?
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
    var task: LazyNotchTask = .idle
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
    var earlierTurns: [EarlierTurn] = []
    var lastUserPrompt: String?
    var lastUserPromptHasAttachments = false
    var lastUserPromptImageAttachments: [UserPromptImageAttachment] = []
    var lastUserPromptHasOtherAttachments = false
    var promptSubmitTime: Date?
    var permissionMode = "default"
    var pendingQuestions: [PendingQuestion] = []
    var pendingQuestionResponseContext: PendingQuestionResponseContext?
    /// The request the open card belonged to once its hook stopped waiting: still readable, answered only in the terminal.
    var expiredQuestionRequestId: String?
    /// The helper whose card is pending; nil when the card is the session's own.
    var pendingQuestionHelperId: String?
    /// Helpers (subagents) running inside this session.
    var helpers: [String: Subagent] = [:]
    /// Helpers that finished since the last prompt, kept for the feed.
    var finishedHelpers: [String: Subagent] = [:]
    /// Every helper that finished, with the call that started it. Hooks run as separate processes, so a finished
    /// helper's last tool event can land after its stop; being listed here keeps it from coming back, and gives
    /// it its name again if it is continued after the feed was cleared.
    var finishedHelperSpawns: [String: SubagentSpawn] = [:]
    /// The parent's Agent calls whose helper hasn't reported in yet.
    var pendingHelperSpawns: [SubagentSpawn] = []
    /// Agent calls whose result named their helper before its start event arrived.
    var linkedHelperSpawns: [String: SubagentSpawn] = [:]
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
    /// Restored after a relaunch: what it did meanwhile is unknown and it may be at a permission prompt, so nothing
    /// is typed into it until its own next hook event.
    var isUnconfirmed = false

    init(cwd: String, isInteractive: Bool = true, lastActivity: Date) {
        self.cwd = cwd
        self.isInteractive = isInteractive
        self.lastActivity = lastActivity
    }

    private static let maxEvents = 20
    private static let maxTouchedFiles = 200
    private static let maxAssistantMessages = 10
    private static let maxAnswers = 5
    private static let maxEarlierTurns = 5
    /// A denied or failed Agent call starts no helper, so only Stop would otherwise drain it.
    static let maxPendingHelperSpawns = 32
    private static let maxFinishedHelpers = 32
    static let anonymousHelperPrefix = "anon:"
    /// A helper silent this long is assumed gone when the parent stops; any later event re-adds it.
    static let staleHelperInterval: TimeInterval = 10 * 60

    var isWaitingOnUser: Bool { task == .waiting || !pendingQuestions.isEmpty }

    var runningHelpers: Set<String> { Set(helpers.keys) }

    // MARK: Task and turn

    /// Returns true when the task left `.waiting` for something other than `.sleeping`: the sleep timer must re-arm.
    @discardableResult
    mutating func updateTask(_ newTask: LazyNotchTask, now: Date) -> Bool {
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
        keepTurn()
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

    /// Call before a new prompt replaces this turn.
    private mutating func keepTurn() {
        guard let lastUserPrompt else { return }
        earlierTurns.append(EarlierTurn(id: promptSubmitTime ?? lastActivity, prompt: lastUserPrompt, reply: recentAssistantMessages.last))
        earlierTurns.removeFirst(max(0, earlierTurns.count - Self.maxEarlierTurns))
    }

    // MARK: Tools and feed

    /// Records a tool call in the feed of the helper that made it, or in the session's own (nil).
    mutating func recordPreToolUse(tool: String?, toolInput: [String: Any]?, toolUseId: String?, helperId: String? = nil, now: Date) {
        if helperId == nil { plan.apply(tool: tool, input: toolInput) }
        let event = SessionEvent(
            timestamp: now,
            type: "PreToolUse",
            tool: tool,
            status: .running,
            toolUseId: toolUseId,
            description: SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
        )
        updateEvents(ofHelper: helperId) { $0.append(event) }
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

    mutating func recordPostToolUse(tool: String?, toolInput: [String: Any]? = nil, toolUseId: String?, success: Bool, helperId: String? = nil, now: Date) {
        let status: ToolStatus = success ? .success : .error
        updateEvents(ofHelper: helperId) { events in
            if let toolUseId, let index = events.lastIndex(where: { $0.toolUseId == toolUseId && $0.status == .running }) {
                events[index].status = status
            } else {
                // A provider with no PreToolUse hook (Cursor) has only this event to describe the call.
                events.append(SessionEvent(
                    timestamp: now, type: "PostToolUse", tool: tool, status: status, toolUseId: toolUseId,
                    description: SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
                ))
            }
        }
        lastActivity = now
    }

    /// A finished helper's late events still land in its feed row; an unknown helper's are dropped.
    private mutating func updateEvents(ofHelper helperId: String?, _ update: (inout [SessionEvent]) -> Void) {
        func updateAndTrim(_ events: inout [SessionEvent]) {
            update(&events)
            events.removeFirst(max(0, events.count - Self.maxEvents))
        }
        guard let helperId else { return updateAndTrim(&recentEvents) }
        if helpers[helperId] != nil {
            updateAndTrim(&helpers[helperId]!.events)
        } else if finishedHelpers[helperId] != nil {
            updateAndTrim(&finishedHelpers[helperId]!.events)
        }
    }

    mutating func recordAssistantMessages(_ messages: [AssistantMessage], now: Date) {
        recentAssistantMessages.append(contentsOf: messages)
        while recentAssistantMessages.count > Self.maxAssistantMessages {
            recentAssistantMessages.removeFirst()
        }
        lastActivity = now
    }

    /// A cloud session's newest exchange as Devin's API reports it: the prompt and the replies since, replacing what was shown.
    mutating func showConversation(prompt: String?, replies: [AssistantMessage], now: Date) {
        let trimmed = prompt?.trimmingCharacters(in: .whitespacesAndNewlines)
        lastUserPrompt = trimmed.flatMap { $0.isEmpty ? nil : String($0.prefix(SessionData.storedPromptMaxLength)) }
        let shown = Array(replies.suffix(Self.maxAssistantMessages))
        if shown.map(\.id) != recentAssistantMessages.map(\.id) {
            recentAssistantMessages = shown
            lastActivity = now
        }
    }

    mutating func clearAssistantMessages() {
        recentAssistantMessages = []
    }

    mutating func clearRecentEvents() {
        recentEvents = []
        recentAnswers = []
        finishedHelpers = [:]
    }

    mutating func recordAnswer(_ answer: SessionAnswer) {
        recentAnswers.append(answer)
        if recentAnswers.count > Self.maxAnswers {
            recentAnswers.removeFirst(recentAnswers.count - Self.maxAnswers)
        }
    }

    // MARK: Cards

    mutating func setPendingQuestions(
        _ questions: [PendingQuestion],
        responseContext: PendingQuestionResponseContext? = nil,
        helperId: String? = nil,
        now: Date
    ) {
        pendingQuestions = questions
        pendingQuestionResponseContext = responseContext
        expiredQuestionRequestId = nil
        pendingQuestionHelperId = helperId
        lastActivity = now
    }

    /// Returns true when a card was cleared: the sleep timer must re-arm.
    @discardableResult
    mutating func clearPendingQuestions() -> Bool {
        let hadQuestions = !pendingQuestions.isEmpty
        pendingQuestions = []
        pendingQuestionResponseContext = nil
        expiredQuestionRequestId = nil
        pendingQuestionHelperId = nil
        return hadQuestions
    }

    /// The hook stopped waiting: the card stays readable, but only the terminal can answer it now.
    mutating func expirePendingQuestions() {
        expiredQuestionRequestId = pendingQuestionResponseContext?.requestId
        pendingQuestionResponseContext = nil
    }

    /// A card from before lazyNotch was restarted: readable, and only the terminal can answer it.
    mutating func restoreQuestions(_ questions: [PendingQuestion], callId: String, now: Date) {
        updateTask(.waiting, now: now)
        setPendingQuestions(questions, now: now)
        expiredQuestionRequestId = "restored-\(callId)"
    }

    /// The helper whose card is pending, while it is still running; a card left by a vanished one counts as the session's own.
    var pendingQuestionLiveHelperId: String? {
        pendingQuestionHelperId.flatMap { helpers[$0] == nil ? nil : $0 }
    }

    /// True while a card is pending that `helperId` raised (nil: the session's own agent).
    func isPendingQuestion(ownedBy helperId: String?) -> Bool {
        !pendingQuestions.isEmpty && pendingQuestionLiveHelperId == helperId
    }

    // MARK: Helpers

    /// The running helpers and those that finished since the last prompt, in start order.
    var feedHelpers: [Subagent] {
        (Array(helpers.values) + finishedHelpers.values).sorted { ($0.startedAt, $0.id) < ($1.startedAt, $1.id) }
    }

    /// Tracks a helper without the revival check: tests and the anonymous fallback use it.
    mutating func insertRunningHelper(_ id: String, now: Date, seenAt: Date? = nil) {
        if helpers[id] == nil { helpers[id] = Subagent(id: id, now: now) }
        helpers[id]?.lastSeen = seenAt ?? now
        lastActivity = now
    }

    /// Drops the running helpers without counting them as finished, so any still alive can reappear.
    mutating func clearRunningHelpers() {
        helpers = [:]
        clearHelperSpawns()
    }

    /// Spawns still unmatched when the parent stops never started a helper.
    mutating func clearHelperSpawns() {
        pendingHelperSpawns = []
        linkedHelperSpawns = [:]
    }

    /// Background helpers outlive the parent's turn, so a Stop that doesn't list them only drops ones silent for `staleAfter`.
    mutating func pruneStaleHelpers(now: Date, staleAfter: TimeInterval) {
        for (id, helper) in helpers where now.timeIntervalSince(helper.lastSeen) > staleAfter {
            finishHelper(id, now: now)
        }
    }

    mutating func recordHelperSpawn(toolUseId: String?, type: String?, description: String?) {
        pendingHelperSpawns.append(SubagentSpawn(toolUseId: toolUseId, type: type, description: description))
        pendingHelperSpawns.removeFirst(max(0, pendingHelperSpawns.count - Self.maxPendingHelperSpawns))
    }

    /// Links a parent's Agent call to the helper its result names, fixing a name matched by call order.
    mutating func linkHelperSpawn(toolUseId: String?, helperId: String, type: String?, description: String?) {
        let spawn = SubagentSpawn(toolUseId: toolUseId, type: type, description: description)
        if let toolUseId { pendingHelperSpawns.removeAll { $0.toolUseId == toolUseId } }
        if helpers[helperId] != nil {
            helpers[helperId]?.adopt(spawn)
        } else if finishedHelperSpawns[helperId] != nil {
            // A foreground helper's result lands after it ended.
            finishedHelperSpawns[helperId] = spawn
            finishedHelpers[helperId]?.adopt(spawn)
        } else {
            linkedHelperSpawns[helperId] = spawn
        }
    }

    /// A start event is authoritative, so it also resumes a helper continued under an id that finished before.
    mutating func startHelper(_ id: String, type: String?, description: String? = nil, now: Date) {
        defer { nameHelper(id, description) }
        let finishedSpawn = finishedHelperSpawns.removeValue(forKey: id)
        if var resumed = finishedHelpers.removeValue(forKey: id) {
            resumed.task = .working
            resumed.startedAt = now
            resumed.lastSeen = now
            resumed.finishedAt = nil
            helpers[id] = resumed
            lastActivity = now
            return
        }
        if let finishedSpawn { linkedHelperSpawns[id] = finishedSpawn }
        trackHelper(id, type: type, now: now)
    }

    /// A helper's own event: it is alive and doing `task`. A finished helper stays finished.
    mutating func touchHelper(_ id: String, type: String?, description: String? = nil, task: LazyNotchTask, now: Date) {
        trackHelper(id, type: type, now: now)
        nameHelper(id, description)
        helpers[id]?.task = task
        helpers[id]?.lastSeen = now
        lastActivity = now
    }

    mutating func finishHelper(_ id: String, now: Date) {
        linkedHelperSpawns.removeValue(forKey: id)
        guard var helper = helpers.removeValue(forKey: id) else {
            // A repeated stop, or the first we hear of it.
            if finishedHelperSpawns[id] == nil {
                finishedHelperSpawns[id] = SubagentSpawn(toolUseId: nil, type: nil, description: nil)
            }
            return
        }
        finishedHelperSpawns[id] = SubagentSpawn(toolUseId: helper.spawnToolUseId, type: helper.type, description: helper.description)
        helper.finishedAt = now
        finishedHelpers[id] = helper
        if finishedHelpers.count > Self.maxFinishedHelpers,
           let oldest = finishedHelpers.values.min(by: { ($0.finishedAt ?? .distantPast) < ($1.finishedAt ?? .distantPast) }) {
            finishedHelpers.removeValue(forKey: oldest.id)
        }
        lastActivity = now
    }

    /// Moves tool calls that turned out to be a helper's out of the session's own feed.
    mutating func moveToolCalls(_ toolUseIds: Set<String>, toHelper helperId: String) {
        let moved = recentEvents.filter { $0.toolUseId.map(toolUseIds.contains) ?? false }
        guard !moved.isEmpty, helpers[helperId] != nil || finishedHelpers[helperId] != nil else { return }
        let movedIds = Set(moved.map(\.id))
        recentEvents.removeAll { movedIds.contains($0.id) }
        updateEvents(ofHelper: helperId) { events in
            for event in moved {
                // The call itself may have moved before its result arrived.
                if let index = events.firstIndex(where: { $0.toolUseId == event.toolUseId }) {
                    events[index].status = event.status
                } else {
                    events.append(event)
                }
            }
        }
    }

    /// Keeps only the helpers the provider still reports running, adding any we never saw start.
    mutating func reconcileHelpers(running: [RunningSubagent], now: Date) {
        let runningIds = Set(running.map(\.id))
        for id in helpers.keys where !runningIds.contains(id) {
            finishHelper(id, now: now)
        }
        // The running list can be a moment behind a SubagentStop already handled.
        for reported in running where finishedHelperSpawns[reported.id] == nil {
            if helpers[reported.id] == nil {
                helpers[reported.id] = Subagent(id: reported.id, type: reported.agentType, description: reported.description, now: now)
            } else if helpers[reported.id]?.description == nil {
                helpers[reported.id]?.description = reported.description
            }
        }
    }

    /// A name the helper's own source gives it, for when no Agent call named it.
    private mutating func nameHelper(_ id: String, _ description: String?) {
        guard let description, helpers[id] != nil, helpers[id]?.description == nil else { return }
        helpers[id]?.description = description
    }

    private mutating func trackHelper(_ id: String, type: String?, now: Date) {
        guard helpers[id] == nil, finishedHelperSpawns[id] == nil else { return }
        var helper = Subagent(id: id, type: type, now: now)
        if let spawn = linkedHelperSpawns.removeValue(forKey: id) ?? takePendingHelperSpawn(type: type) {
            helper.adopt(spawn)
        }
        helpers[id] = helper
        lastActivity = now
    }

    /// Takes the oldest spawn of the same type, since parallel spawns of one type start in call order;
    /// a spawn that named no type matches whatever default its helper reports.
    private mutating func takePendingHelperSpawn(type: String?) -> SubagentSpawn? {
        guard let index = pendingHelperSpawns.firstIndex(where: { $0.type == type })
            ?? pendingHelperSpawns.firstIndex(where: { $0.type == nil }) else { return nil }
        return pendingHelperSpawns.remove(at: index)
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
        if let thread = context.t3ThreadId, !thread.isEmpty { runtime.t3ThreadId = thread }
        if let cloud = context.devinCloud { runtime.devinCloud = cloud }
        if capabilities.accounts {
            // Every Claude hook restates it: the same session can move between a terminal and the background.
            runtime.isBackground = context.isBackground
            if context.isBackground {
                runtime.herdrPaneId = nil
                runtime.terminal = nil
            }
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
        finishedHelpers = [:]
        finishedHelperSpawns = [:]
    }
}
