import Foundation
struct PendingQuestion {
    static let freeTextOptionLabel = String(localized: "Type something")
    private static let rawFreeTextOptionLabel = "Type something"

    let question: String
    let header: String?
    let options: [(label: String, description: String?)]
    /// The plan markdown an ExitPlanMode approval asks about.
    var planPreview: String? = nil
    /// The changed lines of an Edit or Write request.
    var diffPreview: [DiffPeek.Line]? = nil
    /// Which decision each option stands for, parallel to `options`. Nil for a question prompt.
    /// Decisions are read from here, never from the option's display label.
    var decisions: [PermissionRequestDecision]? = nil

    func decision(at index: Int) -> PermissionRequestDecision? {
        guard let decisions, decisions.indices.contains(index) else { return nil }
        return decisions[index]
    }

    func optionIndex(for decision: PermissionRequestDecision) -> Int? {
        decisions?.firstIndex(of: decision)
    }

    static func isFreeTextOptionLabel(_ label: String, localizedLabel: String = freeTextOptionLabel) -> Bool {
        let normalized = normalizedFreeTextLabel(label)
        return [rawFreeTextOptionLabel, localizedLabel].contains {
            normalized.caseInsensitiveCompare(normalizedFreeTextLabel($0)) == .orderedSame
        }
    }

    private static func normalizedFreeTextLabel(_ label: String) -> String {
        label.trimmingCharacters(in: CharacterSet(charactersIn: ". "))
    }
}

/// An answer sent from the question card, kept in the feed as one line.
nonisolated struct SessionAnswer: Identifiable, Equatable, Sendable {
    let id: String
    let timestamp: Date
    let text: String

    /// Shared by the card's option row and the feed row it becomes, so one can morph into the other.
    static func landingId(requestId: String, optionIndex: Int?) -> String {
        "answer-\(requestId)-\(optionIndex.map(String.init) ?? "none")"
    }

    static func permissionText(decision: ApprovalDecision, tool: String?) -> String {
        let tool = tool ?? String(localized: "Tool", comment: "Stands in for the tool's name in a permission request that doesn't give one.")
        return switch decision {
        case .allow: String(localized: "You allowed \(tool)")
        case .allowRemember: String(localized: "You allowed \(tool) and saved the rule")
        case .deny: String(localized: "You denied \(tool)")
        }
    }

    static func questionText(answers: [String]) -> String {
        answers.count == 1 ? String(localized: "You answered “\(answers[0])”") : String(localized: "You answered \(answers.count) questions")
    }
}

@MainActor
@Observable
final class SessionData: Identifiable {
    let id: String
    let provider: AgentProvider
    let rawSessionId: String
    let sessionKey: ProviderSessionKey
    let cwd: String
    let sessionStartTime: Date
    let isInteractive: Bool

    private(set) var task: NotchiTask = .idle
    /// When the session last began waiting on you; nil while it is not waiting.
    private(set) var waitingSince: Date?
    var state: NotchiState {
        NotchiState(task: task)
    }
    private(set) var isProcessing: Bool = false
    /// Local turn history that feeds the mascot's emotion; no prompt text.
    private(set) var lastTurnEndedAt: Date?
    private(set) var lastTurnWasClean = false
    private(set) var cleanTurnStreak = 0
    private var turnStartedAt: Date?
    private(set) var lastActivity: Date
    private(set) var recentEvents: [SessionEvent] = []
    private(set) var recentAssistantMessages: [AssistantMessage] = []
    private(set) var recentAnswers: [SessionAnswer] = []
    private(set) var lastUserPrompt: String?
    private(set) var lastUserPromptHasAttachments: Bool = false
    private(set) var lastUserPromptImageAttachments: [UserPromptImageAttachment] = []
    private(set) var lastUserPromptHasOtherAttachments: Bool = false
    private(set) var promptSubmitTime: Date?
    private(set) var permissionMode: String = "default"
    private(set) var isFastMode = false
    private(set) var contextTokens: Int?
    private(set) var contextWindowTokens = SessionData.standardContextWindow
    private(set) var gitBranch: String?
    private(set) var gitPullRequest: GitPullRequest?
    private(set) var pendingQuestions: [PendingQuestion] = []
    private(set) var pendingQuestionResponseContext: PendingQuestionResponseContext?
    private(set) var currentSpinnerVerb: String
    private(set) var claudeProcessId: Int?
    /// Raw `CLAUDE_CONFIG_DIR` the session ran with; nil for the default Claude account.
    private(set) var claudeConfigDir: String?
    /// The session's Claude config directory on disk; nil when unknown.
    private(set) var claudeConfigDirectory: URL?
    private(set) var devinProcessId: Int?
    private(set) var codexProcessId: Int?
    private(set) var codexOrigin: CodexOrigin?
    private(set) var hostBundleIdentifier: String?
    private(set) var codexTitle: String?
    private(set) var claudeSessionName: String?
    private(set) var codexTranscriptPath: String?
    private(set) var codexArchived: Bool = false
    private(set) var hasResolvedCodexThread: Bool = false
    private(set) var codexCompactionSignal: CodexCompactionSignal?
    private(set) var touchedFiles: [String: Date] = [:]
    private(set) var diffSummary: MergeGuard.DiffSummary?
    private(set) var runningHelpers: Set<String> = []
    private var helperLastSeen: [String: Date] = [:]
    private(set) var plan = PlanTracker()
    var planProgress: PlanProgress? { plan.progress }

