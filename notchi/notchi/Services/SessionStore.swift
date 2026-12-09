import Foundation
import os

extension Notification.Name {
    static let sessionStoreActiveSessionCountDidChange = Notification.Name("sessionStoreActiveSessionCountDidChange")
}

@MainActor
@Observable
final class SessionStore {
    static let shared = SessionStore()

    private(set) var sessions: [ProviderSessionKey: SessionData] = [:]
    private(set) var selectedSessionKey: ProviderSessionKey?
    private(set) var selectedAt: Date?
    private var displaySessionNumbersById: [String: Int] = [:]
    private var resolveCodexMetadata: @Sendable ([String]) -> [String: CodexThreadMetadata] = { transcriptPaths in
        CodexThreadMetadataResolver.metadata(forTranscriptPaths: transcriptPaths)
    }
    private var resolveCodexCompactionSignals: @Sendable ([String]) -> [String: CodexCompactionSignal] = { threadIds in
        CodexCompactionSignalResolver.latestSignals(threadIds: threadIds)
    }
    private var codexTranscriptExists: @Sendable (String) -> Bool = { transcriptPath in
        FileManager.default.fileExists(atPath: transcriptPath)
    }
    private var resolveCodexPermissionMode: @Sendable (String) -> String? = { transcriptPath in
        CodexPermissionModeReader.shared.mode(forTranscriptAt: transcriptPath)
    }
    private var resolveGitPullRequest: @Sendable (String, String) -> GitPullRequestLookup = { branch, cwd in
        GitPullRequestResolver.shared.lookup(forBranch: branch, repositoryAt: cwd)
    }
    private var resolveHostBundleIdentifier: @MainActor (pid_t) -> String? = { processId in
        TerminalJumpService.shared.hostBundleIdentifier(hosting: processId)
    }
    private var resolveClaudeSessionName: @Sendable (Int, String, URL?) -> String? = { processId, sessionId, directory in
        ClaudeSessionNameReader.name(forProcessId: processId, sessionId: sessionId, in: directory)
    }
    private var invalidateGitPullRequestCache: @Sendable (String) -> Void = { cwd in
        GitPullRequestResolver.shared.invalidate(repositoryAt: cwd)
    }
    private var refreshGenerations: [RefreshKey: Int] = [:]
    private var promptBackfillAttempted: Set<ProviderSessionKey> = []
    private var noteClaudeAccountSession: @MainActor (URL?, String?) -> Void = { directory, configDir in
        ClaudeAccountStore.shared.noteSession(directory: directory, rawConfigDir: configDir)
    }
    private var recordLastUsedProvider: @MainActor (AgentProvider) -> Void = SessionStore.persistLastUsedProvider
    // T3 Code names a thread about a second after its first reply; reading again after a reply catches that.
    private static let defaultClaudeSessionNameRecheckDelay: Duration = .seconds(3)
    private var claudeSessionNameRecheckDelay = SessionStore.defaultClaudeSessionNameRecheckDelay
    private var armedPullRequestInvalidations: [ProviderSessionKey: Set<String>] = [:]
    private static let anyToolUseArm = ""
    private var gitRefreshTask: Task<Void, Never>?
    private var gitRefreshInterval: Duration = .seconds(30)
    private static let gitRefreshActivityWindow: TimeInterval = 900
    private var approvalLog: ApprovalLog = .shared

    private init() {}

    var selectedSessionId: String? {
        selectedSessionKey?.stableId
    }

    var sortedSessions: [SessionData] {
        sessions.values.sorted { lhs, rhs in
            if lhs.isProcessing != rhs.isProcessing {
                return lhs.isProcessing
            }
            return lhs.lastActivity > rhs.lastActivity
        }
    }

    /// Fixed order for lists the user scans and clicks: oldest session first, so rows never swap on an event.
    var stableSessions: [SessionData] {
        sessions.values.sorted { lhs, rhs in
            lhs.sessionStartTime == rhs.sessionStartTime ? lhs.id < rhs.id : lhs.sessionStartTime < rhs.sessionStartTime
        }
    }

    /// Sessions that need the user come first; the rest keep the stable `stableSessions` order.
    var needsYouFirstSessions: [SessionData] {
        Self.needsYouFirst(stableSessions)
    }

    static func needsYouFirst(_ sessions: [SessionData]) -> [SessionData] {
        func needsYou(_ s: SessionData) -> Bool { PetMood(task: s.state.task, isProcessing: s.isProcessing) == .needsYou }
        return sessions.filter(needsYou) + sessions.filter { !needsYou($0) }
    }

    var activeSessionCount: Int {
        sessions.count
    }

    var selectedSession: SessionData? {
        guard let selectedSessionKey else { return nil }
        return sessions[selectedSessionKey]
    }

    var effectiveSession: SessionData? {
        if let selected = selectedSession {
            return selected
        }
        if sessions.count == 1 {
            return sessions.values.first
        }
        return sortedSessions.first
    }

    func latestSession(for provider: AgentProvider) -> SessionData? {
        sortedSessions.first { $0.provider == provider }
    }

    /// The session a closed-notch creature should show: one that needs you always wins over the latest,
    /// so a blocked agent is never hidden behind a busy one (Product Principle 1).
    func leadSession(for provider: AgentProvider) -> SessionData? {
        sortedSessions.first { $0.provider == provider && $0.task == .waiting } ?? latestSession(for: provider)
    }

    func leadSession(excluding provider: AgentProvider?) -> SessionData? {
        sortedSessions.first { $0.provider != provider && $0.task == .waiting } ?? latestSession(excluding: provider)
    }

