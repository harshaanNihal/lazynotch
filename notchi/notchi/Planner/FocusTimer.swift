import AppKit
import Observation

nonisolated enum FocusKind: String, Sendable {
    case focus, rest

    var duration: TimeInterval {
        switch self {
        case .focus: 25 * 60
        case .rest: 5 * 60
        }
    }
}

nonisolated enum FocusPhase: Equatable, Sendable {
    case idle
    case running(kind: FocusKind, endsAt: Date)
    case paused(kind: FocusKind, remaining: TimeInterval)
}

@MainActor
@Observable
final class FocusTimer {
    static let shared = FocusTimer()

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let defaultFocusMinutes = 25
    nonisolated static let focusLengthMinutesKey = "focusLengthMinutes"
    nonisolated static let allowedFocusMinutes = [15, 25, 45, 60]

    private(set) var phase: FocusPhase = .idle
    /// The kind an idle timer starts with next.
    var selectedKind: FocusKind = .focus
    var focusMinutes: Int {
        didSet {
            let clamped = Self.allowedFocusMinutes.contains(focusMinutes) ? focusMinutes : Self.defaultFocusMinutes
            if focusMinutes != clamped {
                focusMinutes = clamped
                return
            }
            defaults.set(focusMinutes, forKey: Self.focusLengthMinutesKey)
        }
    }
    private(set) var completedFocusSessionsToday = 0
    private(set) var lastFocusCompletedAt: Date?
    /// Set when a run was started with a length other than its kind's default.
    private var customDuration: TimeInterval?
    private var resetSnapshot: (phase: FocusPhase, customDuration: TimeInterval?)?

    private let defaults: UserDefaults
    private var completionTask: Task<Void, Never>?
    private var sleepObserver: NSObjectProtocol?

    init(
        defaults: UserDefaults = .standard,
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        self.defaults = defaults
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
        selectedKind = kind
        customDuration = duration
        resetSnapshot = nil
        lastFocusCompletedAt = nil
        run(kind: kind, endsAt: Date().addingTimeInterval(duration ?? self.duration(for: kind)))
    }

    func pause() {
        guard case .running(let kind, let endsAt) = phase else { return }
        completionTask?.cancel()
        phase = .paused(kind: kind, remaining: max(0, endsAt.timeIntervalSinceNow))
    }

    func resume() {
        guard case .paused(let kind, let remaining) = phase else { return }
        run(kind: kind, endsAt: Date().addingTimeInterval(remaining))
    }

    func extend(by delta: TimeInterval) {
        guard delta > 0 else { return }
        switch phase {
        case .idle:
            return
        case .running(let kind, let endsAt):
            customDuration = currentDuration + delta
            run(kind: kind, endsAt: endsAt.addingTimeInterval(delta))
        case .paused(let kind, let remaining):
            customDuration = currentDuration + delta
            phase = .paused(kind: kind, remaining: remaining + delta)
        }
    }

    func reset() {
        if phase != .idle { resetSnapshot = (phase, customDuration) }
        completionTask?.cancel()
        customDuration = nil
        phase = .idle
    }

    /// Restores the run a view's Reset just discarded, if it has not ended meanwhile.
    func undoReset() {
        guard let snapshot = resetSnapshot, phase == .idle else { return }
        resetSnapshot = nil
        switch snapshot.phase {
        case .running(let kind, let endsAt):
            guard endsAt > Date() else { return }
            customDuration = snapshot.customDuration
            run(kind: kind, endsAt: endsAt)
        case .paused:
            customDuration = snapshot.customDuration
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

    private func duration(for kind: FocusKind) -> TimeInterval {
        switch kind {
        case .focus: TimeInterval(focusMinutes * 60)
        case .rest: kind.duration
        }
    }

    /// The count is keyed by day, so a view calls this on appear to roll it over after midnight.
    func refreshCompletedCount() {
        completedFocusSessionsToday = defaults.integer(forKey: Self.countKey(for: Date()))
    }

    private func run(kind: FocusKind, endsAt: Date) {
        completionTask?.cancel()
        let phase = FocusPhase.running(kind: kind, endsAt: endsAt)
        self.phase = phase
        completionTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(max(0, endsAt.timeIntervalSinceNow)))
            } catch {
                return
            }
            guard let self, self.phase == phase else { return }
            self.complete(kind)
        }
    }

    private func complete(_ kind: FocusKind) {
        phase = .idle
        customDuration = nil
        NSSound(named: "Glass")?.play()
        switch kind {
        case .focus:
            lastFocusCompletedAt = Date()
            let key = Self.countKey(for: Date())
            defaults.set(defaults.integer(forKey: key) + 1, forKey: key)
            refreshCompletedCount()
            selectedKind = .rest
        case .rest:
            selectedKind = .focus
        }
    }

    private static func countKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let day = String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
        return "plannerFocusSessions-\(day)"
    }
}
