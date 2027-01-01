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

    /// A question, not a permission request, that offers the free-text choice.
    var takesOwnAnswer: Bool {
        decisions == nil && options.contains { Self.isFreeTextOptionLabel($0.label) }
    }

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

    /// With a short label for every question ("Folder"), each answer says what it was about.
    static func questionText(answers: [String], headers: [String?] = []) -> String {
        let labels = headers.compactMap { $0 }.filter { !$0.isEmpty }
        if !answers.isEmpty, labels.count == answers.count, headers.count == answers.count {
            return zip(labels, answers).map { "\($0): \($1)" }.joined(separator: "\n")
        }
        return answers.count == 1 ? String(localized: "You answered “\(answers[0])”") : String(localized: "You answered \(answers.count) questions")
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

    /// Every field a transition reads or writes. Only `SessionStore.apply` replaces it (through `apply(_:)`).
    private(set) var lifecycle: SessionLifecycle

    // The lifecycle, under the names the views already read.
    var task: LazyNotchTask { lifecycle.task }
    /// When the session last began waiting on you; nil while it is not waiting.
    var waitingSince: Date? { lifecycle.waitingSince }
    var state: LazyNotchState {
        LazyNotchState(task: task)
    }
    var isProcessing: Bool { lifecycle.isProcessing }
    /// A turn or a background helper is running; a helper can raise a permission prompt while its parent looks idle.
    var isWorking: Bool { isProcessing || !(task == .idle || task == .sleeping) || !lifecycle.helpers.isEmpty }
    /// Sitting at its input box, as far as lazyNotch knows: the only time a path may be typed and Return pressed.
    var isResting: Bool { !lifecycle.isWaitingOnUser && !isWorking && !lifecycle.isUnconfirmed }
    /// Local turn history that feeds the mascot's emotion; no prompt text.
    var lastTurnEndedAt: Date? { lifecycle.lastTurnEndedAt }
    var lastTurnWasClean: Bool { lifecycle.lastTurnWasClean }
var unseen: UnseenFinish? { lifecycle.unseen }
    var cleanTurnStreak: Int { lifecycle.cleanTurnStreak }
    var lastActivity: Date { lifecycle.lastActivity }
    var recentEvents: [SessionEvent] { lifecycle.recentEvents }
    /// The tool the agent has started and not yet finished, if any.
    var runningToolName: String? { lifecycle.recentEvents.last { $0.status == .running }?.tool }
    var recentAssistantMessages: [AssistantMessage] { lifecycle.recentAssistantMessages }
    var earlierTurns: [EarlierTurn] { lifecycle.earlierTurns }
    var recentAnswers: [SessionAnswer] { lifecycle.recentAnswers }
    var lastUserPrompt: String? { lifecycle.lastUserPrompt }
    var lastUserPromptHasAttachments: Bool { lifecycle.lastUserPromptHasAttachments }
    var lastUserPromptImageAttachments: [UserPromptImageAttachment] { lifecycle.lastUserPromptImageAttachments }
    var lastUserPromptHasOtherAttachments: Bool { lifecycle.lastUserPromptHasOtherAttachments }
    var promptSubmitTime: Date? { lifecycle.promptSubmitTime }
    var permissionMode: String { lifecycle.permissionMode }
    var pendingQuestions: [PendingQuestion] { lifecycle.pendingQuestions }
    var pendingQuestionResponseContext: PendingQuestionResponseContext? { lifecycle.pendingQuestionResponseContext }
    var expiredQuestionRequestId: String? { lifecycle.expiredQuestionRequestId }
    var touchedFiles: [String: Date] { lifecycle.touchedFiles }
    var runningHelpers: Set<String> { lifecycle.runningHelpers }
    /// Running helpers and those finished since the last prompt, in start order.
    var feedHelpers: [Subagent] { lifecycle.feedHelpers }
    /// The running helper whose card is pending, if the card is a helper's.
    var pendingQuestionHelper: Subagent? { lifecycle.pendingQuestionLiveHelperId.flatMap { lifecycle.helpers[$0] } }
    var plan: PlanTracker { lifecycle.plan }
    var planProgress: PlanProgress? { lifecycle.plan.progress }
    var codexCompactionSignal: CodexCompactionSignal? { lifecycle.compactionSignal }

    // Where the agent runs.
    /// Raw `CLAUDE_CONFIG_DIR` the session ran with; nil for the default Claude account.
    var claudeConfigDir: String? { lifecycle.runtime.claudeConfigDir }
    /// The session's Claude config directory on disk; nil when unknown.
    var claudeConfigDirectory: URL? { lifecycle.runtime.claudeConfigDirectory }
    var codexOrigin: CodexOrigin? { lifecycle.runtime.codexOrigin }
    /// The Herdr pane the agent runs in; kept once known, since only some events carry it.
    var isBackground: Bool { lifecycle.runtime.isBackground }
    var herdrPaneId: String? { lifecycle.runtime.herdrPaneId }
    var t3ThreadId: String? { lifecycle.runtime.t3ThreadId }
    /// Set for a session on Devin's servers, which has no local process or folder.
    var devinCloudSession: DevinCloudSessionInfo? { lifecycle.runtime.devinCloud }
    /// Terminal environment metadata captured by hooks; kept once known.
    var terminal: [String: String]? { lifecycle.runtime.terminal }
    var codexTranscriptPath: String? { capabilities.threadMetadata ? lifecycle.runtime.transcriptPath : nil }

    // Enrichment: set by effect completions, never read by the reducer.
    private(set) var isFastMode = false
    private(set) var contextTokens: Int?
    private(set) var contextWindowTokens = SessionData.standardContextWindow
    private(set) var gitBranch: String?
    private(set) var gitPullRequest: GitPullRequest?
    private(set) var currentSpinnerVerb: String
    private(set) var hostBundleIdentifier: String?
    private(set) var codexTitle: String?
    private(set) var claudeSessionName: String?
    private(set) var codexArchived: Bool = false
    private(set) var hasResolvedCodexThread: Bool = false
    private(set) var diffSummary: MergeGuard.DiffSummary?

    nonisolated static let storedPromptMaxLength = 2000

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

    /// True for a T3 Code scratch folder, whose name is built from the prompt words it was started with.
    nonisolated static func isT3ScratchDirectory(_ directory: String) -> Bool {
        let folder = (directory as NSString).lastPathComponent
        let parent = ((directory as NSString).deletingLastPathComponent as NSString).lastPathComponent
        guard parent == t3ScratchParentName,
              let match = folder.wholeMatch(of: t3ScratchFolder) else { return false }
        return match.words.wholeMatch(of: t3FullThreadId) == nil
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

    /// The agent process whose exit ends this session, when lazynotch knows it.
    var monitoredProcessId: Int? {
        provider.integration.monitoredProcessId(lifecycle, hostBundleId: hostBundleIdentifier)
    }

    var isCodexThreadBacked: Bool { codexTranscriptPath != nil }

    var capabilities: ProviderCapabilities { provider.capabilities }

    var hostProcessId: Int? { lifecycle.runtime.processId }

    init(
        sessionKey: ProviderSessionKey,
        cwd: String,
        isInteractive: Bool = true,
        sessionStartTime: Date = Date(),
        lifecycle: SessionLifecycle? = nil
    ) {
        self.id = sessionKey.stableId
        self.provider = sessionKey.provider
        self.rawSessionId = sessionKey.rawSessionId
        self.sessionKey = sessionKey
        self.cwd = cwd
        self.isInteractive = isInteractive
        self.sessionStartTime = sessionStartTime
        self.lifecycle = lifecycle ?? SessionLifecycle(cwd: cwd, isInteractive: isInteractive, lastActivity: sessionStartTime)
        self.currentSpinnerVerb = sessionKey.provider.integration.spinnerVerb
    }

    nonisolated deinit {}

    convenience init(
        sessionId: String,
        provider: AgentProvider = .claude,
        cwd: String,
        isInteractive: Bool = true,
        sessionStartTime: Date = Date(),
        lifecycle: SessionLifecycle? = nil
    ) {
        self.init(
            sessionKey: ProviderSessionKey(provider: provider, rawSessionId: sessionId),
            cwd: cwd,
            isInteractive: isInteractive,
            sessionStartTime: sessionStartTime,
            lifecycle: lifecycle
        )
    }

    /// `SessionStore.apply` is the only caller outside tests.
    func apply(_ next: SessionLifecycle) {
        if capabilities.threadMetadata, next.runtime.transcriptPath != lifecycle.runtime.transcriptPath {
            hasResolvedCodexThread = false
        }
        lifecycle = next
    }

    private nonisolated static let taskNotificationMarker = "<task-notification>"
    private nonisolated static let harnessInjectedPromptMarkers = [
        taskNotificationMarker,
        "<system-reminder>",
        "[SYSTEM NOTIFICATION",
        "<agent-message",
        // T3 Code's wake-up when a delegate finishes.
        "Delegated task node:",
    ]

    /// Claude's wake-up when background work, like a helper, finishes.
    nonisolated static func isTaskNotificationPrompt(_ prompt: String?) -> Bool {
        prompt?.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(taskNotificationMarker) == true
    }

    nonisolated static func isHarnessInjectedPrompt(_ prompt: String?) -> Bool {
        guard let trimmed = prompt?.trimmingCharacters(in: .whitespacesAndNewlines) else { return false }
        return harnessInjectedPromptMarkers.contains { trimmed.hasPrefix($0) }
    }

    // After a Stop that also cancelled delegates, T3 Code puts a note about them ahead of the user's next message.
    private nonisolated static let t3StopNotePrefix = "Note: Stop on this thread"
    private nonisolated static let t3StopNoteUserMessageMarker = "\n\nUser message:\n"

    /// The user's own message from a prompt T3 Code prefixed with its stop note; other prompts unchanged.
    nonisolated static func strippingT3StopNote(_ prompt: String) -> String {
        guard prompt.hasPrefix(t3StopNotePrefix),
              let marker = prompt.range(of: t3StopNoteUserMessageMarker) else { return prompt }
        return String(prompt[marker.upperBound...])
    }

    // Claude Code wraps pasted text in <pasted_content id="…"> tags before it reaches the transcript.
    private nonisolated static let pastedContentTagPattern = /\s*<\/?pasted_content id="[^"]*">\s*/

    nonisolated static func strippingPastedContentTags(_ prompt: String) -> String {
        prompt.replacing(pastedContentTagPattern) { _ in " " }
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

    nonisolated static let standardContextWindow = 200_000
    nonisolated static let extendedContextWindow = 1_000_000

    // MARK: Enrichment setters

    func advanceSpinnerVerbForReply() {
        currentSpinnerVerb = SpinnerVerbs.nextWorkingVerb(after: currentSpinnerVerb)
    }

    func updateFastMode(_ isFastMode: Bool) {
        self.isFastMode = isFastMode
    }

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

    func updateHostBundleIdentifier(_ bundleIdentifier: String?) {
        hostBundleIdentifier = bundleIdentifier.flatMap { $0.isEmpty ? nil : $0 }
    }

    func updateClaudeSessionName(_ name: String?) {
        let name = name.map { $0.truncatedForPrompt() }.flatMap { $0.isEmpty ? nil : $0 }
        guard capabilities.namesSessionsByProcess, name != claudeSessionName else { return }
        claudeSessionName = name
    }

    func updateCodexTitle(_ title: String?) {
        guard capabilities.threadMetadata,
              let title = title?.trimmingCharacters(in: .whitespacesAndNewlines),
              !title.isEmpty else { return }

        codexTitle = title.truncatedForPrompt()
    }

    /// The Codex thread row for this session's rollout. The path itself lives in the lifecycle's runtime.
    func updateCodexThreadMetadata(_ metadata: CodexThreadMetadata?) {
        guard capabilities.threadMetadata, let metadata else { return }
        hasResolvedCodexThread = true
        updateCodexTitle(metadata.title)
        codexArchived = metadata.archived
    }

    func updateDiffSummary(_ summary: MergeGuard.DiffSummary?) {
        diffSummary = summary
    }

    func hasSlept(for duration: TimeInterval, now: Date) -> Bool {
        (task == .sleeping || unseen != nil) && now.timeIntervalSince(lastActivity) >= duration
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
