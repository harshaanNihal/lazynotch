import Foundation
import Darwin
import os.log

private let logger = Logger(subsystem: "com.ruban.notchi", category: "StateMachine")

@MainActor
@Observable
final class NotchiStateMachine {
    static let shared = NotchiStateMachine()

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
    private var processStartTimes: [ProviderSessionKey: (pid: Int, start: TimeInterval)] = [:]
    private var fileWatchers: [ProviderSessionKey: (source: DispatchSourceFileSystemObject, fd: Int32)] = [:]
    struct Dependencies {
        var handleClaudeUsageResumeTrigger: (ClaudeUsageResumeTrigger) -> Void = { trigger in
            ClaudeUsageServices.shared.handleClaudeResumeTrigger(trigger)
        }
        /// How long a session sits quiet before it falls asleep.
        var sleepDelay: Duration = .seconds(300)
        var isProcessAlive: (Int) -> Bool = NotchiStateMachine.defaultProcessAlive
        /// Process start time (seconds since epoch), or nil when it can't be read.
        var processStartTime: (Int) -> TimeInterval? = NotchiStateMachine.defaultProcessStartTime
        var sleepRetirementAge: () -> TimeInterval? = { AppSettings.sleepRetirement.duration }
        var onCodexSessionsEnded: () -> Void = {
            Task { await CodexUsageService.shared.refreshFromAPI() }
        }

        static let live = Dependencies()
    }

    var dependencies = Dependencies.live
    /// Read-only: Setup's "Send a test" watches for its own event here. It never alters the event.
    @ObservationIgnored var onEventArrived: ((HookEvent) -> Void)?

    private static let syncDebounce: Duration = .milliseconds(100)
    private static let processMonitorInterval: Duration = .seconds(2)
    private static let codexThreadMetadataActiveMonitorInterval: Duration = .seconds(5)
    // Each poll spawns sqlite3; archive, delete and title changes on idle threads can wait longer.
    private static let codexThreadMetadataIdleMonitorInterval: Duration = .seconds(45)
    private nonisolated static let codexCompactionSignalRefreshDebounce: Duration = .milliseconds(150)
    private nonisolated static let codexCompactionSignalMinRefreshInterval: Duration = .seconds(2)
    private static let processMissLimit = 2
    private static let processStartTolerance: TimeInterval = 1
    private static let sleepRetirementCheckInterval: Duration = .seconds(60)

    private init() {
        sessionStore.runnerSink = { [weak self] result in
            self?.run(result.effects, session: result.session)
        }
    }

    func handleEvent(_ event: HookEvent) {
        onEventArrived?(event)
        startSleepRetirementTimerIfNeeded()

        let observation = event.observation()
        let sessionKey = observation.sessionKey
        let result = sessionStore.apply(observation, runEffects: false)
        guard let session = result.session else {
            // A SessionStart for a session with nothing to show yet: its transcript and usage effects still run.
            run(result.effects, session: nil, observation: observation)
            return
        }
        let ended = observation.kind.isEnded

        // Record the start time now, while the pid is surely the agent's, so later reuse is detectable.
        if !ended, let processId = session.monitoredProcessId {
            _ = isProcessReused(for: session, processId: processId)
        }
        refreshProcessMonitoring()
        refreshCodexThreadMetadataMonitoring()

        if !ended, session.codexArchived {
            endClosedCodexSessions([session])
            return
        }

        run(result.effects, session: session, observation: observation)

        // Quirk kept until A3: helper events only prove the helper is alive, but the runner has always still synced
        // the transcript after a helper's tool call.
        if case .helperActive = observation.kind, event.event == .postToolUse,
           let transcriptPath = observation.context?.transcriptPath {
            scheduleFileSync(sessionKey: sessionKey, transcriptPath: transcriptPath)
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
                if let session { handleAttention(moment, session: session) }
            case .needsYouResolved:
                break  // A4: the ears drop the readout
            default:
                break  // lookups on the store's own sessions never reach the runner
            }
        }
        // A permission prompt plays its sound whatever else it does; A4 folds this into the policy.
        if case .permissionRequested = observation?.kind, let session, observation?.context != nil,
           sessionKey.provider.capabilities.supportsPermissionPrompts {
            SoundService.shared.playNotificationSound(sessionKey: sessionKey, isInteractive: session.isInteractive)
        }
    }

    private func handleUsage(_ trigger: UsageTrigger, provider: AgentProvider) {
        switch trigger {
        case .sessionStarted:
            dependencies.handleClaudeUsageResumeTrigger(.sessionStart)
        case .promptSubmitted:
            dependencies.handleClaudeUsageResumeTrigger(.userPromptSubmit)
        case .turnEnded:
            if provider == .devin {
                Task { await DevinUsageService.shared.refresh() }
            }
        case .lastSessionEnded:
            break
        }
    }

    private func handleAttention(_ moment: AttentionMoment, session: SessionData) {
        switch moment {
        case .needsYou:
            AttentionAnnouncer.shared.recordWaiting(session: session)
            EdgeGlowController.shared.trigger(.needsYou, session: session)
        case .finished(let failed, let wasBusy):
            if wasBusy {
                EdgeGlowController.shared.trigger(failed ? .failed : .done, session: session)
            }
            if !(session.isInteractive && QuietFocus.shared.holdIfFocusing(
                sessionKey: session.sessionKey,
                name: sessionStore.shortLabel(for: session)
            )) {
                SoundService.shared.playNotificationSound(sessionKey: session.sessionKey, isInteractive: session.isInteractive)
            }
        case .reminder, .focusReleased:
            break  // A4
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

            applyParsedSessionEvents(result.events, for: sessionKey)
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

    func applyParsedSessionEvents(_ events: [ParsedSessionEvent], for sessionKey: ProviderSessionKey) {
        for event in events {
            if let observation = event.observation(for: sessionKey) {
                sessionStore.apply(observation)
            }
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
        processStartTimes = processStartTimes.filter { trackedKeys.contains($0.key) }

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
        guard let current = dependencies.processStartTime(processId) else { return false }
        if let recorded = processStartTimes[session.sessionKey], recorded.pid == processId {
            return abs(recorded.start - current) > Self.processStartTolerance
        }
        processStartTimes[session.sessionKey] = (processId, current)
        return false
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
            if sessionKey.provider == .codex {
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
            processStartTimes.removeAll()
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

    private nonisolated static func defaultProcessStartTime(_ processId: Int) -> TimeInterval? {
        guard processId > 0, processId <= Int(Int32.max) else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid_t(processId), PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / 1_000_000
    }

    private nonisolated static func defaultProcessAlive(_ processId: Int) -> Bool {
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
        processStartTimes.removeAll()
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
