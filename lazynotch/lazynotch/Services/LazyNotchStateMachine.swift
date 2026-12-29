import Foundation
import Darwin
import os.log

private let logger = Logger(subsystem: "com.lazynotch.app", category: "StateMachine")

@MainActor
@Observable
final class LazyNotchStateMachine {
    static let shared = LazyNotchStateMachine()

    let sessionStore = SessionStore.shared

    private var sleepRetirementTimer: Task<Void, Never>?
    private var pendingSyncTasks: [ProviderSessionKey: Task<Void, Never>] = [:]
    private var pendingSyncTokens: [ProviderSessionKey: UUID] = [:]
    private var pendingPositionMarks: [ProviderSessionKey: Task<Void, Never>] = [:]
    private var sleepTimers: [ProviderSessionKey: Task<Void, Never>] = [:]
    private var processMonitorTask: Task<Void, Never>?
    private var codexThreadMetadataMonitorTask: Task<Void, Never>?
    private var codexThreadMetadataMonitorInterval: Duration?
    private var codexThreadMetadataRefreshTask: Task<Void, Never>?
    private var codexThreadMetadataRefreshGeneration = 0
    private var codexCompactionSignalRefreshTask: Task<Void, Never>?
    private var codexCompactionSignalRefreshGeneration = 0
    private var lastCodexCompactionSignalRefreshAt: ContinuousClock.Instant?
    private var codexThreadMetadataImmediateRefreshKeys: Set<ProviderSessionKey> = []
    private var codexThreadMetadataAutoRefreshEnabled = true
    private var processMissCounts: [ProviderSessionKey: Int] = [:]
    private var fileWatchers: [ProviderSessionKey: (source: DispatchSourceFileSystemObject, fd: Int32)] = [:]
    private struct FollowedCodexHelper {
        let parentKey: ProviderSessionKey
        let name: String?
        let transcriptPath: String
        var isRunning = true
    }
    /// Codex helpers whose transcripts are followed, by the helper's own thread.
    private var followedCodexHelpers: [ProviderSessionKey: FollowedCodexHelper] = [:]
    private struct FollowedDevinSession {
        let startedAt = Date()
        /// Checks in a row that found nothing new.
        var quietChecks = 0
        var finishedIds: Set<String> = []
        /// Names the session itself can lose: on Stop, or by being dismissed.
        var spawnsById: [String: SubagentSpawn] = [:]
        var task: Task<Void, Never>?
    }
    /// Devin sessions whose database rows are read while a helper call is in flight.
    private var followedDevinSessions: [ProviderSessionKey: FollowedDevinSession] = [:]
    /// A helper takes a moment to reach Devin's database after it's asked for.
    private static let maxQuietDevinChecksWithNoneRunning = 5
    /// A helper's next tool call or its end comes with a hook event, which starts the checks again.
    private static let maxQuietDevinChecksWhileRunning = 60
    struct Dependencies {
        var handleClaudeUsageResumeTrigger: (ClaudeUsageResumeTrigger) -> Void = { trigger in
            ClaudeUsageServices.shared.handleClaudeResumeTrigger(trigger)
        }
        /// How long a session sits quiet before it falls asleep.
        var sleepDelay: Duration = .seconds(300)
        var isProcessAlive: (Int) -> Bool = LazyNotchStateMachine.defaultProcessAlive
        var sleepRetirementAge: () -> TimeInterval? = { AppSettings.sleepRetirement.duration }
        var readDevinHelpers: @Sendable (String, Date) -> [DevinHelper] = {
            DevinHelperReader.helpers(ofSession: $0, activeSince: $1)
        }
        var devinHelperCheckInterval: Duration = .seconds(1)
        var onCodexSessionsEnded: () -> Void = {
            Task { await CodexUsageService.shared.refreshFromAPI() }
        }

        static let live = Dependencies()
    }

    var dependencies = Dependencies.live
    /// Read-only: Setup's connection test watches for its own event here. It never alters the event.
    @ObservationIgnored var onObservation: ((AgentObservation) -> Void)?

    private static let syncDebounce: Duration = .milliseconds(100)
    private static let codexHelperLookupAttempts = 10
    private static let codexHelperLookupInterval: Duration = .milliseconds(250)
    private static let processMonitorInterval: Duration = .seconds(2)
    private static let codexThreadMetadataActiveMonitorInterval: Duration = .seconds(5)
    // Each poll spawns sqlite3; archive, delete and title changes on idle threads can wait longer.
    private static let codexThreadMetadataIdleMonitorInterval: Duration = .seconds(45)
    private nonisolated static let codexCompactionSignalRefreshDebounce: Duration = .milliseconds(150)
    private nonisolated static let codexCompactionSignalMinRefreshInterval: Duration = .seconds(2)
    private static let processMissLimit = 2
    private static let sleepRetirementCheckInterval: Duration = .seconds(60)

