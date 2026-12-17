import XCTest
@testable import notchi

@MainActor
final class PollBackoffTests: XCTestCase {
    func testGrowsOnEmptyAndCaps() {
        let b = PollBackoff(base: 10, cap: 30)
        XCTAssertEqual(b.next(foundSomething: false), 20)
        XCTAssertEqual(b.next(foundSomething: false), 30)
        XCTAssertEqual(b.next(foundSomething: false), 30)
    }

    func testResetsOnFound() {
        let b = PollBackoff(base: 5, cap: 60)
        b.next(foundSomething: false); b.next(foundSomething: false)
        XCTAssertEqual(b.next(foundSomething: true), 5)
    }

    func testResetOnHookEvent() {
        let b = PollBackoff(base: 5, cap: 60)
        b.next(foundSomething: false)
        b.reset()
        XCTAssertEqual(b.current, 5)
    }

    func testPollerCapsMeetIdleBudget() {
        // Idle spawns/minute: ps 60/30 + herdr 60/60 + tmux (2 spawns) 120/120 = 4.
        XCTAssertLessThanOrEqual(ProcessDiscoveryService.shared.backoff.cap, 30)
        XCTAssertEqual(HerdrService.shared.backoff.cap, 60)
        XCTAssertEqual(TmuxService.shared.backoff.cap, 120)
    }

    func testResetEndsABackedOffWaitAtOnce() async {
        let b = PollBackoff(base: 0.05, cap: 30)
        b.next(foundSomething: false)  // the next wait will be long
        let started = Date()
        let waiting = Task { await b.sleep(foundSomething: false) }
        try? await Task.sleep(for: .milliseconds(100))
        b.reset()
        await waiting.value
        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
        XCTAssertEqual(b.current, 0.05)
    }

    func testResetAtBaseLeavesTheWaitAlone() {
        let b = PollBackoff(base: 5, cap: 60)
        b.reset()
        XCTAssertEqual(b.current, 5)
    }
}