    func latestSession(excluding provider: AgentProvider?) -> SessionData? {
        if let pinned = pinnedSelectedSession, pinned.provider != provider {
            return pinned
        }
        return sortedSessions.first { $0.provider != provider }
    }

    private var pinnedSelectedSession: SessionData? {
        guard let selected = selectedSession else { return nil }
        let otherActivities = sessions.values
            .filter { $0.sessionKey != selected.sessionKey }
            .map(\.lastActivity)
        return Self.pinnedSession(
            selected: selected,
            selectedAt: selectedAt,
            otherSessionActivities: otherActivities
        )
    }

    static func pinnedSession(
        selected: SessionData?,
        selectedAt: Date?,
        otherSessionActivities: [Date]
    ) -> SessionData? {
        guard let selected, let selectedAt else { return nil }
        let overridden = otherSessionActivities.contains { $0 > selectedAt }
        return overridden ? nil : selected
    }

    func selectSession(_ sessionKey: ProviderSessionKey) {
        guard sessions[sessionKey] != nil else { return }
        selectedSessionKey = sessionKey
        selectedAt = Date()
    }

    @discardableResult
    func selectSession(matchingStableId stableId: String) -> SessionData? {
        guard let sessionKey = ProviderSessionKey(stableId: stableId) else { return nil }
        selectSession(sessionKey)
        return sessions[sessionKey]
    }

    func clearSelectedSession() {
        selectedSessionKey = nil
        selectedAt = nil
    }

    func process(_ event: HookEvent, sessionStartTimeOverride: Date? = nil) -> SessionData {
        let isInteractive = event.interactive ?? true
        // Remember the active provider so idle usage defaults to the most recently used one.
        recordLastUsedProvider(event.provider)
        let session = getOrCreateSession(
            sessionKey: event.sessionKey,
            cwd: event.cwd,
            isInteractive: isInteractive,
            sessionStartTime: sessionStartTimeOverride
        )
        let isProcessing = Self.isProcessingStatus(event.status)
        // A helper finishing must not flip a still-working parent's processing state to idle.
        if event.event != .subagentStop {
            session.updateProcessingState(isProcessing: isProcessing)
        }
        backfillPromptIfNeeded(for: session, event: event)

        if event.provider == .codex {
            refreshCodexPermissionMode(
                for: session,
                sessionKey: event.sessionKey,
                transcriptPath: event.transcriptPath ?? session.codexTranscriptPath
            )
        } else if event.event != .subagentStarted, let mode = event.permissionMode {
            session.updatePermissionMode(mode)
        }
        let eventCommandChangesPullRequests = (event.toolInput?["command"]?.value as? String)
            .map(Self.commandLikelyChangedPullRequests) ?? false
        switch event.event {
        case .preToolUse where eventCommandChangesPullRequests:
            armedPullRequestInvalidations[event.sessionKey, default: []]
                .insert(event.toolUseId ?? Self.anyToolUseArm)
        case .postToolUse:
            var consumedArm = false
            if var armed = armedPullRequestInvalidations[event.sessionKey] {
                consumedArm = armed.remove(event.toolUseId ?? Self.anyToolUseArm) != nil
                armedPullRequestInvalidations[event.sessionKey] = armed.isEmpty ? nil : armed
            }
            if consumedArm || eventCommandChangesPullRequests {
                invalidateGitPullRequestCache(event.cwd)
            }
        default:
            break
        }
        refreshGitBranch(for: session, sessionKey: event.sessionKey, cwd: event.cwd)
        ensureGitRefreshLoop()

        let previousHostProcessId = session.hostProcessId
        session.updateClaudeRuntime(processId: event.claudeProcessId)
        session.updateClaudeAccount(configDir: event.claudeConfigDir, transcriptPath: event.transcriptPath)
        session.updateHerdrPane(event.herdrPaneId)
        session.updateTerminal(event.terminal)
        if event.provider == .claude {
            noteClaudeAccountSession(session.claudeConfigDirectory, session.claudeConfigDir)
        }
        session.updateCodexRuntime(processId: event.codexProcessId, origin: event.codexOrigin)
        session.updateDevinRuntime(processId: event.devinProcessId)
        if event.claudeProcessId != nil, let processId = session.claudeProcessId {
            refreshClaudeSessionName(for: session, sessionKey: event.sessionKey, processId: processId)
        } else if event.event == .stop, let processId = session.claudeProcessId {
            refreshClaudeSessionName(
                for: session,
                sessionKey: event.sessionKey,
                processId: processId,
                after: claudeSessionNameRecheckDelay
            )
        }
        if let hostProcessId = session.hostProcessId,
           hostProcessId != previousHostProcessId,
           let processId = pid_t(exactly: hostProcessId) {
            session.updateHostBundleIdentifier(resolveHostBundleIdentifier(processId))
        }
        if event.provider == .codex, let transcriptPath = event.transcriptPath {
            session.updateCodexThreadMetadata(
                transcriptPath: transcriptPath,
                metadata: nil
            )
        }

        let previousRequestId = session.pendingQuestionResponseContext?.requestId
        switch event.event {
        case .userPromptSubmitted:
            if event.userPrompt != nil || event.userPromptHasAttachments {
                session.recordUserPrompt(
                    event.userPrompt,
                    hasAttachments: event.userPromptHasAttachments,
                    imageAttachments: event.userPromptImageAttachments,
                    hasOtherAttachments: event.userPromptHasOtherAttachments
                )
            }
            session.clearRecentEvents()
            session.clearAssistantMessages()
            session.clearPendingQuestions()
            if Self.isLocalSlashCommand(event.userPrompt) {
                session.updateTask(.idle)
            } else {
                session.advanceSpinnerVerbForReply()
                session.updateTask(.working)
            }

        case .preCompact:
            session.updateTask(.compacting)

        case .sessionStarted:
            if isProcessing {
                session.updateTask(.working)
            }

        case .preToolUse:
            let toolInput = event.toolInput?.mapValues { $0.value }
            session.recordPreToolUse(tool: event.tool, toolInput: toolInput, toolUseId: event.toolUseId)
            if let path = MergeGuard.touchedFilePath(tool: event.tool, toolInput: toolInput, cwd: session.cwd) { session.noteTouchedFile(path) }
            if event.tool == "AskUserQuestion" {
                session.updateTask(.waiting)
                session.setPendingQuestions(
                    Self.parseQuestions(from: event.toolInput),
                    responseContext: Self.buildQuestionResponseContext(for: event, kind: .askUserQuestion)
                )
            } else {
                session.clearPendingQuestions()
                session.updateTask(.working)
            }

        case .permissionRequest:
            session.updateTask(.waiting)
            if event.tool == "AskUserQuestion" {
                session.setPendingQuestions(
                    Self.parseQuestions(from: event.toolInput),
                    responseContext: Self.buildQuestionResponseContext(for: event, kind: .askUserQuestion)
                )
            } else {
                let question = Self.buildPermissionQuestion(
                    provider: event.provider,
                    tool: event.tool,
                    toolInput: event.toolInput,
                    permissionSuggestions: event.permissionSuggestions
                )
                session.setPendingQuestions(
                    [question],
                    responseContext: Self.buildQuestionResponseContext(for: event, kind: .permissionRequest)
                )
            }

        case .postToolUse:
            let success = event.status != "error"
            session.recordPostToolUse(tool: event.tool, toolUseId: event.toolUseId, success: success)
            session.clearPendingQuestions()
            session.updateTask(.working)

        case .stop:
            session.clearPendingQuestions()
            session.clearRunningHelpers()
            if session.task != .idle { MergeGuard.refreshDiffIfNeeded(for: session) }
            session.updateTask(.idle)

        case .subagentStarted:
            let helperId = Self.helperIdentifier(for: event) ?? "\(Self.anonymousHelperPrefix)\(UUID().uuidString)"
            session.insertRunningHelper(helperId)

        case .subagentStop:
            if let helperId = Self.helperIdentifier(for: event) {
                session.removeRunningHelper(helperId)
            } else if let anonymousId = session.runningHelpers.first(where: { $0.hasPrefix(Self.anonymousHelperPrefix) }) {
                session.removeRunningHelper(anonymousId)
            }

        case .sessionEnded:
            session.endSession()
            removeSession(event.sessionKey)
        }

        // Once its card is cleared or replaced, nothing can answer that request, so free its waiting hook.
        if let previousRequestId,
           event.event == .sessionEnded || session.pendingQuestionResponseContext?.requestId != previousRequestId {
            HookInteractionResponseBroker.shared.abandonWait(requestId: previousRequestId)
        }

        return session
    }

