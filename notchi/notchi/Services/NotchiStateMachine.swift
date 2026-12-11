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
    private var pendingSessionStartTimes: [ProviderSessionKey: Date] = [:]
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
    private static let waitingClearGuard: TimeInterval = 2.0
    private static let processMonitorInterval: Duration = .seconds(2)
    private static let codexThreadMetadataActiveMonitorInterval: Duration = .seconds(5)
    // Each poll spawns sqlite3; archive, delete and title changes on idle threads can wait longer.
    private static let codexThreadMetadataIdleMonitorInterval: Duration = .seconds(45)
    private nonisolated static let codexCompactionSignalRefreshDebounce: Duration = .milliseconds(150)
    private nonisolated static let codexCompactionSignalMinRefreshInterval: Duration = .seconds(2)
    private static let processMissLimit = 2
    private static let processStartTolerance: TimeInterval = 1
    private static let sleepRetirementCheckInterval: Duration = .seconds(60)
    private static let pendingSessionStartMaxAge: TimeInterval = 10 * 60

    private init() {}

    func handleEvent(_ event: HookEvent) {
        onEventArrived?(event)
        trimPendingSessionStartTimes()
        startSleepRetirementTimerIfNeeded()

        let transcriptPath = ConversationParser.resolvedTranscriptPath(
            for: event.provider,
            sessionId: event.rawSessionId,
            cwd: event.cwd,
            transcriptPath: event.transcriptPath
        )
        let isDone = event.status == "waiting_for_input"

        // WHY: SessionStart fires before there is any user-visible content for a
        // brand new chat. Track it immediately, but don't surface a blank session
        // until later events give us real prompt/reply/tool content.
        if event.event == .sessionStarted,
           sessionStore.session(for: event.sessionKey) == nil {
            pendingSessionStartTimes[event.sessionKey] = Date()
            handleSessionStart(event, transcriptPath: transcriptPath, isInteractive: event.interactive ?? true)
            return
        }

        let sessionStartTimeOverride = pendingSessionStartTimeOverride(for: event)
        let isNewSession = sessionStore.session(for: event.sessionKey) == nil
        let previousTask = sessionStore.session(for: event.sessionKey)?.task
        let session = sessionStore.process(event, sessionStartTimeOverride: sessionStartTimeOverride)
        if AttentionAnnouncer.shouldNotifyWaiting(wasWaiting: previousTask == .waiting, nowWaiting: session.task == .waiting) {
            AttentionAnnouncer.shared.recordWaiting(session: session)
            EdgeGlowController.shared.trigger(.needsYou, session: session)
        }
        // A session that first appears mid-turn (revived after a dismissal, or seen after launch)
        // has no prompt event to start its transcript watcher.
        if isNewSession, session.isInteractive, let transcriptPath,
           ![.userPromptSubmitted, .stop, .sessionEnded].contains(event.event) {
            startFileWatcher(sessionKey: event.sessionKey, transcriptPath: transcriptPath)
        }
        // Record the start time now, while the pid is surely the agent's, so later reuse is detectable.
        if let processId = session.monitoredProcessId {
            _ = isProcessReused(for: session, processId: processId)
        }
        refreshProcessMonitoring()
        refreshCodexThreadMetadataMonitoring()
        scheduleInitialCodexThreadMetadataRefreshIfNeeded(for: event)

        if event.event != .sessionEnded, session.codexArchived {
            endClosedCodexSessions([session])
            return
        }

        switch event.event {
        case .userPromptSubmitted:
            if let transcriptPath {
                markTranscriptPosition(event.sessionKey, transcriptPath)
            } else {
                pendingPositionMarks.removeValue(forKey: event.sessionKey)?.cancel()
            }

            if session.isInteractive, let transcriptPath {
                startFileWatcher(sessionKey: event.sessionKey, transcriptPath: transcriptPath)
            }

            if session.isInteractive,
               event.provider.capabilities.supportsUsageResumeTriggers,
               !SessionStore.isLocalSlashCommand(event.userPrompt) {
                dependencies.handleClaudeUsageResumeTrigger(.userPromptSubmit)
            }

        case .preToolUse:
            if isDone {
                SoundService.shared.playNotificationSound(sessionKey: event.sessionKey, isInteractive: session.isInteractive)
            }

        case .permissionRequest:
            if event.provider.capabilities.supportsPermissionPrompts {
                SoundService.shared.playNotificationSound(sessionKey: event.sessionKey, isInteractive: session.isInteractive)
            }

        case .postToolUse:
            if let transcriptPath {
                scheduleFileSync(sessionKey: event.sessionKey, transcriptPath: transcriptPath)
            }

        case .sessionStarted:
            // WHY: Existing Codex sessions can emit SessionStart on resume,
            // and we still want to refresh the parser baseline/watcher even
            // though the visible session already exists.
            handleSessionStart(event, transcriptPath: transcriptPath, isInteractive: session.isInteractive)

        case .stop:
            if previousTask == .working || previousTask == .compacting {
                EdgeGlowController.shared.trigger(EarSessionSnapshot(session: session).failed ? .failed : .done, session: session)
            }
            if !(session.isInteractive && QuietFocus.shared.holdIfFocusing(
                sessionKey: event.sessionKey,
                name: sessionStore.shortLabel(for: session)
            )) {
                SoundService.shared.playNotificationSound(sessionKey: event.sessionKey, isInteractive: session.isInteractive)
            }
            stopFileWatcher(sessionKey: event.sessionKey)
            if let transcriptPath {
                scheduleFileSync(sessionKey: event.sessionKey, transcriptPath: transcriptPath)
            } else if let reply = event.lastAssistantMessage?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !reply.isEmpty {
                sessionStore.recordAssistantMessages(
                    [AssistantMessage(id: UUID().uuidString, text: reply, timestamp: Date())],
                    for: event.sessionKey
                )
            }
            if event.provider == .devin {
                Task { await DevinUsageService.shared.refresh() }
            }

        case .subagentStarted, .subagentStop:
            break

        case .sessionEnded:
            stopTrackingSession(event.sessionKey)
            return

        default:
            if isDone && session.task != .idle {
                SoundService.shared.playNotificationSound(sessionKey: event.sessionKey, isInteractive: session.isInteractive)
            }
        }

        session.resetSleepTimer()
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

            if !result.messages.isEmpty {
                sessionStore.recordAssistantMessages(result.messages, for: sessionKey)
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

    private func handleSessionStart(_ event: HookEvent, transcriptPath: String?, isInteractive: Bool) {
        if event.provider == .codex, let transcriptPath {
            markTranscriptPosition(event.sessionKey, transcriptPath)
            if isInteractive {
                startFileWatcher(sessionKey: event.sessionKey, transcriptPath: transcriptPath)
            }
        }
        if event.provider.capabilities.supportsUsageResumeTriggers {
            dependencies.handleClaudeUsageResumeTrigger(.sessionStart)
        }
    }

    private func pendingSessionStartTimeOverride(for event: HookEvent) -> Date? {
        guard sessionStore.session(for: event.sessionKey) == nil else {
            return nil
        }

        return pendingSessionStartTimes.removeValue(forKey: event.sessionKey)
    }

    private func trimPendingSessionStartTimes(now: Date = Date()) {
        let cutoff = now.addingTimeInterval(-Self.pendingSessionStartMaxAge)
        pendingSessionStartTimes = pendingSessionStartTimes.filter { _, startTime in
            startTime >= cutoff
        }
    }

    func applyParsedSessionEvents(_ events: [ParsedSessionEvent], for sessionKey: ProviderSessionKey) {
        guard !events.isEmpty,
              let session = sessionStore.session(for: sessionKey) else { return }

        for event in events {
            _ = sessionStore.process(
                HookEvent(
                    provider: session.provider,
                    rawSessionId: session.rawSessionId,
                    transcriptPath: nil,
                    cwd: session.cwd,
                    event: event.event,
                    status: event.status,
                    tool: event.tool,
                    toolInput: event.toolInput,
                    toolUseId: event.toolUseId,
                    userPrompt: nil,
                    permissionMode: nil,
                    interactive: session.isInteractive
                )
            )
        }
    }

    func reconcileFileSyncResult(_ result: ParseResult, for sessionKey: ProviderSessionKey, hasActiveWatcher: Bool) {
        guard let session = sessionStore.session(for: sessionKey) else { return }

        if !result.messages.isEmpty,
           session.isInteractive,
           hasActiveWatcher,
           session.task == .idle || session.task == .sleeping {
            session.updateTask(.working)
            session.updateProcessingState(isProcessing: true)
            session.resetSleepTimer()
        }

        if result.interrupted && session.task == .working {
            session.clearRunningHelpers()
            session.updateTask(.idle)
            session.updateProcessingState(isProcessing: false)
        } else if session.task == .waiting,
                  session.pendingQuestions.isEmpty,
                  Date().timeIntervalSince(session.lastActivity) > Self.waitingClearGuard {
            session.updateTask(.working)
        }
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
            handleEvent(.syntheticEnd(for: session))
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
            handleEvent(.syntheticEnd(for: session))
        }
    }

    func dismissSession(matchingStableId stableId: String) {
        guard let sessionKey = ProviderSessionKey(stableId: stableId) else { return }
        sessionStore.dismissSession(sessionKey)
        // A dismissed agent may still be working; its next event revives the card, which should
        // continue from here rather than replay the transcript.
        stopTrackingSession(sessionKey, keepingTranscriptPosition: true)
    }

    private func stopTrackingSession(_ sessionKey: ProviderSessionKey, keepingTranscriptPosition: Bool = false) {
        pendingSessionStartTimes.removeValue(forKey: sessionKey)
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

    private func scheduleInitialCodexThreadMetadataRefreshIfNeeded(for event: HookEvent) {
        guard codexThreadMetadataAutoRefreshEnabled,
              event.provider == .codex,
              event.transcriptPath != nil,
              !codexThreadMetadataImmediateRefreshKeys.contains(event.sessionKey) else {
            return
        }

        codexThreadMetadataImmediateRefreshKeys.insert(event.sessionKey)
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
        pendingSessionStartTimes.removeAll()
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
        pendingSessionStartTimes[sessionKey] = startTime
    }

    func pendingSessionStartTimeForTesting(sessionKey: ProviderSessionKey) -> Date? {
        pendingSessionStartTimes[sessionKey]
    }

    func hasFileWatcherForTesting(sessionKey: ProviderSessionKey) -> Bool {
        fileWatchers[sessionKey] != nil
    }
#endif

}
