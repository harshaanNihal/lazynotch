import XCTest
@testable import lazynotch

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

    func testResetShortensABackedOffWaitToBase() async {
        let b = PollBackoff(base: 0.3, cap: 30)
        b.next(foundSomething: false)  // the next wait will be long
        let started = Date()
        let waiting = Task { await b.sleep(foundSomething: false) }
        try? await Task.sleep(for: .milliseconds(50))
        b.reset()
        await waiting.value
        let waited = Date().timeIntervalSince(started)
        XCTAssertGreaterThanOrEqual(waited, 0.29)
        XCTAssertLessThan(waited, 2)
        XCTAssertEqual(b.current, 0.3)
    }

    func testABurstOfResetsNeverPollsSoonerThanBase() async {
        let b = PollBackoff(base: 0.3, cap: 30)
        let started = Date()
        let waiting = Task { await b.sleep(foundSomething: false) }  // an empty poll: backed off to 0.6
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(10))
            b.reset()
            b.next(foundSomething: false)  // as if the poller found nothing again
        }
        await waiting.value
        XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(started), 0.29)
    }

    func testResetAtBaseLeavesTheWaitAlone() {
        let b = PollBackoff(base: 5, cap: 60)
        b.reset()
        XCTAssertEqual(b.current, 5)
    }
}