    private var sleepTimer: Task<Void, Never>?

    private static let maxEvents = 20
    private static let maxTouchedFiles = 200
    nonisolated static let storedPromptMaxLength = 2000
    private static let maxAssistantMessages = 10
    private static let maxAnswers = 5
    static var sleepDelay: Duration = .seconds(300)

    var projectName: String {
        Self.projectName(forDirectory: cwd)
    }

    // T3 Code runs project-less threads in `<base>/scratch/<date>-<prompt words>-<id>`, where <id> is the
    // thread UUID's last 8 characters, or, when that folder is taken, all 32 plus an optional random 8.
    // Exact lengths keep a long last prompt word from being read as the id.
    nonisolated private static let t3ScratchParentName = "scratch"
    nonisolated private static let t3FullThreadId = #/[a-z0-9]{32}/#
    nonisolated private static let t3ScratchFolder =
        #/^\d{4}-\d{2}-\d{2}-(?<words>[a-z0-9-]+?)-(?:[a-z0-9]{8}|[a-z0-9]{32}(?:-[a-z0-9]{8})?)$/#

    /// The folder's name, or for a T3 Code scratch folder the prompt words it was named after.
    nonisolated static func projectName(forDirectory directory: String) -> String {
        let folder = (directory as NSString).lastPathComponent
        let parent = ((directory as NSString).deletingLastPathComponent as NSString).lastPathComponent
        guard parent == t3ScratchParentName,
              let match = folder.wholeMatch(of: t3ScratchFolder),
              // A word-less `<date>-<full id>-<random>` folder would otherwise read its id as the words.
              match.words.wholeMatch(of: t3FullThreadId) == nil else {
            return folder
        }
        return match.words.replacingOccurrences(of: "-", with: " ")
    }

    var currentModeDisplay: String? {
        switch permissionMode {
        case "plan": return String(localized: "Plan Mode")
        case "acceptEdits": return String(localized: "Accept Edits")
        case "auto": return String(localized: "Auto")
        case "dontAsk": return String(localized: "Don't Ask")
        case "bypassPermissions": return String(localized: "Bypass")
        case CodexPermissionMode.readOnly: return String(localized: "Read Only")
        case CodexPermissionMode.standard: return String(localized: "Default")
        case CodexPermissionMode.fullAccess: return String(localized: "Full Access")
        default: return nil
        }
    }

    var activityPreview: String? {
        if let lastEvent = recentEvents.last {
            if let description = lastEvent.description { return description }
            return String(localized: "Last: \(lastEvent.tool ?? lastEvent.type)")
        }
        if let lastMessage = recentAssistantMessages.last {
            let text = lastMessage.text
            return text.count > 50 ? String(text.prefix(50)) + "…" : text
        }
        return nil
    }

    /// True when the preview is assistant prose rather than a tool description.
    var activityPreviewIsProse: Bool { recentEvents.isEmpty && !recentAssistantMessages.isEmpty }