    func displaySessionNumber(for session: SessionData) -> Int {
        displaySessionNumbersById[session.id] ?? 1
    }

    func displaySessionLabel(for session: SessionData) -> String {
        let number = displaySessionNumber(for: session)
        guard let name = session.claudeSessionName else {
            return "\(session.projectName) #\(number)"
        }
        let isShared = sessions.values.contains { $0 !== session && $0.claudeSessionName == name }
        return isShared ? "\(name) #\(number)" : name
    }

    /// A short name for tight places (the flock strip): the number only when another session shares the name.
    func shortLabel(for session: SessionData) -> String {
        let name = session.claudeSessionName ?? session.projectName
        let isShared = sessions.values.contains { other in
            other !== session && (other.claudeSessionName ?? other.projectName) == name
        }
        return isShared ? "\(name) #\(displaySessionNumber(for: session))" : name
    }

    func displayTitle(for session: SessionData) -> String {
        let label = displaySessionLabel(for: session)
        if let detail = session.codexTitle ?? session.lastUserPrompt {
            return "\(label) · \(detail.truncatedForPrompt())"
        }
        return label
    }

    private func getOrCreateSession(
        sessionKey: ProviderSessionKey,
        cwd: String,
        isInteractive: Bool,
        sessionStartTime: Date?
    ) -> SessionData {
        if let existing = sessions[sessionKey] {
            return existing
        }

        let session = SessionData(
            sessionKey: sessionKey,
            cwd: cwd,
            isInteractive: isInteractive,
            sessionStartTime: sessionStartTime ?? Date()
        )
        sessions[sessionKey] = session
        recomputeDisplaySessionNumbers()
        postActiveSessionCountChange()

        if activeSessionCount == 1 {
            selectedSessionKey = session.sessionKey
            selectedAt = Date()
        } else {
            selectedSessionKey = nil
            selectedAt = nil
        }

        return session
    }

    nonisolated static func commandLikelyChangedPullRequests(_ command: String) -> Bool {
        let gitPush = #"(^|[\s;&|(])git(\s+(-C\s+\S+|-\S+))*\s+push\b"#
        let ghPr = #"(^|[\s;&|(])gh\s+pr\b"#
        return command.range(of: gitPush, options: .regularExpression) != nil
            || command.range(of: ghPr, options: .regularExpression) != nil
    }

