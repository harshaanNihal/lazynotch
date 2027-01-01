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
    /// The hookless agent whose screen is open in the panel, by name; nil when none is.
    var openHooklessAgent: String?
    private var displaySessionNumbersById: [String: Int] = [:]
    private(set) var dependencies = SessionStoreDependencies.live
    private var refreshGenerations: [RefreshKey: Int] = [:]
    // Sessions whose name was already looked up by session id; the scan reads every registry, so it runs once.
    private var claudeSessionNamesLookedUpBySessionId: Set<ProviderSessionKey> = []
    /// A session's SessionStart arrives before it has any visible content. The start time is kept for its first real event.
    private(set) var pendingSessionStartTimes: [ProviderSessionKey: Date] = [:]
    private static let pendingSessionStartMaxAge: TimeInterval = 10 * 60
    /// Set by LazyNotchStateMachine: runs the effects only a runner can (watchers, timers, sounds) for writers that have no
    /// runner of their own, such as the approval card and the sleep timer.
    @ObservationIgnored var runnerSink: (@MainActor (SessionApplyResult) -> Void)?
    /// Called after every apply; the runner uses it to keep the wait reminders in step with the roster.
    @ObservationIgnored var onApplied: (@MainActor () -> Void)?
    /// Saving sessions across relaunches (C2). Off until AppDelegate calls `startPersisting`, so tests never write.
    @ObservationIgnored var persistence = SessionPersistenceState()
    /// Where `agents` reads Herdr and the process scan. Tests replace it, so they never run a real scan or call Herdr.
    /// T3 Code delegations by the delegate's thread, so its session sits under the chat that started it.
    var t3Delegations: [String: T3Delegation] = [:]
    /// Threads already checked against T3 Code's database; each lookup starts a process, so it runs once.
    @ObservationIgnored var t3ThreadsLookedUp: Set<String> = []
    @ObservationIgnored var hooklessInputs: @MainActor () -> HooklessInputs = { .live }
    /// The last claim and what it was made from. `claim` reads the disk to resolve folders, so a read with no input change reuses it.
    @ObservationIgnored var rosterCache: (key: RosterKey, claimed: ClaimedRoster)?
    private var gitRefreshTask: Task<Void, Never>?
    private static let gitRefreshActivityWindow: TimeInterval = 900

    private init() {}

    var selectedSessionId: String? {
        selectedSessionKey?.stableId
    }

    var sortedSessions: [SessionData] {
        Self.sorted(Array(sessions.values))
    }

    /// Finished-but-unseen, then working, then the rest; latest activity first within each. Needs-you is not a tier
    /// here: every reader that puts it first already says so (`leadSession`, the ears' picker, `FlockRoster.ordered`),
    /// and `latestSession` stays "the most recent", not "the one that needs you".
    static func sorted(_ sessions: [SessionData]) -> [SessionData] {
        func rank(_ s: SessionData) -> Int {
            if s.unseen != nil { return 0 }
            return s.isProcessing ? 1 : 2
        }
        return sessions.sorted { lhs, rhs in
            let (l, r) = (rank(lhs), rank(rhs))
            return l != r ? l < r : lhs.lastActivity > rhs.lastActivity
        }
    }

    /// Fixed order for lists the user scans and clicks: oldest session first, so rows never swap on an event.
    var stableSessions: [SessionData] {
        sessions.values.sorted { lhs, rhs in
            lhs.sessionStartTime == rhs.sessionStartTime ? lhs.id < rhs.id : lhs.sessionStartTime < rhs.sessionStartTime
        }
    }

    /// Sessions that need the user come first; the rest keep the stable `stableSessions` order.
    /// T3 Code delegates that sit in their chat's feed are left out, as they are of the flock.
    var needsYouFirstSessions: [SessionData] {
        let grouped = groupedT3DelegateIds
        return Self.needsYouFirst(grouped.isEmpty ? stableSessions : stableSessions.filter { !grouped.contains($0.id) })
    }

    static func needsYouFirst(_ sessions: [SessionData]) -> [SessionData] {
        func needsYou(_ s: SessionData) -> Bool { PetMood(task: s.state.task, isProcessing: s.isProcessing) == .needsYou }
        return sessions.filter(needsYou) + sessions.filter { !needsYou($0) }
    }

    /// The sessions the picker and Fleet show: a delegate that sits in its chat's feed isn't one more.
    var activeSessionCount: Int {
        t3Delegations.isEmpty ? sessions.count : fleetSessions.count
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
        return fleetSessions.first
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
        markSeen(sessionKey)
    }

    /// The user looked at this session (opened its feed, jumped to its terminal, focused its pane): its finished turn is seen.
    func markSeen(_ sessionKey: ProviderSessionKey) {
        guard sessions[sessionKey]?.unseen != nil else { return }
        apply(AgentObservation(sessionKey: sessionKey, context: nil, kind: .seen))
    }

    /// Herdr says these panes have the keyboard in a terminal that is in front: their finished turns are seen.
    func markSeen(herdrPaneIds: Set<String>) {
        for session in sessions.values where session.unseen != nil {
            if let pane = session.herdrPaneId, herdrPaneIds.contains(pane) { markSeen(session.sessionKey) }
        }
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

    /// The single entry point: every change to a session's lifecycle is an observation reduced here.
    /// The store runs the effects that are lookups on its own sessions and returns the rest for the runner. With `runEffects`
    /// they also go to `runnerSink`; LazyNotchStateMachine passes false and runs them itself, in order, with its own context.
    @discardableResult
    func apply(
        _ observation: AgentObservation,
        now: Date = Date(),
        startsPending: Bool = true,
        runEffects: Bool = true
    ) -> SessionApplyResult {
        trimPendingSessionStartTimes(now: now)
        let sessionKey = observation.sessionKey
        var observation = observation
        if var context = observation.context {
            context.transcriptPath = ConversationParser.resolvedTranscriptPath(
                for: sessionKey.provider,
                sessionId: sessionKey.rawSessionId,
                cwd: context.cwd,
                transcriptPath: context.reportedTranscriptPath
            )
            observation.context = context
        }
        let existing = sessions[sessionKey]
        if case .restored = observation.kind, existing != nil {
            return deliver(SessionApplyResult(session: existing, effects: []), runEffects: runEffects)
        }

        // WHY: SessionStart fires before there is any user-visible content for a brand new chat. Track it immediately,
        // but don't surface a blank session until later events give us real prompt/reply/tool content.
        if case .sessionStarted = observation.kind, existing == nil, startsPending, let context = observation.context {
            pendingSessionStartTimes[sessionKey] = now
            let fresh = SessionLifecycle(cwd: context.cwd, isInteractive: context.isInteractive ?? true, lastActivity: now)
            let (_, effects) = SessionReducer.reduce(fresh, observation, capabilities: sessionKey.provider.capabilities, now: now)
            return deliver(SessionApplyResult(session: nil, effects: effects.filter(\.isPendingStartEffect)), runEffects: runEffects)
        }

        if observation.kind.isActivity {
            // Remember the active provider so idle usage defaults to the most recently used one.
            dependencies.recordLastUsedProvider(sessionKey.provider)
        }
        let isNewSession = existing == nil
        let isRestore: Bool = if case .restored = observation.kind { true } else { false }
        let session: SessionData
        if let existing {
            session = existing
        } else if let context = observation.context {
            session = createSession(
                sessionKey: sessionKey,
                cwd: context.cwd,
                isInteractive: context.isInteractive ?? true,
                sessionStartTime: pendingSessionStartTimes.removeValue(forKey: sessionKey)
            )
        } else if case .restored(let record) = observation.kind {
            session = createSession(
                sessionKey: sessionKey,
                cwd: record.cwd,
                isInteractive: record.interactive ?? true,
                sessionStartTime: record.startedAt
            )
            session.updateHostBundleIdentifier(record.hostBundleId)
        } else {
            // Only a hook can introduce a session. A timer, the transcript or the user acting on a gone session does nothing.
            return deliver(SessionApplyResult(session: nil, effects: []), runEffects: runEffects)
        }

        var (next, reduced) = SessionReducer.reduce(
            session.lifecycle, observation, capabilities: session.capabilities, now: now,
            terminalFocused: dependencies.isTerminalFocused(),
            finishIsFinal: finishIsFinal(observation, session: session)
        )
        if !isRestore, let processId = next.runtime.processId {
            // Read the start time now, while the pid is surely the agent's, so a later reuse is detectable.
            if processId != session.lifecycle.runtime.processId { next.runtime.processStartedAt = nil }
            if next.runtime.processStartedAt == nil {
                next.runtime.processStartedAt = dependencies.processStartTime(processId)
            }
        }
        session.apply(next)
        noteT3Delegation(from: observation, parent: session)
        // A session already running at launch reports its process id only on its next prompt, so find its name by id.
        if session.capabilities.namesSessionsByProcess,
           next.runtime.processId == nil,
           session.claudeSessionName == nil,
           claudeSessionNamesLookedUpBySessionId.insert(sessionKey).inserted {
            refreshClaudeSessionNameBySessionId(for: session, sessionKey: sessionKey)
        }

        var effects = reduced.filter { !perform($0, for: session, observation: observation) }
        switch observation.kind {
        case .ended, .dismissed:
            removeSession(sessionKey)
        default:
            break
        }
        // A session that first appears mid-turn (revived after a dismissal, or seen after launch)
        // has no prompt event to start its transcript watcher.
        if isNewSession, next.isInteractive, let transcriptPath = observation.context?.transcriptPath {
            switch observation.kind {
            case .promptSubmitted, .turnEnded, .ended: break
            default: effects.insert(.watchTranscript(path: transcriptPath), at: 0)
            }
        }
        return deliver(SessionApplyResult(session: session, effects: effects), runEffects: runEffects)
    }

    private func deliver(_ result: SessionApplyResult, runEffects: Bool) -> SessionApplyResult {
        scheduleSaveIfChanged()
        if runEffects { runnerSink?(result) }
        onApplied?()
        return result
    }

    /// Records a start time that was unreadable when the pid first arrived.
    func recordProcessStart(_ startedAt: TimeInterval, for session: SessionData) {
        updateLifecycle(of: session) { $0.runtime.processStartedAt = startedAt }
    }

    /// The entry the store tests use: no runner, and a first SessionStart creates the session.
    @discardableResult
    func process(_ observation: AgentObservation) -> SessionData {
        let result = apply(observation, startsPending: false, runEffects: false)
        guard let session = result.session else { preconditionFailure("process always creates the session") }
        return session
    }

    private func trimPendingSessionStartTimes(now: Date) {
        let cutoff = now.addingTimeInterval(-Self.pendingSessionStartMaxAge)
        pendingSessionStartTimes = pendingSessionStartTimes.filter { _, startTime in startTime >= cutoff }
    }

    /// Runs the effects that are lookups on the store's own sessions. Returns false for the ones a runner owns.
    private func perform(_ effect: SessionEffect, for session: SessionData, observation: AgentObservation) -> Bool {
        let sessionKey = session.sessionKey
        switch effect {
        case .refreshGitBranch(let cwd):
            refreshGitBranch(for: session, sessionKey: sessionKey, cwd: cwd)
            ensureGitRefreshLoop()
        case .invalidatePullRequests(let cwd):
            dependencies.invalidateGitPullRequestCache(cwd)
        case .refreshDiff:
            MergeGuard.refreshDiffIfNeeded(for: session)
        case .advanceSpinnerVerb:
            session.advanceSpinnerVerbForReply()
        case .resolveHostBundle(let processId):
            if let processId = pid_t(exactly: processId) {
                session.updateHostBundleIdentifier(dependencies.resolveHostBundleIdentifier(processId))
            }
        case .backfillPrompt(let transcriptPath):
            backfillPrompt(for: session, transcriptPath: transcriptPath)
        case .restoreQuestion(let transcriptPath):
            restoreQuestion(for: session, transcriptPath: transcriptPath)
        case .refreshSessionName(let processId, let recheck):
            refreshClaudeSessionName(
                for: session,
                sessionKey: sessionKey,
                processId: processId,
                after: recheck ? dependencies.claudeSessionNameRecheckDelay : .zero
            )
        case .refreshPermissionMode(let transcriptPath):
            refreshCodexPermissionMode(for: session, sessionKey: sessionKey, transcriptPath: transcriptPath)
        case .noteClaudeAccount:
            dependencies.noteClaudeAccountSession(session.claudeConfigDirectory, session.claudeConfigDir)
        case .abandonInteraction(let requestId):
            // Once its card is cleared or replaced, nothing can answer that request, so free its waiting hook.
            HookInteractionResponseBroker.shared.abandonWait(requestId: requestId)
        default:
            return false
        }
        return true
    }

    /// Lookups land back on the lifecycle through the store, which is the only writer.
    private func updateLifecycle(of session: SessionData, _ body: (inout SessionLifecycle) -> Void) {
        var next = session.lifecycle
        body(&next)
        session.apply(next)
    }

    func displaySessionNumber(for session: SessionData) -> Int {
        displaySessionNumbersById[session.id] ?? 1
    }

    func displaySessionLabel(for session: SessionData) -> String {
        shortLabel(for: session)
    }

    /// The name, numbered only when another session shares it, so the list, headline and flock strip agree.
    func shortLabel(for session: SessionData) -> String {
        // A T3 Code delegate goes by the title its chat gave it.
        if let title = t3DelegateTitle(of: session) { return title }
        let name = Self.baseName(of: session)
        let isShared = sessions.values.contains { other in
            other !== session && Self.baseName(of: other) == name
        }
        return isShared ? "\(name) #\(displaySessionNumber(for: session))" : name
    }

    /// A Devin cloud session goes by its Devin title; others by their session name, else their folder.
    private static func baseName(of session: SessionData) -> String {
        if let cloud = session.devinCloudSession { return cloud.title ?? DevinCloudSessionInfo.providerName }
        return session.claudeSessionName ?? session.projectName
    }

    /// Devin renames a cloud session and opens pull requests without its activity changing.
    func updateDevinCloudSession(_ info: DevinCloudSessionInfo, for sessionKey: ProviderSessionKey) {
        guard let session = sessions[sessionKey], session.devinCloudSession != nil, session.devinCloudSession != info else { return }
        updateLifecycle(of: session) { $0.runtime.devinCloud = info }
        recomputeDisplaySessionNumbers()
    }

    func displayTitle(for session: SessionData) -> String {
        let label = displaySessionLabel(for: session)
        // A delegate's prompt is its whole brief; the title its chat gave it already says what it is.
        if t3DelegateTitle(of: session) != nil { return label }
        if let detail = session.codexTitle ?? session.lastUserPrompt {
            return "\(label) · \(detail.truncatedForPrompt())"
        }
        return label
    }

    private func createSession(
        sessionKey: ProviderSessionKey,
        cwd: String,
        isInteractive: Bool,
        sessionStartTime: Date?
    ) -> SessionData {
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
            selectedSessionKey = fleetSessions.first?.sessionKey ?? session.sessionKey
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
                try? await Task.sleep(for: dependencies.gitRefreshInterval)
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
        // A Devin cloud session has no folder on this Mac; Devin reports its pull request.
        guard !cwd.isEmpty else { return }
        let resolvePullRequest = dependencies.resolveGitPullRequest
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

    private func backfillPrompt(for session: SessionData, transcriptPath: String) {
        let sessionKey = session.sessionKey
        Task.detached(priority: .utility) {
            guard let prompt = ClaudeLastPromptReader.lastPrompt(transcriptPath: transcriptPath) else { return }
            await MainActor.run {
                guard self.sessions[sessionKey] === session else { return }
                self.updateLifecycle(of: session) { $0.backfillUserPrompt(prompt) }
            }
        }
    }

    /// Puts back the card that was open when lazyNotch quit, if nobody has answered it since.
    private func restoreQuestion(for session: SessionData, transcriptPath: String) {
        let sessionKey = session.sessionKey
        let size = { try? FileManager.default.attributesOfItem(atPath: transcriptPath)[.size] as? Int }
        Task.detached(priority: .utility) {
            let sizeRead = size()
            guard let call = ClaudeOpenCallReader.openCall(transcriptPath: transcriptPath) else { return }
            await MainActor.run {
                // Any event since the relaunch knows better.
                guard self.sessions[sessionKey] === session, session.lifecycle.isUnconfirmed else { return }
                // Written to since it was read: the call may be over, and the sync that said so found no card to drop.
                guard size() == sizeRead else { return self.restoreQuestion(for: session, transcriptPath: transcriptPath) }
                let input = call.input.mapValues { AnyCodable($0) }
                let questions = call.name == "AskUserQuestion" ? Self.parseQuestions(from: input) : [
                    Self.buildPermissionQuestion(provider: .claude, tool: call.name, toolInput: input, permissionSuggestions: nil),
                ]
                guard !questions.isEmpty else { return }
                self.updateLifecycle(of: session) { $0.restoreQuestions(questions, callId: call.id, now: Date()) }
            }
        }
    }

    private func refreshClaudeSessionName(
        for session: SessionData,
        sessionKey: ProviderSessionKey,
        processId: Int,
        after delay: Duration = .zero
    ) {
        let resolve = dependencies.resolveClaudeSessionName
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

    private func refreshClaudeSessionNameBySessionId(for session: SessionData, sessionKey: ProviderSessionKey) {
        let resolve = dependencies.resolveClaudeSessionNameBySessionId
        let sessionId = session.rawSessionId
        let configDirectory = session.claudeConfigDirectory
        refreshLatest(.sessionName, session: session, sessionKey: sessionKey) {
            resolve(sessionId, configDirectory)
        } apply: { name in
            guard session.claudeSessionName == nil else { return }
            session.updateClaudeSessionName(name)
            if session.claudeSessionName != nil {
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
        let resolve = dependencies.resolveCodexPermissionMode
        refreshLatest(.permissionMode, session: session, sessionKey: sessionKey) {
            resolve(transcriptPath)
        } apply: { mode in
            if let mode { self.updateLifecycle(of: session) { $0.permissionMode = mode } }
        }
    }

    private func removeSession(_ sessionKey: ProviderSessionKey) {
        if let threadId = sessions[sessionKey]?.t3ThreadId { t3ThreadsLookedUp.remove(threadId) }
        sessions.removeValue(forKey: sessionKey)
        claudeSessionNamesLookedUpBySessionId.remove(sessionKey)
        for kind in [RefreshKind.gitBranch, .sessionName, .permissionMode] {
            refreshGenerations.removeValue(forKey: RefreshKey(session: sessionKey, kind: kind))
        }
        pendingSessionStartTimes.removeValue(forKey: sessionKey)
        recomputeDisplaySessionNumbers()
        postActiveSessionCountChange()

        if selectedSessionKey == sessionKey {
            selectedSessionKey = nil
            selectedAt = nil
        }

        if selectedSessionKey == nil, activeSessionCount == 1 {
            selectedSessionKey = fleetSessions.first?.sessionKey
            selectedAt = Date()
        }
    }

    func dismissSession(_ sessionKey: ProviderSessionKey) {
        apply(AgentObservation(sessionKey: sessionKey, context: nil, kind: .dismissed))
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
        let resolver = dependencies.resolveCodexMetadata
        let transcriptExists = dependencies.codexTranscriptExists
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
        let resolver = dependencies.resolveCodexCompactionSignals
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

            session.updateCodexThreadMetadata(update.metadata)

            if session.codexArchived || isDeleted {
                closedSessions.append(session)
            }
        }

        return closedSessions
    }

    func applyCodexCompactionSignals(_ updates: [CodexCompactionSignalUpdate]) {
        for update in updates {
            apply(AgentObservation(sessionKey: update.sessionKey, context: nil, kind: .compactionSignal(update.signal)))
        }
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

#if DEBUG
    func setTerminalFocusForTesting(_ isFocused: @escaping @MainActor () -> Bool) {
        dependencies.isTerminalFocused = isFocused
    }

    func setApprovalLogForTesting(_ log: ApprovalLog) {
        dependencies.approvalLog = log
    }

    func refreshCodexThreadMetadataForTesting() -> [SessionData] {
        let updates = Self.makeCodexThreadMetadataUpdates(
            requests: codexThreadMetadataRequests(),
            resolver: dependencies.resolveCodexMetadata,
            transcriptExists: dependencies.codexTranscriptExists
        )
        return applyCodexThreadMetadata(updates)
    }

    func refreshCodexCompactionSignalsForTesting() {
        let requests = codexCompactionSignalRequests()
        let signalsByThreadId = dependencies.resolveCodexCompactionSignals(Array(Set(requests.map(\.threadId))))
        let updates = requests.map { request in
            CodexCompactionSignalUpdate(
                sessionKey: request.sessionKey,
                signal: signalsByThreadId[request.threadId]
            )
        }
        applyCodexCompactionSignals(updates)
    }

    func setCodexMetadataResolverForTesting(_ resolver: @escaping @Sendable (String) -> CodexThreadMetadata?) {
        dependencies.resolveCodexMetadata = { transcriptPaths in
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
        dependencies.resolveCodexMetadata = resolver
    }

    func setCodexTranscriptExistsForTesting(_ transcriptExists: @escaping @Sendable (String) -> Bool) {
        dependencies.codexTranscriptExists = transcriptExists
    }

    func setCodexCompactionSignalResolverForTesting(_ resolver: @escaping @Sendable ([String]) -> [String: CodexCompactionSignal]) {
        dependencies.resolveCodexCompactionSignals = resolver
    }

    func setCodexPermissionModeResolverForTesting(_ resolver: @escaping @Sendable (String) -> String?) {
        dependencies.resolveCodexPermissionMode = resolver
    }

    func setGitPullRequestResolverForTesting(_ resolver: @escaping @Sendable (String, String) -> GitPullRequestLookup) {
        dependencies.resolveGitPullRequest = resolver
    }

    func setGitPullRequestCacheInvalidatorForTesting(_ invalidator: @escaping @Sendable (String) -> Void) {
        dependencies.invalidateGitPullRequestCache = invalidator
    }

    func setClaudeAccountObserverForTesting(_ observer: @escaping @MainActor (URL?, String?) -> Void) {
        dependencies.noteClaudeAccountSession = observer
    }

    func setLastUsedProviderRecorderForTesting(_ recorder: @escaping @MainActor (AgentProvider) -> Void) {
        dependencies.recordLastUsedProvider = recorder
    }

    func setProcessStartTimeForTesting(_ reader: @escaping (Int) -> TimeInterval?) {
        dependencies.processStartTime = reader
    }

    func setClaudeSessionNameRecheckDelayForTesting(_ delay: Duration) {
        dependencies.claudeSessionNameRecheckDelay = delay
    }

    func setClaudeSessionNameResolverForTesting(_ resolver: @escaping @Sendable (Int, String, URL?) -> String?) {
        dependencies.resolveClaudeSessionName = resolver
    }

    func setClaudeSessionNameBySessionIdResolverForTesting(_ resolver: @escaping @Sendable (String, URL?) -> String?) {
        dependencies.resolveClaudeSessionNameBySessionId = resolver
    }

    func setHostBundleIdentifierResolverForTesting(_ resolver: @escaping @MainActor (pid_t) -> String?) {
        dependencies.resolveHostBundleIdentifier = resolver
    }

    func resetHostBundleIdentifierResolverForTesting() {
        dependencies.resolveHostBundleIdentifier = SessionStoreDependencies.live.resolveHostBundleIdentifier
    }

    func setGitRefreshIntervalForTesting(_ interval: Duration) {
        dependencies.gitRefreshInterval = interval
        gitRefreshTask?.cancel()
        gitRefreshTask = nil
    }

    func setPendingSessionStartTimeForTesting(_ startTime: Date, sessionKey: ProviderSessionKey) {
        pendingSessionStartTimes[sessionKey] = startTime
    }

    func resetTestingHooks() {
        dependencies = .live
        claudeSessionNamesLookedUpBySessionId = []
        hooklessInputs = { .live }
        rosterCache = nil
        gitRefreshTask?.cancel()
        gitRefreshTask = nil
        pendingSessionStartTimes.removeAll()
        t3Delegations = [:]
        t3ThreadsLookedUp = []
    }

    func setT3DelegationResolverForTesting(_ resolver: @escaping @Sendable (String) -> T3Delegation?) {
        dependencies.resolveT3Delegation = resolver
    }
#endif

    fileprivate static func persistLastUsedProvider(_ provider: AgentProvider) {
        // The usage ring follows this, so a provider with no usage to show never takes it.
        if provider.integration.usage != nil, AppSettings.lastUsedAgentProvider != provider {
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
            "name:" + Self.baseName(of: session)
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
}

struct SessionApplyResult {
    /// The session the observation landed on; nil when it had none (a pending SessionStart, or a stray timer).
    /// An ended or dismissed session is returned after it has left the store.
    let session: SessionData?
    /// What a runner still has to do. The store has already run its own lookups.
    let effects: [SessionEffect]
}

extension SessionEffect {
    /// A pending SessionStart only tracks the transcript and counts the start; everything else waits for real content.
    fileprivate var isPendingStartEffect: Bool {
        switch self {
        case .markTranscriptPosition, .watchTranscript, .usage: true
        default: false
        }
    }
}

struct SessionStoreDependencies {
    var resolveCodexMetadata: @Sendable ([String]) -> [String: CodexThreadMetadata] = { transcriptPaths in
        CodexThreadMetadataResolver.metadata(forTranscriptPaths: transcriptPaths)
    }
    var resolveCodexCompactionSignals: @Sendable ([String]) -> [String: CodexCompactionSignal] = { threadIds in
        CodexCompactionSignalResolver.latestSignals(threadIds: threadIds)
    }
    var codexTranscriptExists: @Sendable (String) -> Bool = { transcriptPath in
        FileManager.default.fileExists(atPath: transcriptPath)
    }
    var resolveCodexPermissionMode: @Sendable (String) -> String? = { transcriptPath in
        CodexPermissionModeReader.shared.mode(forTranscriptAt: transcriptPath)
    }
    var resolveGitPullRequest: @Sendable (String, String) -> GitPullRequestLookup = { branch, cwd in
        GitPullRequestResolver.shared.lookup(forBranch: branch, repositoryAt: cwd)
    }
    var resolveHostBundleIdentifier: @MainActor (pid_t) -> String? = { processId in
        TerminalJumpService.shared.hostBundleIdentifier(hosting: processId)
    }
    var resolveClaudeSessionName: @Sendable (Int, String, URL?) -> String? = { processId, sessionId, directory in
        ClaudeSessionNameReader.name(forProcessId: processId, sessionId: sessionId, in: directory)
    }
    var resolveClaudeSessionNameBySessionId: @Sendable (String, URL?) -> String? = { sessionId, directory in
        ClaudeSessionNameReader.name(forSessionId: sessionId, in: directory)
    }
    var invalidateGitPullRequestCache: @Sendable (String) -> Void = { cwd in
        GitPullRequestResolver.shared.invalidate(repositoryAt: cwd)
    }
    var noteClaudeAccountSession: @MainActor (URL?, String?) -> Void = { directory, configDir in
        ClaudeAccountStore.shared.noteSession(directory: directory, rawConfigDir: configDir)
    }
    /// Process start time (seconds since epoch), or nil when it can't be read.
    /// The same synchronous check AttentionPolicy uses: is a terminal in front right now?
    var isTerminalFocused: @MainActor () -> Bool = { TerminalFocusDetector.isTerminalFocused() }
    var processStartTime: (Int) -> TimeInterval? = SessionStoreDependencies.defaultProcessStartTime
    var resolveT3Delegation: @Sendable (String) -> T3Delegation? = { threadId in
        T3ThreadLineageReader.delegation(ofThread: threadId)
    }
    var recordLastUsedProvider: @MainActor (AgentProvider) -> Void = SessionStore.persistLastUsedProvider
    var approvalLog: ApprovalLog = .shared
    // T3 Code names a thread about a second after its first reply; reading again after a reply catches that.
    var claudeSessionNameRecheckDelay: Duration = .seconds(3)
    var gitRefreshInterval: Duration = .seconds(30)

    static var live: SessionStoreDependencies { SessionStoreDependencies() }

    nonisolated static func defaultProcessStartTime(_ processId: Int) -> TimeInterval? {
        guard processId > 0, processId <= Int(Int32.max) else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid_t(processId), PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / 1_000_000
    }
}

#if DEBUG
extension SessionStore {
    /// DEBUG-ONLY, for screenshots (`NOTCHDECK_DEMO=permissions`): four fake sessions, each holding one pending permission
    /// request. They have no hook behind them, so answering one just clears it (the broker has no such request id).
    func seedDemoPermissionRequests() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let demos: [(name: String, tool: String, input: [String: AnyCodable])] = [
            ("web-app", "Read", ["file_path": AnyCodable("\(home)/demo/web-app/src/app.ts")]),
            ("api-server", "Grep", ["pattern": AnyCodable("TODO"), "path": AnyCodable("\(home)/demo/api-server")]),
            ("billing", "Bash", ["command": AnyCodable("npm test")]),
            ("db-tools", "Bash", ["command": AnyCodable("psql -c \"DROP TABLE x\"")]),
        ]
        for demo in demos {
            let cwd = "\(home)/demo/\(demo.name)"
            let key = ProviderSessionKey(provider: .claude, rawSessionId: "demo-\(demo.name)")
            // No hook is behind these, so the demo context is built here instead of arriving from an event.
            apply(
                AgentObservation(
                    sessionKey: key,
                    context: ObservedContext(cwd: cwd, isInteractive: true, claudeConfigDir: "\(home)/.claude-demo"),
                    kind: .permissionRequested(
                        ToolCall(id: nil, name: demo.tool, input: demo.input),
                        suggestions: nil,
                        requestId: "demo-req-\(demo.name)"
                    )
                ),
                runEffects: false
            )
        }
    }

    /// Opens a demo session's feed; call after the panel has opened, which resets the selection.
    func selectDemoSession(_ name: String) {
        selectSession(ProviderSessionKey(provider: .claude, rawSessionId: "demo-\(name)"))
    }
}
#endif
