import AppKit
import Observation

nonisolated enum FocusKind: String, Codable, Equatable, Sendable {
    case focus, rest
}

nonisolated struct FocusSessionRecord: Codable, Equatable, Sendable, Identifiable {
    let start: Date
    let end: Date
    let kind: FocusKind

    var id: String { "\(kind.rawValue)-\(start.timeIntervalSince1970)-\(end.timeIntervalSince1970)" }
    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

nonisolated enum FocusPhase: Equatable, Sendable, Codable {
    case idle
    case running(kind: FocusKind, endsAt: Date)
    case paused(kind: FocusKind, remaining: TimeInterval)
}

/// A running or paused session, kept in defaults so a relaunch can pick it up.
nonisolated struct SavedFocusRun: Codable {
    let phase: FocusPhase
    let activeRunStartedAt: Date?
    let pausedSegmentStart: Date?
    let customDuration: TimeInterval?
}

@MainActor
@Observable
final class FocusTimer {
    static let shared: FocusTimer = {
        isCreated = true
        return FocusTimer()
    }()
    private(set) static var isCreated = false

    /// Turning Day off ends a running session, but never builds the timer to do it.
    static func stopIfCreated() {
        guard isCreated else { return }
        shared.stopSilently()
    }

    /// Ends a running or paused session with no sound and no history entry, as if it was never started.
    func stopSilently() {
        guard phase != .idle else { return }
        completionTask?.cancel()
        activeRunStartedAt = nil
        pausedSegmentStart = nil
        customDuration = nil
        resetSnapshot = nil
        phase = .idle
    }

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let defaultFocusMinutes = 25
    static let restMinutes = 5
    static let minimumRecordedRunDuration: TimeInterval = 60
    nonisolated static let focusLengthMinutesKey = "focusLengthMinutes"
    nonisolated static let allowedFocusMinutes = [15, 25, 45, 60]
    private static let historyRetentionDays = 90
    private static let activeRunKey = "plannerFocusActiveRun"
    private static let countKeyPrefix = "plannerFocusSessions-"
    private static let historyKeyPrefix = "plannerFocusSessionHistory-"

    private(set) var phase: FocusPhase = .idle {
        didSet { persistRun() }
    }
    /// The kind an idle timer starts with next.
    var selectedKind: FocusKind = .focus
    var focusMinutes: Int {
        didSet {
            let clamped = Self.allowedFocusMinutes.contains(focusMinutes) ? focusMinutes : Self.defaultFocusMinutes
            if focusMinutes != clamped {
                focusMinutes = clamped
                return
            }
            if !isDebugSample {
                defaults.set(focusMinutes, forKey: Self.focusLengthMinutesKey)
            }
        }
    }
    private(set) var completedFocusSessionsToday = 0
    private(set) var sessionsToday: [FocusSessionRecord] = []
    private(set) var lastFocusCompletedAt: Date?
    /// Set when a run was started with a length other than its kind's default.
    private var customDuration: TimeInterval?
    /// Start of the active running leg (reset on pause/resume so segments never double-count).
    private(set) var activeRunStartedAt: Date?
    /// Preserved only when paused before `minimumRecordedRunDuration` (or seeded as a paused sample).
    private(set) var pausedSegmentStart: Date?
    private var isDebugSample = false

    private struct ResetSnapshot {
        let phase: FocusPhase
        let customDuration: TimeInterval?
        let activeRunStartedAt: Date?
        let pausedSegmentStart: Date?
        let recordedSession: FocusSessionRecord?
    }
    private var resetSnapshot: ResetSnapshot?

    private let defaults: UserDefaults
    private let now: () -> Date
    private var completionTask: Task<Void, Never>?
    private var sleepObserver: NSObjectProtocol?

    init(
        defaults: UserDefaults = .standard,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.now = now
        let storedMinutes = defaults.integer(forKey: Self.focusLengthMinutesKey)
        self.focusMinutes = Self.allowedFocusMinutes.contains(storedMinutes) ? storedMinutes : Self.defaultFocusMinutes
        refreshCompletedCount()
        sleepObserver = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.pause()
            }
        }
        restoreRun()
        pruneOldDayKeys()
    }

    var currentKind: FocusKind {
        switch phase {
        case .idle: selectedKind
        case .running(let kind, _), .paused(let kind, _): kind
        }
    }

    /// The full length of the current run, for progress.
    var currentDuration: TimeInterval {
        phase == .idle ? duration(for: selectedKind) : customDuration ?? duration(for: currentKind)
    }

    func start(_ kind: FocusKind, duration: TimeInterval? = nil) {
        isDebugSample = false
        selectedKind = kind
        customDuration = duration
        resetSnapshot = nil
        lastFocusCompletedAt = nil
        pausedSegmentStart = nil
        let startTime = now()
        run(kind: kind, endsAt: startTime.addingTimeInterval(duration ?? self.duration(for: kind)), startedAt: startTime)
    }

    func pause() {
        guard case .running(let kind, let endsAt) = phase else { return }
        completionTask?.cancel()
        let currentTime = now()
        if let startTime = activeRunStartedAt {
            if currentTime.timeIntervalSince(startTime) >= Self.minimumRecordedRunDuration {
                recordSession(start: startTime, end: currentTime, kind: kind)
                pausedSegmentStart = nil
            } else {
                pausedSegmentStart = startTime
            }
        }
        activeRunStartedAt = nil
        phase = .paused(kind: kind, remaining: max(0, endsAt.timeIntervalSince(currentTime)))
    }

    func resume() {
        guard case .paused(let kind, let remaining) = phase else { return }
        let currentTime = now()
        pausedSegmentStart = nil
        run(kind: kind, endsAt: currentTime.addingTimeInterval(remaining), startedAt: currentTime)
    }

    func extend(by delta: TimeInterval) {
        guard delta > 0 else { return }
        switch phase {
        case .idle:
            return
        case .running(let kind, let endsAt):
            customDuration = currentDuration + delta
            run(kind: kind, endsAt: endsAt.addingTimeInterval(delta), startedAt: activeRunStartedAt ?? now())
        case .paused(let kind, let remaining):
            customDuration = currentDuration + delta
            phase = .paused(kind: kind, remaining: remaining + delta)
        }
    }

    func reset() {
        let currentTime = now()
        var recordedOnReset: FocusSessionRecord?
        let savedStart = activeRunStartedAt
        let savedPausedStart = pausedSegmentStart

        if case .running(let kind, _) = phase, let startTime = activeRunStartedAt,
           currentTime.timeIntervalSince(startTime) >= Self.minimumRecordedRunDuration {
            recordedOnReset = recordSession(start: startTime, end: currentTime, kind: kind)
        }

        if phase != .idle {
            resetSnapshot = ResetSnapshot(
                phase: phase,
                customDuration: customDuration,
                activeRunStartedAt: savedStart,
                pausedSegmentStart: savedPausedStart,
                recordedSession: recordedOnReset
            )
        }
        completionTask?.cancel()
        activeRunStartedAt = nil
        pausedSegmentStart = nil
        customDuration = nil
        phase = .idle
    }

    /// Restores the run a view's Reset just discarded, if it has not ended meanwhile.
    func undoReset() {
        guard let snapshot = resetSnapshot, phase == .idle else { return }
        resetSnapshot = nil
        let currentTime = now()
        if let recorded = snapshot.recordedSession {
            removeSession(recorded)
        }
        switch snapshot.phase {
        case .running(let kind, let endsAt):
            guard endsAt > currentTime else { return }
            customDuration = snapshot.customDuration
            pausedSegmentStart = nil
            run(kind: kind, endsAt: endsAt, startedAt: snapshot.activeRunStartedAt ?? currentTime)
        case .paused:
            customDuration = snapshot.customDuration
            activeRunStartedAt = nil
            pausedSegmentStart = snapshot.pausedSegmentStart
            phase = snapshot.phase
        case .idle:
            break
        }
    }

    func remaining(at date: Date) -> TimeInterval {
        switch phase {
        case .idle: duration(for: selectedKind)
        case .running(_, let endsAt): max(0, endsAt.timeIntervalSince(date))
        case .paused(_, let remaining): remaining
        }
    }

    /// Live segment for the session river bar while running or paused before a leg is committed.
    func liveSegment(at date: Date) -> (start: Date, end: Date, kind: FocusKind, isRunning: Bool)? {
        switch phase {
        case .idle:
            return nil
        case .running(let kind, _):
            let start = activeRunStartedAt ?? date
            return (start, max(start, date), kind, true)
        case .paused(let kind, let remaining):
            guard let start = pausedSegmentStart else { return nil }
            let elapsed = max(0, currentDuration - remaining)
            return (start, start.addingTimeInterval(elapsed), kind, false)
        }
    }

    private func persistRun() {
        guard !isDebugSample else { return }
        guard phase != .idle else {
            defaults.removeObject(forKey: Self.activeRunKey)
            return
        }
        let saved = SavedFocusRun(
            phase: phase,
            activeRunStartedAt: activeRunStartedAt,
            pausedSegmentStart: pausedSegmentStart,
            customDuration: customDuration
        )
        if let data = try? JSONEncoder().encode(saved) {
            defaults.set(data, forKey: Self.activeRunKey)
        }
    }

    /// Puts back a session the app was in when it quit. One that ended meanwhile is recorded as completed.
    private func restoreRun() {
        guard let data = defaults.data(forKey: Self.activeRunKey),
              let saved = try? JSONDecoder().decode(SavedFocusRun.self, from: data) else { return }
        switch saved.phase {
        case .running(let kind, let endsAt) where endsAt > now():
            customDuration = saved.customDuration
            run(kind: kind, endsAt: endsAt, startedAt: saved.activeRunStartedAt ?? now())
        case .paused:
            customDuration = saved.customDuration
            activeRunStartedAt = nil
            pausedSegmentStart = saved.pausedSegmentStart
            phase = saved.phase
        case .running(let kind, let endsAt):
            defaults.removeObject(forKey: Self.activeRunKey)
            recordRunFinishedWhileQuit(kind: kind, endsAt: endsAt, saved: saved)
        case .idle:
            defaults.removeObject(forKey: Self.activeRunKey)
        }
    }

    /// The run's end time passed while the app was closed: the user did the time, so it goes into history at its planned length.
    private func recordRunFinishedWhileQuit(kind: FocusKind, endsAt: Date, saved: SavedFocusRun) {
        let planned = saved.customDuration ?? duration(for: kind)
        let start = saved.activeRunStartedAt ?? endsAt.addingTimeInterval(-planned)
        recordSession(start: start, end: endsAt, kind: kind)
        switch kind {
        case .focus:
            let key = Self.countKey(for: endsAt)
            defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
            refreshCompletedCount()
            selectedKind = .rest
        case .rest:
            selectedKind = .focus
        }
    }

    /// Drops per-day keys older than `historyRetentionDays`, so the defaults domain stops growing.
    private func pruneOldDayKeys() {
        guard let cutoffDate = Calendar.current.date(byAdding: .day, value: -Self.historyRetentionDays, to: now()) else { return }
        let cutoff = Self.dayString(for: cutoffDate)
        for key in defaults.dictionaryRepresentation().keys {
            for prefix in [Self.countKeyPrefix, Self.historyKeyPrefix] where key.hasPrefix(prefix) {
                if String(key.dropFirst(prefix.count)) < cutoff {
                    defaults.removeObject(forKey: key)
                }
            }
        }
    }

    private func duration(for kind: FocusKind) -> TimeInterval {
        switch kind {
        case .focus: TimeInterval(focusMinutes * 60)
        case .rest: TimeInterval(Self.restMinutes * 60)
        }
    }

    /// Keyed by day, so a view calls this on appear to roll counts and history over after midnight.
    func refreshCompletedCount() {
        guard !isDebugSample else { return }
        let currentTime = now()
        completedFocusSessionsToday = defaults.integer(forKey: Self.countKey(for: currentTime))
        sessionsToday = loadSessions(for: currentTime)
    }

    private func run(kind: FocusKind, endsAt: Date, startedAt: Date) {
        completionTask?.cancel()
        activeRunStartedAt = startedAt
        let phase = FocusPhase.running(kind: kind, endsAt: endsAt)
        self.phase = phase
        let sleepSeconds = max(0, endsAt.timeIntervalSince(now()))
        completionTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(sleepSeconds))
            } catch {
                return
            }
            guard let self, self.phase == phase else { return }
            self.complete(kind)
        }
    }

    private func complete(_ kind: FocusKind) {
        let currentTime = now()
        let startTime = activeRunStartedAt ?? currentTime.addingTimeInterval(-currentDuration)
        activeRunStartedAt = nil
        pausedSegmentStart = nil
        phase = .idle
        customDuration = nil
        recordSession(start: startTime, end: currentTime, kind: kind)
        SoundService.shared.playFocusChime()
        switch kind {
        case .focus:
            lastFocusCompletedAt = currentTime
            let key = Self.countKey(for: currentTime)
            defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
            refreshCompletedCount()
            selectedKind = .rest
        case .rest:
            selectedKind = .focus
        }
    }

    @discardableResult
    private func recordSession(start: Date, end: Date, kind: FocusKind) -> FocusSessionRecord {
        let clampedEnd = max(start, end)
        let record = FocusSessionRecord(start: start, end: clampedEnd, kind: kind)
        guard !isDebugSample else {
            sessionsToday.append(record)
            return record
        }
        var stored = loadSessions(for: clampedEnd)
        stored.append(record)
        saveSessions(stored, for: clampedEnd)
        if Calendar.current.isDate(clampedEnd, inSameDayAs: now()) {
            sessionsToday = stored
        }
        return record
    }

    private func removeSession(_ record: FocusSessionRecord) {
        if let index = sessionsToday.lastIndex(of: record) {
            sessionsToday.remove(at: index)
        }
        guard !isDebugSample else { return }
        var stored = loadSessions(for: record.end)
        if let index = stored.lastIndex(of: record) {
            stored.remove(at: index)
            saveSessions(stored, for: record.end)
        }
    }

    private func loadSessions(for date: Date) -> [FocusSessionRecord] {
        guard let data = defaults.data(forKey: Self.historyKey(for: date)),
              let decoded = try? JSONDecoder().decode([FocusSessionRecord].self, from: data) else {
            return []
        }
        return decoded
    }

    private func saveSessions(_ sessions: [FocusSessionRecord], for date: Date) {
        guard let data = try? JSONEncoder().encode(sessions) else { return }
        defaults.set(data, forKey: Self.historyKey(for: date))
    }

    private static func dayString(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    private static func countKey(for date: Date) -> String {
        countKeyPrefix + dayString(for: date)
    }

    static func historyKey(for date: Date) -> String {
        historyKeyPrefix + dayString(for: date)
    }

    #if DEBUG
    /// Captures only: `NOTCHDECK_FOCUS_SAMPLE=running|paused|idle` seeds timer state + 3 finished sessions in memory.
    func applyDebugSample(_ mode: String, currentNow: Date = Date(), quiet: QuietFocus = .shared) {
        let normalized = mode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard ["running", "paused", "idle"].contains(normalized) else { return }

        completionTask?.cancel()
        isDebugSample = true
        focusMinutes = 25
        selectedKind = .focus
        customDuration = nil
        resetSnapshot = nil
        lastFocusCompletedAt = nil

        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: currentNow)
        let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: dayStart) ?? dayStart

        let finished: [FocusSessionRecord]
        if currentNow >= noon {
            func at(_ h: Int, _ m: Int) -> Date {
                calendar.date(bySettingHour: h, minute: m, second: 0, of: dayStart) ?? currentNow
            }
            finished = [
                FocusSessionRecord(start: at(9, 25), end: at(9, 50), kind: .focus),
                FocusSessionRecord(start: at(9, 50), end: at(9, 55), kind: .rest),
                FocusSessionRecord(start: at(10, 30), end: at(10, 55), kind: .focus),
            ]
        } else {
            finished = [
                FocusSessionRecord(start: currentNow.addingTimeInterval(-150 * 60), end: currentNow.addingTimeInterval(-125 * 60), kind: .focus),
                FocusSessionRecord(start: currentNow.addingTimeInterval(-125 * 60), end: currentNow.addingTimeInterval(-120 * 60), kind: .rest),
                FocusSessionRecord(start: currentNow.addingTimeInterval(-75 * 60), end: currentNow.addingTimeInterval(-50 * 60), kind: .focus),
            ]
        }
        sessionsToday = finished
        completedFocusSessionsToday = finished.filter { $0.kind == .focus }.count

        let sampleHeld: [HeldFinish] = [
            HeldFinish(
                sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "sample-web-app"),
                name: "web-app",
                finishedAt: currentNow.addingTimeInterval(-8 * 60),
                elapsed: 4 * 60 + 20
            ),
            HeldFinish(
                sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "sample-api"),
                name: "api-server",
                finishedAt: currentNow.addingTimeInterval(-3 * 60),
                elapsed: 9 * 60 + 20
            ),
        ]

        switch normalized {
        case "running":
            let remaining: TimeInterval = 12 * 60 + 48
            activeRunStartedAt = currentNow.addingTimeInterval(-(25 * 60 - remaining))
            pausedSegmentStart = nil
            phase = .running(kind: .focus, endsAt: currentNow.addingTimeInterval(remaining))
            quiet.seedDebugSample(sampleHeld)
        case "paused":
            let remaining: TimeInterval = 12 * 60 + 40
            activeRunStartedAt = nil
            pausedSegmentStart = currentNow.addingTimeInterval(-(25 * 60 - remaining))
            phase = .paused(kind: .focus, remaining: remaining)
            quiet.seedDebugSample(sampleHeld)
        default:
            activeRunStartedAt = nil
            pausedSegmentStart = nil
            phase = .idle
            quiet.seedDebugSample([])
        }
    }
    #endif
}