    private func ensureGitRefreshLoop() {
        guard gitRefreshTask == nil else { return }
        gitRefreshTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: gitRefreshInterval)
                guard !Task.isCancelled else { return }
                if sessions.isEmpty {
                    gitRefreshTask = nil
                    return
                }
                let activityCutoff = Date().addingTimeInterval(-Self.gitRefreshActivityWindow)
                for (sessionKey, session) in sessions where session.lastActivity > activityCutoff {
                    refreshGitBranch(for: session, sessionKey: sessionKey, cwd: session.cwd)
                }
            }
        }
    }

    private enum RefreshKind { case gitBranch, sessionName, permissionMode }
    private struct RefreshKey: Hashable {
        let session: ProviderSessionKey
        let kind: RefreshKind
    }

    /// Latest request per session and kind wins: resolves off the main actor, then applies only if the
    /// session is still the same object and no newer request of this kind started meanwhile.
    private func refreshLatest<T: Sendable>(
        _ kind: RefreshKind,
        session: SessionData,
        sessionKey: ProviderSessionKey,
        after delay: Duration = .zero,
        resolve: @escaping @Sendable () -> T,
        apply: @escaping @MainActor (T) -> Void
    ) {
        let key = RefreshKey(session: sessionKey, kind: kind)
        let generation = (refreshGenerations[key] ?? 0) + 1
        refreshGenerations[key] = generation
        Task.detached(priority: .utility) {
            if delay > .zero {
                try? await Task.sleep(for: delay)
            }
            let value = resolve()
            await MainActor.run {
                guard self.sessions[sessionKey] === session,
                      self.refreshGenerations[key] == generation else { return }
                apply(value)
            }
        }
    }

    private func refreshGitBranch(for session: SessionData, sessionKey: ProviderSessionKey, cwd: String) {
        let resolvePullRequest = resolveGitPullRequest
        refreshLatest(.gitBranch, session: session, sessionKey: sessionKey) {
            GitBranchReader.branch(forRepositoryAt: cwd)
        } apply: { branch in
            if session.gitBranch != branch {
                session.updateGitPullRequest(nil)
            }
            session.updateGitBranch(branch)
            Task.detached(priority: .utility) {
                let lookup = branch.map { resolvePullRequest($0, cwd) } ?? .resolved(nil)
                await MainActor.run {
                    guard self.sessions[sessionKey] === session,
                          session.gitBranch == branch,
                          case .resolved(let pullRequest) = lookup else { return }
                    session.updateGitPullRequest(pullRequest)
                }
            }
        }
    }

    private func backfillPromptIfNeeded(for session: SessionData, event: HookEvent) {
        guard event.provider == .claude,
              event.event != .userPromptSubmitted,
              session.lastUserPrompt == nil,
              let transcriptPath = event.transcriptPath, !transcriptPath.isEmpty,
              promptBackfillAttempted.insert(event.sessionKey).inserted else { return }
        let sessionKey = event.sessionKey
        Task.detached(priority: .utility) {
            guard let prompt = ClaudeLastPromptReader.lastPrompt(transcriptPath: transcriptPath) else { return }
            await MainActor.run {
                guard self.sessions[sessionKey] === session else { return }
                session.backfillUserPrompt(prompt)
            }
        }
    }

    private func refreshClaudeSessionName(
        for session: SessionData,
        sessionKey: ProviderSessionKey,
        processId: Int,
        after delay: Duration = .zero
    ) {
        let resolve = resolveClaudeSessionName
        let sessionId = session.rawSessionId
        let configDirectory = session.claudeConfigDirectory
        refreshLatest(.sessionName, session: session, sessionKey: sessionKey, after: delay) {
            resolve(processId, sessionId, configDirectory)
        } apply: { name in
            let previousName = session.claudeSessionName
            session.updateClaudeSessionName(name)
            if session.claudeSessionName != previousName {
                self.recomputeDisplaySessionNumbers()
            }
        }
    }

    private func refreshCodexPermissionMode(
        for session: SessionData,
        sessionKey: ProviderSessionKey,
        transcriptPath: String?
    ) {
        guard let transcriptPath, !transcriptPath.isEmpty else { return }
        let resolve = resolveCodexPermissionMode
        refreshLatest(.permissionMode, session: session, sessionKey: sessionKey) {
            resolve(transcriptPath)
        } apply: { mode in
            if let mode { session.updatePermissionMode(mode) }
        }
    }

    private func removeSession(_ sessionKey: ProviderSessionKey) {
        sessions.removeValue(forKey: sessionKey)
        for kind in [RefreshKind.gitBranch, .sessionName, .permissionMode] {
            refreshGenerations.removeValue(forKey: RefreshKey(session: sessionKey, kind: kind))
        }
        promptBackfillAttempted.remove(sessionKey)
        armedPullRequestInvalidations.removeValue(forKey: sessionKey)
        recomputeDisplaySessionNumbers()
        postActiveSessionCountChange()

        if selectedSessionKey == sessionKey {
            selectedSessionKey = nil
            selectedAt = nil
        }

        if selectedSessionKey == nil, activeSessionCount == 1 {
            selectedSessionKey = sessions.keys.first
            selectedAt = Date()
        }
    }

    func dismissSession(_ sessionKey: ProviderSessionKey) {
        if let requestId = sessions[sessionKey]?.pendingQuestionResponseContext?.requestId {
            HookInteractionResponseBroker.shared.abandonWait(requestId: requestId)
        }
        sessions[sessionKey]?.endSession()
        removeSession(sessionKey)
    }

    func codexThreadMetadataRequests() -> [CodexThreadMetadataRequest] {
        sessions.values.compactMap { session in
            guard let transcriptPath = session.codexTranscriptPath else { return nil }
            return CodexThreadMetadataRequest(
                sessionKey: session.sessionKey,
                transcriptPath: transcriptPath
            )
        }
    }

    func codexCompactionSignalRequests() -> [CodexCompactionSignalRequest] {
        sessions.values.compactMap { session in
            // Compaction only shows while a turn runs, so idle threads don't need the logs query.
            guard session.isCodexThreadBacked, session.isProcessing else { return nil }
            return CodexCompactionSignalRequest(
                sessionKey: session.sessionKey,
                threadId: session.rawSessionId
            )
        }
    }

    func resolveCodexThreadMetadata(_ requests: [CodexThreadMetadataRequest]) async -> [CodexThreadMetadataUpdate] {
        let resolver = resolveCodexMetadata
        let transcriptExists = codexTranscriptExists
        return await Task.detached(priority: .utility) {
            Self.makeCodexThreadMetadataUpdates(
                requests: requests,
                resolver: resolver,
                transcriptExists: transcriptExists
            )
        }.value
    }

    private nonisolated static func makeCodexThreadMetadataUpdates(
        requests: [CodexThreadMetadataRequest],
        resolver: @Sendable ([String]) -> [String: CodexThreadMetadata],
        transcriptExists: @Sendable (String) -> Bool
    ) -> [CodexThreadMetadataUpdate] {
        let metadataByPath = resolver(requests.map(\.transcriptPath))
        return requests.map { request in
            let metadata = metadataByPath[request.transcriptPath]
            return CodexThreadMetadataUpdate(
                sessionKey: request.sessionKey,
                transcriptPath: request.transcriptPath,
                metadata: metadata,
                transcriptExists: metadata != nil || transcriptExists(request.transcriptPath)
            )
        }
    }

    func resolveCodexCompactionSignals(_ requests: [CodexCompactionSignalRequest]) async -> [CodexCompactionSignalUpdate] {
        let resolver = resolveCodexCompactionSignals
        return await Task.detached(priority: .utility) {
            let signalsByThreadId = resolver(Array(Set(requests.map(\.threadId))))
            return requests.map { request in
                CodexCompactionSignalUpdate(
                    sessionKey: request.sessionKey,
                    signal: signalsByThreadId[request.threadId]
                )
            }
        }.value
    }

    func applyCodexThreadMetadata(_ updates: [CodexThreadMetadataUpdate]) -> [SessionData] {
        var closedSessions: [SessionData] = []

        for update in updates {
            guard let session = sessions[update.sessionKey],
                  session.codexTranscriptPath == update.transcriptPath else {
                continue
            }

            // WHY: Deleting a chat in the Codex app removes its thread row and
            // rollout file without firing a hook. Require both to be gone, and the
            // row to have been seen before, so a failed sqlite read or a thread
            // that hasn't been written yet doesn't drop a live session.
            let isDeleted = update.metadata == nil
                && session.hasResolvedCodexThread
                && !update.transcriptExists

            session.updateCodexThreadMetadata(
                transcriptPath: update.transcriptPath,
                metadata: update.metadata
            )

            if session.codexArchived || isDeleted {
                closedSessions.append(session)
            }
        }

        return closedSessions
    }

    func applyCodexCompactionSignals(_ updates: [CodexCompactionSignalUpdate]) {
        for update in updates {
            sessions[update.sessionKey]?.updateCodexCompactionSignal(update.signal)
        }
    }

    func recordAssistantMessages(_ messages: [AssistantMessage], for sessionKey: ProviderSessionKey) {
        guard let session = sessions[sessionKey] else { return }
        session.recordAssistantMessages(messages)
    }

    func updateContextTokens(_ tokens: Int, peak: Int?, for sessionKey: ProviderSessionKey) {
        sessions[sessionKey]?.updateContextTokens(tokens, peak: peak)
    }

    func updateFastMode(_ isFastMode: Bool, for sessionKey: ProviderSessionKey) {
        sessions[sessionKey]?.updateFastMode(isFastMode)
    }

    func session(for sessionKey: ProviderSessionKey) -> SessionData? {
        sessions[sessionKey]
    }

    @discardableResult
    func answerPendingQuestions(
        in sessionKey: ProviderSessionKey,
        selectedOptionIndexesByQuestion: [Int: Int],
        customAnswersByQuestion: [Int: String] = [:]
    ) -> Bool {
        guard let session = sessions[sessionKey],
              let context = session.pendingQuestionResponseContext,
              !session.pendingQuestions.isEmpty else {
            return false
        }

        if context.kind == .permissionRequest {
            return answerPermissionRequest(
                session: session,
                context: context,
                selectedOptionIndexesByQuestion: selectedOptionIndexesByQuestion
            )
        }

        var answers: [String: String] = [:]
        for questionIndex in session.pendingQuestions.indices {
            if let customAnswer = customAnswersByQuestion[questionIndex]?.trimmingCharacters(in: .whitespacesAndNewlines),
               !customAnswer.isEmpty {
                let question = session.pendingQuestions[questionIndex]
                answers[question.question] = customAnswer
                continue
            }

            guard let optionIndex = selectedOptionIndexesByQuestion[questionIndex] else {
                return false
            }

            let question = session.pendingQuestions[questionIndex]
            guard question.options.indices.contains(optionIndex) else { return false }

            let option = question.options[optionIndex]
            guard !PendingQuestion.isFreeTextOptionLabel(option.label) else {
                return false
            }

            answers[question.question] = option.label
        }

        guard let responseData = HookInteractionResponse.makeAskUserQuestionResponse(
            hookEventName: context.hookEventName,
            toolInput: context.toolInput,
            answers: answers
        ) else {
            return false
        }

        guard HookInteractionResponseBroker.shared.submitResponse(
            responseData,
            for: context.requestId
        ) else {
            session.clearPendingQuestions()
            session.updateTask(.idle)
            return false
        }

        let answerTexts = session.pendingQuestions.indices.compactMap { answers[session.pendingQuestions[$0].question] }
        let singleOption = session.pendingQuestions.count == 1 && customAnswersByQuestion[0] == nil ? selectedOptionIndexesByQuestion[0] : nil
        session.recordAnswer(SessionAnswer(
            id: SessionAnswer.landingId(requestId: context.requestId, optionIndex: singleOption),
            timestamp: Date(),
            text: SessionAnswer.questionText(answers: answerTexts)
        ))
        session.clearPendingQuestions()
        session.updateTask(.working)
        return true
    }

    private func answerPermissionRequest(
        session: SessionData,
        context: PendingQuestionResponseContext,
        selectedOptionIndexesByQuestion: [Int: Int],
        by actor: ApprovalActor = .user
    ) -> Bool {
        guard selectedOptionIndexesByQuestion.count == 1,
              let optionIndex = selectedOptionIndexesByQuestion[0],
              let question = session.pendingQuestions.first,
              question.options.indices.contains(optionIndex),
              let decision = PermissionRequestDecision(optionLabel: question.options[optionIndex].label),
              let responseData = HookInteractionResponse.makePermissionRequestResponse(
                decision: decision,
                hookEventName: context.hookEventName,
                toolInput: context.toolInput,
                permissionSuggestions: context.permissionSuggestions
              ) else {
            return false
        }

        guard HookInteractionResponseBroker.shared.submitResponse(
            responseData,
            for: context.requestId
        ) else {
            session.clearPendingQuestions()
            session.updateTask(.idle)
            return false
        }

        recordApprovalDecision(
            session: session,
            context: context,
            decision: decision.approvalDecision,
            by: actor,
            optionIndex: optionIndex
        )
        session.clearPendingQuestions()
        session.updateTask(.working)
        return true
    }

    static func pendingPermissionSessions(from sessions: [SessionData]) -> [SessionData] {
        sessions.filter { session in
            !session.pendingQuestions.isEmpty &&
            session.pendingQuestionResponseContext?.kind == .permissionRequest
        }
    }

    static func approvableSafePermissionSessions(
        from sessions: [SessionData],
        excludedAccountKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> [SessionData] {
        let pending = pendingPermissionSessions(from: sessions)
        guard pending.count >= 2 else { return [] }

        return pending.filter { session in
            guard let context = session.pendingQuestionResponseContext else { return false }
            if session.provider == .claude {
                guard let configDirectory = session.claudeConfigDirectory else { return false }
                let accountKey = ClaudeAccountStore.key(for: configDirectory)
                guard !excludedAccountKeys.contains(accountKey) else { return false }
            }
            let classification = context.permissionRiskClassification(fallbackCwd: session.cwd, home: home)
            return classification?.risk == .safe
        }
    }

    @discardableResult
    func approveAllSafePermissionRequests(
        excludedAccountKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> Int {
        let safeSessions = Self.approvableSafePermissionSessions(
            from: sortedSessions,
            excludedAccountKeys: excludedAccountKeys,
            home: home
        )
        var approvedCount = 0
        for session in safeSessions {
            guard let context = session.pendingQuestionResponseContext,
                  let allowOnceIndex = session.pendingQuestions.first?.options.firstIndex(where: {
                      $0.label == PermissionRequestDecision.allowOnceLabel
                  }) else {
                continue
            }
            if answerPermissionRequest(
                session: session,
                context: context,
                selectedOptionIndexesByQuestion: [0: allowOnceIndex],
                by: .approveAll
            ) {
                approvedCount += 1
            }
        }
        return approvedCount
    }

    @discardableResult
    func cancelPendingQuestion(in sessionKey: ProviderSessionKey) -> Bool {
        guard let session = sessions[sessionKey],
              !session.pendingQuestions.isEmpty else {
            return false
        }

        // .working only when the broker actually relays the deny back to the hook;
        // otherwise Claude isn't waiting on us, so drop to .idle.
        let context = session.pendingQuestionResponseContext
        let denySubmitted: Bool
        if let context,
           let responseData = Self.cancellationResponse(for: context) {
            denySubmitted = HookInteractionResponseBroker.shared.submitResponse(
                responseData,
                for: context.requestId
            )
        } else {
            denySubmitted = false
        }

        if denySubmitted, let context, context.kind == .permissionRequest {
            recordApprovalDecision(
                session: session,
                context: context,
                decision: .deny,
                by: .collapsed
            )
        }

        session.clearPendingQuestions()
        session.updateTask(denySubmitted ? .working : .idle)
        return true
    }

    private func recordApprovalDecision(
        session: SessionData,
        context: PendingQuestionResponseContext,
        decision: ApprovalDecision,
        by actor: ApprovalActor,
        optionIndex: Int? = nil
    ) {
        session.recordAnswer(SessionAnswer(
            id: SessionAnswer.landingId(requestId: context.requestId, optionIndex: optionIndex),
            timestamp: Date(),
            text: SessionAnswer.permissionText(decision: decision, tool: context.tool)
        ))
        let effectiveCwd = context.cwd.isEmpty ? session.cwd : context.cwd
        let rawInput = context.toolInput?.mapValues(\.value)
        let risk = PermissionRisk.classify(
            tool: context.tool,
            toolInput: rawInput,
            cwd: effectiveCwd
        ).risk
        let summary = ApprovalLog.makeSummary(tool: context.tool, toolInput: rawInput)
        approvalLog.append(ApprovalRecord(
            time: Date(),
            provider: session.provider,
            sessionId: session.rawSessionId,
            cwd: effectiveCwd,
            tool: context.tool,
            risk: risk,
            decision: decision,
            by: actor,
            summary: summary
        ))
    }

    private static func cancellationResponse(for context: PendingQuestionResponseContext) -> Data? {
        switch context.kind {
        case .askUserQuestion:
            HookInteractionResponse.makeAskUserQuestionCancellationResponse(
                hookEventName: context.hookEventName
            )
        case .permissionRequest:
            HookInteractionResponse.makePermissionRequestResponse(
                decision: .deny,
                hookEventName: context.hookEventName,
                toolInput: context.toolInput,
                permissionSuggestions: context.permissionSuggestions
            )
        }
    }

#if DEBUG
    func setApprovalLogForTesting(_ log: ApprovalLog) {
        approvalLog = log
    }

    func refreshCodexThreadMetadataForTesting() -> [SessionData] {
        let updates = Self.makeCodexThreadMetadataUpdates(
            requests: codexThreadMetadataRequests(),
            resolver: resolveCodexMetadata,
            transcriptExists: codexTranscriptExists
        )
        return applyCodexThreadMetadata(updates)
    }

    func refreshCodexCompactionSignalsForTesting() {
        let requests = codexCompactionSignalRequests()
        let signalsByThreadId = resolveCodexCompactionSignals(Array(Set(requests.map(\.threadId))))
        let updates = requests.map { request in
            CodexCompactionSignalUpdate(
                sessionKey: request.sessionKey,
                signal: signalsByThreadId[request.threadId]
            )
        }
        applyCodexCompactionSignals(updates)
    }

    func setCodexMetadataResolverForTesting(_ resolver: @escaping @Sendable (String) -> CodexThreadMetadata?) {
        resolveCodexMetadata = { transcriptPaths in
            var metadataByPath: [String: CodexThreadMetadata] = [:]
            for transcriptPath in transcriptPaths {
                metadataByPath[transcriptPath] = resolver(transcriptPath)
            }
            return metadataByPath
        }
    }

    func setCodexMetadataBatchResolverForTesting(
        _ resolver: @escaping @Sendable ([String]) -> [String: CodexThreadMetadata]
    ) {
        resolveCodexMetadata = resolver
    }

    func setCodexTranscriptExistsForTesting(_ transcriptExists: @escaping @Sendable (String) -> Bool) {
        codexTranscriptExists = transcriptExists
    }

    func setCodexCompactionSignalResolverForTesting(_ resolver: @escaping @Sendable ([String]) -> [String: CodexCompactionSignal]) {
        resolveCodexCompactionSignals = resolver
    }

    func setCodexPermissionModeResolverForTesting(_ resolver: @escaping @Sendable (String) -> String?) {
        resolveCodexPermissionMode = resolver
    }

    func setGitPullRequestResolverForTesting(_ resolver: @escaping @Sendable (String, String) -> GitPullRequestLookup) {
        resolveGitPullRequest = resolver
    }

    func setGitPullRequestCacheInvalidatorForTesting(_ invalidator: @escaping @Sendable (String) -> Void) {
        invalidateGitPullRequestCache = invalidator
    }

    func setClaudeAccountObserverForTesting(_ observer: @escaping @MainActor (URL?, String?) -> Void) {
        noteClaudeAccountSession = observer
    }

    func setLastUsedProviderRecorderForTesting(_ recorder: @escaping @MainActor (AgentProvider) -> Void) {
        recordLastUsedProvider = recorder
    }

    func setClaudeSessionNameRecheckDelayForTesting(_ delay: Duration) {
        claudeSessionNameRecheckDelay = delay
    }

    func setClaudeSessionNameResolverForTesting(_ resolver: @escaping @Sendable (Int, String, URL?) -> String?) {
        resolveClaudeSessionName = resolver
    }

    func setHostBundleIdentifierResolverForTesting(_ resolver: @escaping @MainActor (pid_t) -> String?) {
        resolveHostBundleIdentifier = resolver
    }

    func resetHostBundleIdentifierResolverForTesting() {
        resolveHostBundleIdentifier = { processId in
            TerminalJumpService.shared.hostBundleIdentifier(hosting: processId)
        }
    }

    func setGitRefreshIntervalForTesting(_ interval: Duration) {
        gitRefreshInterval = interval
        gitRefreshTask?.cancel()
        gitRefreshTask = nil
    }

    func resetTestingHooks() {
        gitRefreshInterval = .seconds(30)
        gitRefreshTask?.cancel()
        gitRefreshTask = nil
        resolveCodexPermissionMode = { transcriptPath in
            CodexPermissionModeReader.shared.mode(forTranscriptAt: transcriptPath)
        }
        resolveGitPullRequest = { branch, cwd in
            GitPullRequestResolver.shared.lookup(forBranch: branch, repositoryAt: cwd)
        }
        invalidateGitPullRequestCache = { cwd in
            GitPullRequestResolver.shared.invalidate(repositoryAt: cwd)
        }
        resolveCodexMetadata = { transcriptPaths in
            CodexThreadMetadataResolver.metadata(forTranscriptPaths: transcriptPaths)
        }
        resolveCodexCompactionSignals = { threadIds in
            CodexCompactionSignalResolver.latestSignals(threadIds: threadIds)
        }
        codexTranscriptExists = { transcriptPath in
            FileManager.default.fileExists(atPath: transcriptPath)
        }
        resolveClaudeSessionName = { processId, sessionId, directory in
            ClaudeSessionNameReader.name(forProcessId: processId, sessionId: sessionId, in: directory)
        }
        claudeSessionNameRecheckDelay = Self.defaultClaudeSessionNameRecheckDelay
        noteClaudeAccountSession = { directory, configDir in
            ClaudeAccountStore.shared.noteSession(directory: directory, rawConfigDir: configDir)
        }
        recordLastUsedProvider = Self.persistLastUsedProvider
    }
#endif

    private static func persistLastUsedProvider(_ provider: AgentProvider) {
        if AppSettings.lastUsedAgentProvider != provider {
            AppSettings.lastUsedAgentProvider = provider
        }
    }

    private func postActiveSessionCountChange() {
        NotificationCenter.default.post(
            name: .sessionStoreActiveSessionCountDidChange,
            object: self
        )
    }

    private func recomputeDisplaySessionNumbers() {
        let groupedSessions = Dictionary(grouping: sessions.values) { session in
            session.claudeSessionName.map { "name:\($0)" } ?? "project:\(session.projectName)"
        }
        var displayNumbers: [String: Int] = [:]

        for projectSessions in groupedSessions.values {
            let orderedSessions = projectSessions.sorted { lhs, rhs in
                if lhs.sessionStartTime != rhs.sessionStartTime {
                    return lhs.sessionStartTime < rhs.sessionStartTime
                }
                return lhs.id < rhs.id
            }

            for (index, session) in orderedSessions.enumerated() {
                displayNumbers[session.id] = index + 1
            }
        }

        displaySessionNumbersById = displayNumbers
    }

    private static func parseQuestions(from toolInput: [String: AnyCodable]?) -> [PendingQuestion] {
        guard let input = toolInput?.mapValues({ $0.value }),
              let questions = input["questions"] as? [[String: Any]] else { return [] }

        return questions.compactMap { q in
            guard let questionText = q["question"] as? String else { return nil }
            let header = q["header"] as? String
            let rawOptions = q["options"] as? [[String: Any]] ?? []
            let options = rawOptions.compactMap { opt -> (label: String, description: String?)? in
                guard let label = opt["label"] as? String else { return nil }
                return (label: label, description: opt["description"] as? String)
            }
            return PendingQuestion(
                question: questionText,
                header: header,
                options: Self.optionsWithFreeTextChoice(options)
            )
        }
    }

    private static func optionsWithFreeTextChoice(
        _ options: [(label: String, description: String?)]
    ) -> [(label: String, description: String?)] {
        let regularOptions = options.filter { !PendingQuestion.isFreeTextOptionLabel($0.label) }
        return regularOptions + [(label: PendingQuestion.freeTextOptionLabel, description: nil)]
    }

    private static func buildQuestionResponseContext(
        for event: HookEvent,
        kind: PendingQuestionResponseContext.Kind
    ) -> PendingQuestionResponseContext? {
        guard event.provider == .claude,
              let requestId = event.interactionRequestId else {
            return nil
        }

        return PendingQuestionResponseContext(
            requestId: requestId,
            hookEventName: event.event.rawValue,
            tool: event.tool,
            toolInput: event.toolInput,
            permissionSuggestions: event.permissionSuggestions,
            cwd: event.cwd,
            kind: kind
        )
    }

    private static let localSlashCommands: Set<String> = [
        "/clear", "/help", "/cost", "/status",
        "/vim", "/fast", "/model", "/login", "/logout",
    ]

    static func isLocalSlashCommand(_ prompt: String?) -> Bool {
        guard let prompt, prompt.hasPrefix("/") else { return false }
        let command = String(prompt.prefix(while: { !$0.isWhitespace }))
        return localSlashCommands.contains(command)
    }

    private static func buildPermissionQuestion(
        provider: AgentProvider,
        tool: String?,
        toolInput: [String: AnyCodable]?,
        permissionSuggestions: [AnyCodable]?
    ) -> PendingQuestion {
        let toolName = tool ?? String(localized: "Tool", comment: "Stands in for the tool's name in a permission request that doesn't give one.")
        let input = toolInput?.mapValues { $0.value }
        let description = Self.permissionQuestionText(provider: provider, tool: tool, toolInput: input)
        var options: [(label: String, description: String?)] = [
            (label: PermissionRequestDecision.allowOnceLabel, description: nil),
        ]
        if HookInteractionResponse.hasRememberablePermissionSuggestion(permissionSuggestions) {
            options.append((
                label: PermissionRequestDecision.allowAndRememberLabel,
                description: HookInteractionResponse.rememberedRuleDescription(permissionSuggestions)
            ))
        }
        options.append((label: PermissionRequestDecision.denyLabel, description: nil))

        return PendingQuestion(
            question: description ?? String(localized: "\(toolName) wants to proceed", comment: "A permission request for a tool call; the argument is the tool's name."),
            header: tool.map { String(localized: "Permission Request") + " · " + $0 } ?? String(localized: "Permission Request"),
            options: options,
            planPreview: tool == "ExitPlanMode" ? (input?["plan"] as? String) : nil,
            diffPreview: DiffPeek.lines(tool: tool, toolInput: input)
        )
    }

    private static func permissionQuestionText(
        provider: AgentProvider,
        tool: String?,
        toolInput: [String: Any]?
    ) -> String? {
        if provider == .codex,
           let justification = toolInput?["justification"] as? String,
           !justification.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return justification
        }

        return SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
    }

    private static let anonymousHelperPrefix = "anon:"

    private static func helperIdentifier(for event: HookEvent) -> String? {
        if let agentId = event.agentId, !agentId.isEmpty {
            return agentId
        }
        if let toolUseId = event.toolUseId, !toolUseId.isEmpty {
            return toolUseId
        }
        return nil
    }

    private static func isProcessingStatus(_ status: String) -> Bool {
        status != "waiting_for_input" && status != "ended"
    }
}
