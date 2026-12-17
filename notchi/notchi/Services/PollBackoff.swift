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

    func reset() { current = base }

    /// Sleeps the next interval in `base`-sized ticks, so a `reset()` during the wait cuts it short.
    func sleep(foundSomething: Bool) async {
        next(foundSomething: foundSomething)
        var waited: TimeInterval = 0
        while waited < current, !Task.isCancelled {
            try? await Task.sleep(for: .seconds(base))
            waited += base
        }
    }

    /// A hook event means an agent is active: every poller returns to its base interval.
    static func resetAll() {
        HerdrService.shared.backoff.reset()
        ProcessDiscoveryService.shared.backoff.reset()
        TmuxService.shared.backoff.reset()
    }
}