    private init() {
        sessionStore.runnerSink = { [weak self] result in
            self?.run(result.effects, session: result.session)
        }
        sessionStore.onApplied = { [weak self] in
            guard let self else { return }
            WaitReminder.shared.sync(waiting: sessionStore.sortedSessions)
            QuietWatch.shared.sync(sessions: sessionStore.sortedSessions)
            Extensions.agentsChanged()
        }
    }

    /// Brings back the sessions saved by the last run, then starts the monitors that only `handleEvent` starts otherwise.
    func restoreSessions(
        from url: URL = SessionPersistence.defaultURL,
        now: Date = Date(),
        excludedAccountKeys: Set<String> = ClaudeAccountStore.excludedKeys()
    ) {
        let records = SessionPersistence.load(
            from: url,
            now: now,
            isAlive: { [self] processId, startedAt in
                guard dependencies.isProcessAlive(processId) else { return false }
                // Fails open: an alive pid whose start time can't be read is kept.
                return sessionStore.dependencies.processStartTime(processId)
                    .map { abs($0 - startedAt) <= SessionRuntime.processStartTolerance } ?? true
            },
            maxIdleAge: dependencies.sleepRetirementAge() ?? SessionPersistence.neverRetireAgeCap,
            excludedAccountKeys: excludedAccountKeys
        )
        for record in records {
            sessionStore.apply(AgentObservation(sessionKey: record.sessionKey, context: nil, kind: .restored(record)))
        }
        startSleepRetirementTimerIfNeeded()
        refreshProcessMonitoring()
        refreshCodexThreadMetadataMonitoring()
    }

    func handleEvent(_ observation: AgentObservation) {
        onObservation?(observation)
        PollBackoff.resetAll()
        QuietWatch.shared.stamp(observation.sessionKey.stableId)
        startSleepRetirementTimerIfNeeded()

        let sessionKey = observation.sessionKey
        let isNewSession = sessionStore.session(for: sessionKey) == nil
        let result = sessionStore.apply(observation, runEffects: false)
        guard let session = result.session else {
            // A SessionStart for a session with nothing to show yet: its transcript and usage effects still run.
            run(result.effects, session: nil, observation: observation)
            return
        }
        let ended = observation.kind.isEnded

        refreshProcessMonitoring()
        refreshCodexThreadMetadataMonitoring()

        if !ended, session.codexArchived {
            endClosedCodexSessions([session])
            return
        }

        run(result.effects, session: session, observation: observation)
        if isNewSession { resumeFollowingCodexHelpers(of: sessionKey) }
        // A cloud session's helpers come from Devin's API, not the local database.
        if sessionKey.provider == .devin, !ended, observation.context?.devinCloud == nil,
           sessionStore.sessions[sessionKey]?.devinCloudSession == nil {
            noteDevinHelpers(observation)
        }

        if !ended { armSleepTimer(sessionKey) }
    }

    /// Executes the effects the store left for the runner. `observation` is the hook's, when there is one.
    private func run(_ effects: [SessionEffect], session: SessionData?, observation: AgentObservation? = nil) {
        guard let sessionKey = session?.sessionKey ?? observation?.sessionKey else {
            // Effects with no session or observation to name them can only be a stray arm, which has nothing to arm.
            return
        }
        for effect in effects {
            switch effect {
            case .markTranscriptPosition(let path):
                markTranscriptPosition(sessionKey, path)
            case .cancelPositionMark:
                pendingPositionMarks.removeValue(forKey: sessionKey)?.cancel()
            case .watchTranscript(let path):
                startFileWatcher(sessionKey: sessionKey, transcriptPath: path)
            case .stopWatchingTranscript:
                stopFileWatcher(sessionKey: sessionKey)
            case .syncTranscript(let path):
                scheduleFileSync(sessionKey: sessionKey, transcriptPath: path)
            case .stopTracking(let keepTranscriptPosition):
                stopTrackingSession(sessionKey, keepingTranscriptPosition: keepTranscriptPosition)
            case .armSleepTimer:
                armSleepTimer(sessionKey)
            case .refreshThreadMetadata:
                scheduleInitialCodexThreadMetadataRefreshIfNeeded(for: sessionKey)
            case .usage(let trigger):
                handleUsage(trigger, provider: sessionKey.provider)
            case .attention(let moment):
                if let session { AttentionDelivery.deliver(moment, session: session, store: sessionStore) }
            case .needsYouResolved:
                if let session {
                    EarReadoutController.shared.resolveNeedsYou(sessionId: session.id)
                    AlertCardController.shared.resolveNeedsYou(sessionId: session.id)
                }
            default:
                break  // lookups on the store's own sessions never reach the runner
            }
        }
    }