    var isCodexProcessMonitored: Bool {
        provider == .codex && codexProcessId != nil && (codexOrigin == .cli || hostBundleIdentifier != nil)
    }

    /// The agent process whose exit ends this session, when notchi knows it.
    var monitoredProcessId: Int? {
        provider == .codex && !isCodexProcessMonitored ? nil : hostProcessId
    }

    var isCodexThreadBacked: Bool {
        provider == .codex && codexTranscriptPath != nil
    }

    var hostProcessId: Int? {
        switch provider {
        case .claude:
            claudeProcessId
        case .codex:
            codexProcessId
        case .devin:
            devinProcessId
        }
    }

    init(
        sessionKey: ProviderSessionKey,
        cwd: String,
        isInteractive: Bool = true,
        sessionStartTime: Date = Date()
    ) {
        self.id = sessionKey.stableId
        self.provider = sessionKey.provider
        self.rawSessionId = sessionKey.rawSessionId
        self.sessionKey = sessionKey
        self.cwd = cwd
        self.isInteractive = isInteractive
        self.sessionStartTime = sessionStartTime
        self.lastActivity = sessionStartTime
        self.currentSpinnerVerb = SpinnerVerbs.providerVerb(for: sessionKey.provider)
    }

    nonisolated deinit {}

    convenience init(
        sessionId: String,
        provider: AgentProvider = .claude,
        cwd: String,
        isInteractive: Bool = true,
        sessionStartTime: Date = Date()
    ) {
        self.init(
            sessionKey: ProviderSessionKey(provider: provider, rawSessionId: sessionId),
            cwd: cwd,
            isInteractive: isInteractive,
            sessionStartTime: sessionStartTime
        )
    }

    func updateTask(_ newTask: NotchiTask) {
        if newTask == .working, task == .compacting, hasActiveCodexCompactionSignal {
            lastActivity = Date()
            return
        }

        if newTask == .waiting {
            if task != .waiting { waitingSince = Date() }
        } else {
            waitingSince = nil
        }
        let wasWaiting = task == .waiting
        task = newTask
        lastActivity = Date()
        if wasWaiting, newTask != .waiting, newTask != .sleeping { resetSleepTimer() }
    }

    private var hasActiveCodexCompactionSignal: Bool {
        guard provider == .codex,
              isProcessing,
              let signal = codexCompactionSignal,
              signal.tokenLimitReached else {
            return false
        }

        if let promptSubmitTime, signal.observedAt < promptSubmitTime {
            return false
        }

        return true
    }

    func updateProcessingState(isProcessing: Bool) {
        if isProcessing, !self.isProcessing { turnStartedAt = Date() }
        if !isProcessing, self.isProcessing { finishTurn() }
        self.isProcessing = isProcessing
        lastActivity = Date()
    }

    private func finishTurn() {
        let started = turnStartedAt ?? .distantPast
        lastTurnWasClean = !recentEvents.contains { $0.status == .error && $0.timestamp >= started }
        cleanTurnStreak = lastTurnWasClean ? cleanTurnStreak + 1 : 0
        lastTurnEndedAt = Date()
    }

    private nonisolated static let harnessInjectedPromptMarkers = [
        "<task-notification>",
        "<system-reminder>",
        "[SYSTEM NOTIFICATION",
        "<agent-message",
    ]

    nonisolated static func isHarnessInjectedPrompt(_ prompt: String?) -> Bool {
        guard let trimmed = prompt?.trimmingCharacters(in: .whitespacesAndNewlines) else { return false }
        return harnessInjectedPromptMarkers.contains { trimmed.hasPrefix($0) }
    }

