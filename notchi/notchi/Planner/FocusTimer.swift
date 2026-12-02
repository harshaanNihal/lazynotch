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

    private(set) var phase: FocusPhase = .idle
    /// The kind an idle timer starts with next.
    var selectedKind: FocusKind = .focus
    private(set) var completedFocusSessionsToday = 0
    /// Set when a run was started with a length other than its kind's default.
    private var customDuration: TimeInterval?

    private let defaults: UserDefaults
    private var completionTask: Task<Void, Never>?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        refreshCompletedCount()
    }

    var currentKind: FocusKind {
        switch phase {
        case .idle: selectedKind
        case .running(let kind, _), .paused(let kind, _): kind
        }
    }

    /// The full length of the current run, for progress.
    var currentDuration: TimeInterval {
        phase == .idle ? selectedKind.duration : customDuration ?? currentKind.duration
    }

    func start(_ kind: FocusKind, duration: TimeInterval? = nil) {
        selectedKind = kind
        customDuration = duration
        run(kind: kind, endsAt: Date().addingTimeInterval(duration ?? kind.duration))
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

    func reset() {
        completionTask?.cancel()
        phase = .idle
    }

    func remaining(at date: Date) -> TimeInterval {
        switch phase {
        case .idle: selectedKind.duration
        case .running(_, let endsAt): max(0, endsAt.timeIntervalSince(date))
        case .paused(_, let remaining): remaining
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
        NSSound(named: "Glass")?.play()
        switch kind {
        case .focus:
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