    private func handleUsage(_ trigger: UsageTrigger, provider: AgentProvider) {
        switch trigger {
        case .sessionStarted:
            dependencies.handleClaudeUsageResumeTrigger(.sessionStart)
        case .promptSubmitted:
            dependencies.handleClaudeUsageResumeTrigger(.userPromptSubmit)
        case .turnEnded:
            if provider.capabilities.refreshesUsageOnTurnEnd {
                Task { await DevinUsageService.shared.refresh() }
            }
        case .lastSessionEnded:
            break
        }
    }

    /// The sleep timer's only job is to say "nothing happened for a while"; the reducer decides what that means.
    private func armSleepTimer(_ sessionKey: ProviderSessionKey) {
        sleepTimers[sessionKey]?.cancel()
        let delay = dependencies.sleepDelay
        sleepTimers[sessionKey] = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            sleepTimers.removeValue(forKey: sessionKey)
            sessionStore.apply(AgentObservation(sessionKey: sessionKey, context: nil, kind: .idleTimeout))
        }
    }

    private func scheduleFileSync(sessionKey: ProviderSessionKey, transcriptPath: String) {
        pendingSyncTasks[sessionKey]?.cancel()
        let token = UUID()
        pendingSyncTokens[sessionKey] = token
        pendingSyncTasks[sessionKey] = Task {
            await pendingPositionMarks[sessionKey]?.value

            try? await Task.sleep(for: Self.syncDebounce)
            guard !Task.isCancelled else { return }

            let result = await ConversationParser.shared.parseIncremental(
                sessionKey: sessionKey,
                transcriptPath: transcriptPath
            )

            let followed = followedCodexHelpers[sessionKey]
            for helper in result.helpers {
                followCodexHelper(helper, of: followed?.parentKey ?? sessionKey, transcriptPath: transcriptPath)
            }
            if let followed {
                // The parent is working while its helper is; stamp it before the helper's sync returns.
                QuietWatch.shared.stamp(followed.parentKey.stableId)
                applyCodexHelperSync(result, helperKey: sessionKey, followed: followed)
                finishFileSync(sessionKey: sessionKey, token: token)
                return
            }

            QuietWatch.shared.stamp(sessionKey.stableId)
            for kind in result.events {
                sessionStore.apply(AgentObservation(sessionKey: sessionKey, context: nil, kind: kind, isCatchUp: result.isCatchUp))
            }
            applyReplyUsage(result, for: sessionKey)

            reconcileFileSyncResult(
                result,
                for: sessionKey,
                hasActiveWatcher: fileWatchers[sessionKey] != nil
            )
            refreshCodexThreadMetadataMonitoring()

            finishFileSync(sessionKey: sessionKey, token: token)
        }
    }

    /// A helper's transcript speaks for its parent: its turns and tool calls land on the parent's session as the helper's.
    /// Named every time, because a dismissed session comes back without its helpers.
    private func applyCodexHelperSync(_ result: ParseResult, helperKey: ProviderSessionKey, followed: FollowedCodexHelper) {
        let helper = HelperRef(id: helperKey.rawSessionId, type: nil, description: followed.name)
        for kind in result.events {
            sessionStore.apply(AgentObservation(
                sessionKey: followed.parentKey, context: nil, kind: kind, isCatchUp: result.isCatchUp, helper: helper
            ))
        }
        let lastTurn = result.events.last { kind in
            switch kind { case .helperStarted, .helperStopped: true; default: false }
        }
        if case .helperStopped? = lastTurn {
            followedCodexHelpers[helperKey]?.isRunning = false
            stopFileWatcher(sessionKey: helperKey)
        }
    }

    /// Codex sends no helper hooks, but each helper writes its own transcript. A helper's helpers belong to the same session.
    private func followCodexHelper(
        _ helper: CodexSubagent,
        of parentKey: ProviderSessionKey,
        transcriptPath: String,
        attempts: Int = codexHelperLookupAttempts
    ) {
        guard sessionStore.session(for: parentKey) != nil else { return }
        guard let helperPath = ConversationParser.codexTranscriptPath(threadId: helper.threadId, inSessionsOf: transcriptPath) else {
            // The parent can name a helper just before its transcript exists.
            guard attempts > 1 else {
                logger.warning("No transcript found for a Codex helper")
                return
            }
            Task {
                try? await Task.sleep(for: Self.codexHelperLookupInterval)
                followCodexHelper(helper, of: parentKey, transcriptPath: transcriptPath, attempts: attempts - 1)
            }
            return
        }
        let helperKey = ProviderSessionKey(provider: .codex, rawSessionId: helper.threadId)
        followedCodexHelpers[helperKey] = FollowedCodexHelper(parentKey: parentKey, name: helper.name, transcriptPath: helperPath)
        startFileWatcher(sessionKey: helperKey, transcriptPath: helperPath)
        scheduleFileSync(sessionKey: helperKey, transcriptPath: helperPath)
    }

    private func resumeFollowingCodexHelpers(of parentKey: ProviderSessionKey) {
        for (helperKey, followed) in followedCodexHelpers where followed.parentKey == parentKey && followed.isRunning {
            startFileWatcher(sessionKey: helperKey, transcriptPath: followed.transcriptPath)
            scheduleFileSync(sessionKey: helperKey, transcriptPath: followed.transcriptPath)
        }
    }

    /// Devin's helper calls start database checks; a result that names its helper keeps that name for it.
    private func noteDevinHelpers(_ observation: AgentObservation) {
        let key = observation.sessionKey
        var follow = followedDevinSessions[key].map { $0.task == nil } ?? false
        switch observation.kind {
        case .toolStarted(let call, _):
            if let name = call.name, SessionEvent.subagentSpawnTools.contains(name) { follow = true }
        case .toolFinished(let call, _):
            if let id = call.spawnedAgentId {
                if followedDevinSessions[key] == nil { followedDevinSessions[key] = FollowedDevinSession() }
                followedDevinSessions[key]?.spawnsById[id] = SubagentSpawn(
                    toolUseId: call.id, type: nil, description: SessionEvent.spawnDescription(call.input?.mapValues(\.value))
                )
                follow = true
            }
        default:
            break
        }
        if follow { followDevinHelpers(of: key) }
    }

    private func followDevinHelpers(of key: ProviderSessionKey) {
        var followed = followedDevinSessions[key] ?? FollowedDevinSession()
        followed.quietChecks = 0
        if followed.task == nil {
            let startedAt = followed.startedAt
            followed.task = Task { await checkDevinHelpers(of: key, activeSince: startedAt) }
        }
        followedDevinSessions[key] = followed
    }

    private func checkDevinHelpers(of key: ProviderSessionKey, activeSince startedAt: Date) async {
        let read = dependencies.readDevinHelpers
        var previous: [DevinHelper] = []
        while true {
            let helpers = await Task.detached { read(key.rawSessionId, startedAt) }.value
            guard !Task.isCancelled else { return }
            guard let session = sessionStore.session(for: key) else {
                followedDevinSessions.removeValue(forKey: key)
                return
            }
            // An unchanged read has nothing to apply; re-applying it would only reassign and re-render.
            if helpers != previous {
                for helper in helpers { updateDevinHelper(helper, in: session) }
            }

            let quietChecks = helpers == previous ? (followedDevinSessions[key]?.quietChecks ?? 0) + 1 : 0
            followedDevinSessions[key]?.quietChecks = quietChecks
            previous = helpers
            if session.runningHelpers.isEmpty, quietChecks >= Self.maxQuietDevinChecksWithNoneRunning {
                followedDevinSessions.removeValue(forKey: key)
                return
            }
            if quietChecks >= Self.maxQuietDevinChecksWhileRunning {
                followedDevinSessions[key]?.task = nil
                return
            }
            try? await Task.sleep(for: dependencies.devinHelperCheckInterval)
            guard !Task.isCancelled else { return }
        }
    }

    private func updateDevinHelper(_ helper: DevinHelper, in session: SessionData) {
        let key = session.sessionKey
        guard var followed = followedDevinSessions[key] else { return }
        let spawn = followed.spawnsById[helper.id]
        let ref = HelperRef(id: helper.id, type: spawn?.type, description: spawn?.description)
        func apply(_ kind: AgentObservation.Kind) {
            sessionStore.apply(AgentObservation(sessionKey: key, context: nil, kind: kind, helper: ref))
        }

        let isNewlyFinished = helper.isFinished && !followed.finishedIds.contains(helper.id)
        if session.lifecycle.helpers[helper.id] == nil, !helper.isFinished || isNewlyFinished {
            apply(.helperStarted(id: helper.id))
        }
        if let running = session.lifecycle.helpers[helper.id] {
            followed.spawnsById[helper.id] = SubagentSpawn(toolUseId: running.spawnToolUseId, type: running.type, description: running.description)
        }
        if !helper.toolUseIds.isEmpty { apply(.helperClaimedTools(helper.toolUseIds)) }
        if isNewlyFinished {
            followed.finishedIds.insert(helper.id)
            apply(.helperStopped(id: helper.id))
        } else if !helper.isFinished {
            followed.finishedIds.remove(helper.id)
        }
        followedDevinSessions[key] = followed
    }

    /// A cancelled task that was mid-parse must not drop the newer task's handle.
    func finishFileSync(sessionKey: ProviderSessionKey, token: UUID) {
        guard pendingSyncTokens[sessionKey] == token else { return }
        pendingSyncTokens.removeValue(forKey: sessionKey)
        pendingSyncTasks.removeValue(forKey: sessionKey)
    }

    private func applyReplyUsage(_ result: ParseResult, for sessionKey: ProviderSessionKey) {
        if let isFastMode = result.isFastMode {
            sessionStore.updateFastMode(isFastMode, for: sessionKey)
        }
        if let contextTokens = result.contextTokens {
            sessionStore.updateContextTokens(contextTokens, peak: result.peakContextTokens, for: sessionKey)
        }
    }

    private func markTranscriptPosition(_ sessionKey: ProviderSessionKey, _ transcriptPath: String) {
        pendingPositionMarks[sessionKey] = Task {
            let marked = await ConversationParser.shared.markCurrentPosition(
                sessionKey: sessionKey,
                transcriptPath: transcriptPath
            )
            applyReplyUsage(marked, for: sessionKey)
        }
    }

    /// Folds one transcript sync into the session: new replies revive it, an interrupt idles it, a stale wait clears.
    func reconcileFileSyncResult(_ result: ParseResult, for sessionKey: ProviderSessionKey, hasActiveWatcher: Bool) {
        sessionStore.apply(AgentObservation(
            sessionKey: sessionKey,
            context: nil,
            kind: .transcriptSynced(TranscriptSync(
                messages: result.messages,
                interrupted: result.interrupted,
                watcherActive: hasActiveWatcher
            ))
        ))
    }

    private func reconcileProcessLiveness() {
        let trackedSessions = sessionStore.sessions.values.filter { $0.monitoredProcessId != nil }
        let trackedKeys = Set(trackedSessions.map(\.sessionKey))
        processMissCounts = processMissCounts.filter { trackedKeys.contains($0.key) }

        var endedSessions: [SessionData] = []

        for session in trackedSessions {
            guard let processId = session.monitoredProcessId else { continue }

            if dependencies.isProcessAlive(processId), !isProcessReused(for: session, processId: processId) {
                processMissCounts.removeValue(forKey: session.sessionKey)
                continue
            }

            let missCount = (processMissCounts[session.sessionKey] ?? 0) + 1
            processMissCounts[session.sessionKey] = missCount

            if missCount >= Self.processMissLimit {
                endedSessions.append(session)
            }
        }

        for session in endedSessions {
            processMissCounts.removeValue(forKey: session.sessionKey)
            endSession(session)
        }

        refreshProcessMonitoring()
    }

    /// True only when the pid's start time was recorded earlier and now differs (the pid was reused).
    /// Fails open: an unreadable start time never marks a process as reused.
    private func isProcessReused(for session: SessionData, processId: Int) -> Bool {
        guard let current = sessionStore.dependencies.processStartTime(processId) else { return false }
        guard let recorded = session.lifecycle.runtime.processStartedAt else {
            sessionStore.recordProcessStart(current, for: session)
            return false
        }
        return abs(recorded - current) > SessionRuntime.processStartTolerance
    }

    private func reconcileCodexThreadMetadata() {
        scheduleCodexThreadMetadataRefresh()
    }

    private func endClosedCodexSessions(_ sessions: [SessionData]) {
        for session in sessions {
            // WHY: Route archive/delete removal through the normal SessionEnd path so
            // watcher/parser/sound cleanup stays identical to a real end event.
            endSession(session)
        }
    }

    /// The process is gone, or the Codex thread was archived or deleted: the same as a SessionEnd hook.
    private func endSession(_ session: SessionData) {
        sessionStore.apply(AgentObservation(sessionKey: session.sessionKey, context: nil, kind: .ended))
    }

    func dismissSession(matchingStableId stableId: String) {
        guard let sessionKey = ProviderSessionKey(stableId: stableId) else { return }
        // A dismissed agent may still be working; its next event revives the card, which should
        // continue from here rather than replay the transcript. The store's sink runs the stop-tracking effect.
        sessionStore.dismissSession(sessionKey)
    }

    private func stopTrackingSession(_ sessionKey: ProviderSessionKey, keepingTranscriptPosition: Bool = false) {
        for (helperKey, followed) in followedCodexHelpers where followed.parentKey == sessionKey {
            stopTrackingSession(helperKey, keepingTranscriptPosition: keepingTranscriptPosition)
            // A dismissed session's helpers are followed again if it comes back.
            if !keepingTranscriptPosition { followedCodexHelpers.removeValue(forKey: helperKey) }
        }
        if !keepingTranscriptPosition { followedDevinSessions.removeValue(forKey: sessionKey)?.task?.cancel() }
        sleepTimers.removeValue(forKey: sessionKey)?.cancel()
        codexThreadMetadataImmediateRefreshKeys.remove(sessionKey)
        stopFileWatcher(sessionKey: sessionKey)
        pendingSyncTokens.removeValue(forKey: sessionKey)
        pendingSyncTasks.removeValue(forKey: sessionKey)?.cancel()
        pendingPositionMarks.removeValue(forKey: sessionKey)?.cancel()
        SoundService.shared.clearCooldown(for: sessionKey)
        if !keepingTranscriptPosition {
            Task { await ConversationParser.shared.resetState(for: sessionKey) }
        }
        refreshProcessMonitoring()
        refreshCodexThreadMetadataMonitoring()
    }

    private func startFileWatcher(sessionKey: ProviderSessionKey, transcriptPath: String) {
        stopFileWatcher(sessionKey: sessionKey)

        let fd = open(transcriptPath, O_EVTONLY)
        guard fd >= 0 else {
            logger.warning("Could not open file for watching: \(transcriptPath)")
            return
        }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend],
            queue: .main
        )

        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.scheduleFileSync(sessionKey: sessionKey, transcriptPath: transcriptPath)
            if sessionKey.provider.capabilities.threadMetadata {
                self.scheduleCodexCompactionSignalRefresh()
            }
        }

        source.setCancelHandler {
            close(fd)
        }

        source.resume()
        fileWatchers[sessionKey] = (source: source, fd: fd)
    }

    private func stopFileWatcher(sessionKey: ProviderSessionKey) {
        guard let watcher = fileWatchers.removeValue(forKey: sessionKey) else { return }
        watcher.source.cancel()
    }

    private func startSleepRetirementTimerIfNeeded() {
        guard sleepRetirementTimer == nil else { return }
        sleepRetirementTimer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.sleepRetirementCheckInterval)
                guard let self, !Task.isCancelled else { return }
                retireLongSleepingSessions()
                // Idle until the next event restarts the timer.
                guard !sessionStore.sessions.isEmpty else {
                    sleepRetirementTimer = nil
                    return
                }
            }
        }
    }

    /// Dismisses sessions that have slept too long; like any dismissed session, the next event brings one back.
    func retireLongSleepingSessions(now: Date = Date()) {
        guard let age = dependencies.sleepRetirementAge() else { return }
        let retired = sessionStore.sessions.values.filter { $0.hasSlept(for: age, now: now) }
        for session in retired {
            dismissSession(matchingStableId: session.id)
        }
    }

    private func refreshProcessMonitoring() {
        let shouldMonitor = sessionStore.sessions.values.contains { $0.monitoredProcessId != nil }

        if shouldMonitor {
            guard processMonitorTask == nil else { return }
            processMonitorTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: Self.processMonitorInterval)
                    guard !Task.isCancelled else { return }
                    self?.reconcileProcessLiveness()
                }
            }
        } else {
            processMonitorTask?.cancel()
            processMonitorTask = nil
            processMissCounts.removeAll()
        }
    }

    private func refreshCodexThreadMetadataMonitoring() {
        let codexSessions = sessionStore.sessions.values.filter(\.isCodexThreadBacked)

        if !codexSessions.isEmpty {
            let interval = codexSessions.contains(where: \.isProcessing)
                ? Self.codexThreadMetadataActiveMonitorInterval
                : Self.codexThreadMetadataIdleMonitorInterval
            guard interval != codexThreadMetadataMonitorInterval else { return }

            let finishedTurn = codexThreadMetadataMonitorInterval == Self.codexThreadMetadataActiveMonitorInterval
            codexThreadMetadataMonitorTask?.cancel()
            codexThreadMetadataMonitorInterval = interval
            codexThreadMetadataMonitorTask = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: interval)
                    guard !Task.isCancelled else { return }
                    self?.reconcileCodexThreadMetadata()
                }
            }
            // Codex often names a thread around the end of its first turn; don't make that wait for the idle poll.
            if finishedTurn, codexThreadMetadataAutoRefreshEnabled {
                scheduleCodexThreadMetadataRefresh()
            }
        } else {
            // Only the monitoring-to-idle transition means the last Codex session ended.
            let wasMonitoring = codexThreadMetadataMonitorTask != nil
            codexThreadMetadataMonitorTask?.cancel()
            codexThreadMetadataMonitorTask = nil
            codexThreadMetadataMonitorInterval = nil
            codexThreadMetadataRefreshTask?.cancel()
            codexThreadMetadataRefreshTask = nil
            cancelCodexCompactionSignalRefresh()
            codexThreadMetadataImmediateRefreshKeys.removeAll()
            if wasMonitoring {
                dependencies.onCodexSessionsEnded()
            }
        }
    }

    private func scheduleInitialCodexThreadMetadataRefreshIfNeeded(for sessionKey: ProviderSessionKey) {
        guard codexThreadMetadataAutoRefreshEnabled,
              !codexThreadMetadataImmediateRefreshKeys.contains(sessionKey) else {
            return
        }

        codexThreadMetadataImmediateRefreshKeys.insert(sessionKey)
        scheduleCodexThreadMetadataRefresh()
    }

    private func scheduleCodexThreadMetadataRefresh() {
        guard codexThreadMetadataRefreshTask == nil else { return }

        let requests = sessionStore.codexThreadMetadataRequests()
        guard !requests.isEmpty else {
            refreshCodexThreadMetadataMonitoring()
            return
        }

        codexThreadMetadataRefreshGeneration += 1
        let generation = codexThreadMetadataRefreshGeneration
        codexThreadMetadataRefreshTask = Task { [weak self] in
            guard let self else { return }
            // A cancelled older task finishing late must not clear a newer task's handle.
            defer {
                if self.codexThreadMetadataRefreshGeneration == generation {
                    self.codexThreadMetadataRefreshTask = nil
                }
            }

            let compactionRequests = self.sessionStore.codexCompactionSignalRequests()
            if !compactionRequests.isEmpty {
                self.lastCodexCompactionSignalRefreshAt = .now
            }
            async let metadataUpdates = self.sessionStore.resolveCodexThreadMetadata(requests)
            async let compactionUpdates = self.sessionStore.resolveCodexCompactionSignals(compactionRequests)
            // Usage hits the network and the keychain; never make thread titles wait on it.
            Task { await CodexUsageService.shared.refreshFromAPI() }
            let updates = await metadataUpdates
            let signals = await compactionUpdates
            guard !Task.isCancelled else { return }

            let closedSessions = self.sessionStore.applyCodexThreadMetadata(updates)
            self.sessionStore.applyCodexCompactionSignals(signals)
            self.endClosedCodexSessions(closedSessions)
            self.refreshCodexThreadMetadataMonitoring()
        }
    }

    private func scheduleCodexCompactionSignalRefresh() {
        guard codexThreadMetadataAutoRefreshEnabled else { return }
        requestCodexCompactionSignalRefresh()
    }

    private func requestCodexCompactionSignalRefresh() {
        guard codexCompactionSignalRefreshTask == nil else { return }
        let sinceLastRefresh = lastCodexCompactionSignalRefreshAt.map { ContinuousClock.now - $0 }
        scheduleCodexCompactionSignalRefresh(after: Self.codexCompactionRefreshDelay(sinceLastRefresh: sinceLastRefresh))
    }

    nonisolated static func codexCompactionRefreshDelay(sinceLastRefresh: Duration?) -> Duration {
        guard let sinceLastRefresh, sinceLastRefresh < codexCompactionSignalMinRefreshInterval else {
            return codexCompactionSignalRefreshDebounce
        }
        return max(codexCompactionSignalRefreshDebounce, codexCompactionSignalMinRefreshInterval - sinceLastRefresh)
    }

    private func scheduleCodexCompactionSignalRefresh(after delay: Duration) {
        codexCompactionSignalRefreshGeneration += 1
        let generation = codexCompactionSignalRefreshGeneration
        codexCompactionSignalRefreshTask?.cancel()
        codexCompactionSignalRefreshTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, !Task.isCancelled else { return }
            await self.refreshCodexCompactionSignals(generation: generation)
        }
    }

    private func refreshCodexCompactionSignals(generation: Int) async {
        let requests = sessionStore.codexCompactionSignalRequests()
        guard !requests.isEmpty else {
            clearCodexCompactionSignalRefreshTask(generation: generation)
            refreshCodexThreadMetadataMonitoring()
            return
        }

        lastCodexCompactionSignalRefreshAt = .now
        let signals = await sessionStore.resolveCodexCompactionSignals(requests)
        guard !Task.isCancelled else {
            clearCodexCompactionSignalRefreshTask(generation: generation)
            return
        }

        sessionStore.applyCodexCompactionSignals(signals)
        clearCodexCompactionSignalRefreshTask(generation: generation)
        refreshCodexThreadMetadataMonitoring()
    }

    private func clearCodexCompactionSignalRefreshTask(generation: Int) {
        guard generation == codexCompactionSignalRefreshGeneration else {
            return
        }

        codexCompactionSignalRefreshTask = nil
    }

    private func cancelCodexCompactionSignalRefresh() {
        codexCompactionSignalRefreshGeneration += 1
        codexCompactionSignalRefreshTask?.cancel()
        codexCompactionSignalRefreshTask = nil
    }

    nonisolated static func defaultProcessAlive(_ processId: Int) -> Bool {
        guard processId > 0, processId <= Int(Int32.max) else { return false }

        errno = 0
        let result = kill(pid_t(processId), 0)
        return result == 0 || errno == EPERM
    }

