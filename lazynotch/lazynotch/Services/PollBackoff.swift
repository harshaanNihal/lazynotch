import Foundation

/// Idle back-off for the background pollers: the interval doubles while a poll finds nothing, up to `cap`,
/// and snaps back to `base` when it finds something or a hook event arrives.
@MainActor
final class PollBackoff {
    let base: TimeInterval
    let cap: TimeInterval
    private(set) var current: TimeInterval

    init(base: TimeInterval, cap: TimeInterval) {
        self.base = base
        self.cap = cap
        current = base
    }

    @discardableResult
    func next(foundSomething: Bool) -> TimeInterval {
        current = foundSomething ? base : min(current * 2, cap)
        return current
    }

    private var sleeper: Task<Void, Never>?

    /// Back to `base`. A backed-off wait in progress is shortened to end `base` after it began, never sooner, so a
    /// burst of hook events can't turn into a poll per event.
    func reset() {
        guard current > base else { return }
        current = base
        sleeper?.cancel()
    }

    /// Waits the next interval in one sleep (no ticking, so an idle poller wakes once per interval). A `reset()` shortens
    /// it to `base` from when it began.
    func sleep(foundSomething: Bool) async {
        next(foundSomething: foundSomething)
        let began = Date()
        while !Task.isCancelled {
            let remaining = current - Date().timeIntervalSince(began)
            guard remaining > 0 else { return }
            let wait = Task { _ = try? await Task.sleep(for: .seconds(remaining)) }
            sleeper = wait
            await withTaskCancellationHandler { await wait.value } onCancel: { wait.cancel() }
        }
    }

    /// A hook event means an agent is active: every poller returns to its base interval.
    static func resetAll() {
        HerdrService.shared.backoff.reset()
        ProcessDiscoveryService.shared.backoff.reset()
        if ExtensionID.dispatch.isOn() { TmuxService.shared.backoff.reset() }
    }
}