    // Claude Code wraps pasted text in <pasted_content id="…"> tags before it reaches the transcript.
    private nonisolated static let pastedContentTagPattern = /\s*<\/?pasted_content id="[^"]*">\s*/

    nonisolated static func strippingPastedContentTags(_ prompt: String) -> String {
        prompt.replacing(pastedContentTagPattern) { _ in " " }
    }

    /// Fills the label from the transcript for a session first seen mid-flight; never overrides a live prompt.
    func backfillUserPrompt(_ prompt: String) {
        guard lastUserPrompt == nil else { return }
        let normalized = provider == .claude ? Self.strippingPastedContentTags(prompt) : prompt
        lastUserPrompt = String(normalized.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.storedPromptMaxLength))
    }

    func recordUserPrompt(
        _ prompt: String?,
        hasAttachments: Bool = false,
        imageAttachments: [UserPromptImageAttachment] = [],
        hasOtherAttachments: Bool = false
    ) {
        let now = Date()
        if Self.isHarnessInjectedPrompt(prompt) {
            promptSubmitTime = now
            lastActivity = now
            if provider == .codex {
                codexCompactionSignal = nil
            }
            return
        }
        let normalizedPrompt = provider == .claude ? prompt.map(Self.strippingPastedContentTags) : prompt
        if let trimmedPrompt = normalizedPrompt?.trimmingCharacters(in: .whitespacesAndNewlines),
           !trimmedPrompt.isEmpty {
            lastUserPrompt = String(trimmedPrompt.prefix(Self.storedPromptMaxLength))
        } else {
            lastUserPrompt = nil
        }
        lastUserPromptHasAttachments = hasAttachments
        lastUserPromptImageAttachments = imageAttachments
        lastUserPromptHasOtherAttachments = hasOtherAttachments
        promptSubmitTime = now
        if provider == .codex {
            codexCompactionSignal = nil
        }
        if planProgress?.isComplete == true { plan = PlanTracker() }
        lastActivity = now
    }

    func advanceSpinnerVerbForReply() {
        currentSpinnerVerb = SpinnerVerbs.nextWorkingVerb(after: currentSpinnerVerb)
    }

    func updatePermissionMode(_ mode: String) {
        permissionMode = mode
    }

    func updateFastMode(_ isFastMode: Bool) {
        self.isFastMode = isFastMode
    }

    nonisolated static let standardContextWindow = 200_000
    nonisolated static let extendedContextWindow = 1_000_000

    // Transcripts don't record the window, so a session is taken as 1M once it has outgrown 200k.
    func updateContextTokens(_ tokens: Int, peak: Int? = nil) {
        contextTokens = tokens
        if max(tokens, peak ?? 0) > Self.standardContextWindow {
            contextWindowTokens = Self.extendedContextWindow
        }
    }

    func updateGitBranch(_ branch: String?) {
        gitBranch = branch
    }

    func updateGitPullRequest(_ pullRequest: GitPullRequest?) {
        gitPullRequest = pullRequest
    }

    /// The Herdr pane the agent runs in; kept once known, since only some events carry it.
    private(set) var herdrPaneId: String?

    func updateHerdrPane(_ paneId: String?) {
        if let paneId, !paneId.isEmpty { herdrPaneId = paneId }
    }

    /// Terminal environment metadata captured by hooks; kept once known.
    private(set) var terminal: [String: String]?

    func updateTerminal(_ terminal: [String: String]?) {
        if let terminal, !terminal.isEmpty { self.terminal = terminal }
    }

    func updateClaudeAccount(configDir: String?, transcriptPath: String?) {
        guard provider == .claude else { return }
        claudeConfigDir = configDir
        claudeConfigDirectory = Self.claudeConfigDirectory(transcriptPath: transcriptPath, rawConfigDir: configDir)
    }

    /// Transcripts live at `<config dir>/projects/...`; that path is absolute and normalized, unlike
    /// the raw `CLAUDE_CONFIG_DIR`, which can be relative to wherever Claude was launched.
    nonisolated static func claudeConfigDirectory(transcriptPath: String?, rawConfigDir: String?) -> URL? {
        if let transcriptPath, let projects = transcriptPath.range(of: "/projects/", options: .backwards) {
            return URL(fileURLWithPath: String(transcriptPath[..<projects.lowerBound]), isDirectory: true)
        }
        if let rawConfigDir, rawConfigDir.hasPrefix("/") {
            return URL(fileURLWithPath: rawConfigDir, isDirectory: true)
        }
        return nil
    }

    func updateClaudeRuntime(processId: Int?) {
        guard provider == .claude,
              let processId,
              Self.isValidProcessId(processId) else { return }

        claudeProcessId = processId
    }

    func updateCodexRuntime(processId: Int?, origin: CodexOrigin?) {
        guard provider == .codex else { return }

        if let processId, Self.isValidProcessId(processId) {
            codexProcessId = processId
        }

        if let origin {
            codexOrigin = origin
        }
    }

    func updateDevinRuntime(processId: Int?) {
        guard provider == .devin,
              let processId,
              Self.isValidProcessId(processId) else { return }

        devinProcessId = processId
    }

    private static func isValidProcessId(_ processId: Int) -> Bool {
        processId > 0 && processId <= Int(pid_t.max)
    }

    func updateHostBundleIdentifier(_ bundleIdentifier: String?) {
        hostBundleIdentifier = bundleIdentifier.flatMap { $0.isEmpty ? nil : $0 }
    }

    func updateClaudeSessionName(_ name: String?) {
        let name = name.map { $0.truncatedForPrompt() }.flatMap { $0.isEmpty ? nil : $0 }
        guard provider == .claude, name != claudeSessionName else { return }
        claudeSessionName = name
    }

    func updateCodexTitle(_ title: String?) {
        guard provider == .codex,
              let title = title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty else { return }

        codexTitle = title.truncatedForPrompt()
    }

    func updateCodexThreadMetadata(transcriptPath: String, metadata: CodexThreadMetadata?) {
        guard provider == .codex else { return }

        let trimmedPath = transcriptPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { return }

        if codexTranscriptPath != trimmedPath {
            hasResolvedCodexThread = false
        }
        codexTranscriptPath = trimmedPath

        guard let metadata else { return }
        hasResolvedCodexThread = true
        updateCodexTitle(metadata.title)
        codexArchived = metadata.archived
    }

    func updateCodexCompactionSignal(_ signal: CodexCompactionSignal?) {
        guard provider == .codex else { return }

        guard let signal else {
            codexCompactionSignal = nil
            return
        }

        // WHY: the latest sqlite row can belong to the previous turn until Codex
        // writes this turn's usage row, so don't let it re-enter compacting.
        if let promptSubmitTime, signal.observedAt < promptSubmitTime {
            return
        }

        codexCompactionSignal = signal

        guard isProcessing else { return }

        if signal.tokenLimitReached {
            updateTask(.compacting)
        } else if task == .compacting {
            updateTask(.working)
        }
    }

    func setPendingQuestions(
        _ questions: [PendingQuestion],
        responseContext: PendingQuestionResponseContext? = nil
    ) {
        pendingQuestions = questions
        pendingQuestionResponseContext = responseContext
        lastActivity = Date()
    }

    func clearPendingQuestions() {
        let hadQuestions = !pendingQuestions.isEmpty
        pendingQuestions = []
        pendingQuestionResponseContext = nil
        if hadQuestions { resetSleepTimer() }
    }

    func recordPreToolUse(tool: String?, toolInput: [String: Any]?, toolUseId: String?) {
        plan.apply(tool: tool, input: toolInput)
        let description = SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
        let event = SessionEvent(
            timestamp: Date(),
            type: "PreToolUse",
            tool: tool,
            status: .running,
            toolUseId: toolUseId,
            description: description
        )
        recentEvents.append(event)
        trimEvents()
        lastActivity = Date()
    }

    func noteTouchedFile(_ path: String, at date: Date = Date()) {
        guard let resolved = MergeGuard.resolvePath(path, relativeTo: cwd) else { return }
        touchedFiles[resolved] = date
        if touchedFiles.count > Self.maxTouchedFiles {
            let excess = touchedFiles.count - Self.maxTouchedFiles
            for key in touchedFiles.sorted(by: { $0.value < $1.value }).prefix(excess).map(\.key) {
                touchedFiles.removeValue(forKey: key)
            }
        }
    }

    func updateDiffSummary(_ summary: MergeGuard.DiffSummary?) {
        diffSummary = summary
    }

    func recordPostToolUse(tool: String?, toolUseId: String?, success: Bool) {
        if let toolUseId,
           let index = recentEvents.lastIndex(where: { $0.toolUseId == toolUseId && $0.status == .running }) {
            recentEvents[index].status = success ? .success : .error
        } else {
            let event = SessionEvent(
                timestamp: Date(),
                type: "PostToolUse",
                tool: tool,
                status: success ? .success : .error,
                toolUseId: toolUseId,
                description: nil
            )
            recentEvents.append(event)
            trimEvents()
        }
        lastActivity = Date()
    }

    func recordAssistantMessages(_ messages: [AssistantMessage]) {
        recentAssistantMessages.append(contentsOf: messages)
        while recentAssistantMessages.count > Self.maxAssistantMessages {
            recentAssistantMessages.removeFirst()
        }
        lastActivity = Date()
    }

    func clearAssistantMessages() {
        recentAssistantMessages = []
    }

    func clearRecentEvents() {
        recentEvents = []
        recentAnswers = []
    }

    func recordAnswer(_ answer: SessionAnswer) {
        recentAnswers.append(answer)
        if recentAnswers.count > Self.maxAnswers {
            recentAnswers.removeFirst(recentAnswers.count - Self.maxAnswers)
        }
    }

    func insertRunningHelper(_ id: String, at seenAt: Date = Date()) {
        runningHelpers.insert(id)
        helperLastSeen[id] = seenAt
        lastActivity = Date()
    }

    func removeRunningHelper(_ id: String) {
        runningHelpers.remove(id)
        helperLastSeen[id] = nil
        lastActivity = Date()
    }

    func clearRunningHelpers() {
        runningHelpers.removeAll()
        helperLastSeen.removeAll()
    }

    /// Background helpers outlive the parent's turn, so Stop only drops ones silent for `staleAfter`.
    func pruneStaleHelpers(now: Date = Date(), staleAfter: TimeInterval) {
        for id in runningHelpers where now.timeIntervalSince(helperLastSeen[id] ?? .distantPast) > staleAfter {
            runningHelpers.remove(id)
            helperLastSeen[id] = nil
        }
    }

    func resetSleepTimer() {
        sleepTimer?.cancel()
        sleepTimer = Task {
            try? await Task.sleep(for: Self.sleepDelay)
            guard !Task.isCancelled else { return }
            // Waiting on the user is not idleness. The timer is re-armed when the wait ends.
            guard !isWaitingOnUser else { return }
            updateTask(.sleeping)
        }
    }

    private var isWaitingOnUser: Bool { task == .waiting || !pendingQuestions.isEmpty }

    func hasSlept(for duration: TimeInterval, now: Date) -> Bool {
        task == .sleeping && now.timeIntervalSince(lastActivity) >= duration
    }

    func endSession() {
        sleepTimer?.cancel()
        sleepTimer = nil
        isProcessing = false
        plan = PlanTracker()
        clearRunningHelpers()
    }

    private func trimEvents() {
        while recentEvents.count > Self.maxEvents {
            recentEvents.removeFirst()
        }
    }
}