#if DEBUG
    func resetTestingHooks() {
        dependencies = .live
        sleepRetirementTimer?.cancel()
        sleepRetirementTimer = nil
        processMonitorTask?.cancel()
        processMonitorTask = nil
        codexThreadMetadataMonitorTask?.cancel()
        codexThreadMetadataMonitorTask = nil
        codexThreadMetadataMonitorInterval = nil
        codexThreadMetadataRefreshTask?.cancel()
        codexThreadMetadataRefreshTask = nil
        cancelCodexCompactionSignalRefresh()
        lastCodexCompactionSignalRefreshAt = nil
        codexThreadMetadataImmediateRefreshKeys.removeAll()
        codexThreadMetadataAutoRefreshEnabled = true
        processMissCounts.removeAll()
        followedCodexHelpers.removeAll()
        followedDevinSessions.values.forEach { $0.task?.cancel() }
        followedDevinSessions.removeAll()
        pendingSyncTasks.values.forEach { $0.cancel() }
        pendingSyncTasks.removeAll()
        pendingSyncTokens.removeAll()
        sleepTimers.values.forEach { $0.cancel() }
        sleepTimers.removeAll()
    }

    func scheduleFileSyncForTesting(sessionKey: ProviderSessionKey, transcriptPath: String) -> UUID? {
        scheduleFileSync(sessionKey: sessionKey, transcriptPath: transcriptPath)
        return pendingSyncTokens[sessionKey]
    }

    func hasPendingFileSyncForTesting(_ sessionKey: ProviderSessionKey) -> Bool {
        pendingSyncTasks[sessionKey] != nil
    }

    func reconcileProcessLivenessForTesting() {
        reconcileProcessLiveness()
    }

    func reconcileCodexThreadMetadataForTesting() {
        let closedSessions = sessionStore.refreshCodexThreadMetadataForTesting()
        sessionStore.refreshCodexCompactionSignalsForTesting()
        endClosedCodexSessions(closedSessions)
        refreshCodexThreadMetadataMonitoring()
    }

    var codexThreadMetadataMonitorIntervalForTesting: Duration? {
        codexThreadMetadataMonitorInterval
    }

    func setCodexThreadMetadataAutoRefreshEnabledForTesting(_ enabled: Bool) {
        codexThreadMetadataAutoRefreshEnabled = enabled
    }

    func requestCodexCompactionSignalRefreshForTesting() {
        requestCodexCompactionSignalRefresh()
    }

    func setPendingSessionStartTimeForTesting(_ startTime: Date, sessionKey: ProviderSessionKey) {
        sessionStore.setPendingSessionStartTimeForTesting(startTime, sessionKey: sessionKey)
    }

    func pendingSessionStartTimeForTesting(sessionKey: ProviderSessionKey) -> Date? {
        sessionStore.pendingSessionStartTimes[sessionKey]
    }

    func hasFileWatcherForTesting(sessionKey: ProviderSessionKey) -> Bool {
        fileWatchers[sessionKey] != nil
    }
#endif

}
