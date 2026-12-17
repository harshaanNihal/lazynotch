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

    /// Back to `base`; a backed-off wait in progress ends now, so the next poll runs at once. At base the wait is left
    /// alone, so a burst of hook events doesn't turn into a poll per event.
    func reset() {
        guard current > base else { return }
        current = base
        sleeper?.cancel()
    }

    /// Sleeps the next interval in one wait (no ticking, so an idle poller wakes once per interval); `reset()` cuts it short.
    func sleep(foundSomething: Bool) async {
        let interval = next(foundSomething: foundSomething)
        let wait = Task { _ = try? await Task.sleep(for: .seconds(interval)) }
        sleeper = wait
        await withTaskCancellationHandler { await wait.value } onCancel: { wait.cancel() }
    }

    /// A hook event means an agent is active: every poller returns to its base interval.
    static func resetAll() {
        HerdrService.shared.backoff.reset()
        ProcessDiscoveryService.shared.backoff.reset()
        TmuxService.shared.backoff.reset()
    }
}