/// The Focus centrepiece: one creature whose glow drains with the run and whose eyes close in its last minute.
enum FocusCreature {
    static let lastMinute: TimeInterval = 60
    /// The drained glow, as a share of full: the asleep 6% over the working 85%.
    static let drainedGlow = 0.07

    static func mood(phase: FocusPhase, remaining: TimeInterval) -> PetMood {
        switch phase {
        case .idle: .working
        case .running(.rest, _), .paused(.rest, _): .idle
        case .running(.focus, _), .paused(.focus, _): remaining <= lastMinute ? .idle : .working
        }
    }

    /// Full at the start, `drainedGlow` at the end; `stepped` holds it to whole minutes for Reduce Motion and Still.
    static func glowLevel(elapsed: TimeInterval, duration: TimeInterval, stepped: Bool) -> Double {
        guard duration > 0 else { return 1 }
        let shown = stepped ? (elapsed / 60).rounded(.down) * 60 : elapsed
        let fraction = min(max(shown / duration, 0), 1)
        return 1 - (1 - drainedGlow) * fraction
    }

    /// The `glowReveal` progress at which a rank-0 creature's glow stands at `level`; inverts `CreatureSignature.revealStrength`.
    static func revealProgress(forGlow level: Double) -> Double {
        let x = 1 - cbrt(1 - min(max(level, 0), 1))
        return 0.30 + 0.45 * x
    }
}