nonisolated struct PendingQuestionResponseContext: Sendable {
    enum Kind: Sendable {
        case askUserQuestion
        case permissionRequest
    }

    let requestId: String
    let hookEventName: String
    let tool: String?
    let toolInput: [String: AnyCodable]?
    let permissionSuggestions: [AnyCodable]?
    let cwd: String
    let kind: Kind

    init(
        requestId: String,
        hookEventName: String,
        tool: String? = nil,
        toolInput: [String: AnyCodable]?,
        permissionSuggestions: [AnyCodable]?,
        cwd: String = "",
        kind: Kind
    ) {
        self.requestId = requestId
        self.hookEventName = hookEventName
        self.tool = tool
        self.toolInput = toolInput
        self.permissionSuggestions = permissionSuggestions
        self.cwd = cwd
        self.kind = kind
    }

    func effectiveCwd(fallback: String) -> String {
        cwd.isEmpty ? fallback : cwd
    }

    func permissionRiskClassification(
        fallbackCwd: String = "",
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> (risk: PermissionRisk, reason: String)? {
        guard kind == .permissionRequest else { return nil }
        return PermissionRisk.classify(
            tool: tool,
            toolInput: toolInput?.mapValues(\.value),
            cwd: effectiveCwd(fallback: fallbackCwd),
            home: home
        )
    }
}
