import XCTest
@testable import notchi

final class EarReadoutTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func readout(_ id: String, _ status: EarReadout.Status, at time: Date? = nil) -> EarReadout {
        EarReadout(sessionId: id, name: id, status: status, now: time ?? now)
    }

    private func snap(_ id: String, _ task: NotchiTask, failed: Bool = false) -> EarSessionSnapshot {
        EarSessionSnapshot(id: id, name: id, task: task, failed: failed)
    }

    func testNeedsYouPreemptsDoneAndTheDoneWaitsItsTurn() {
        let queue = EarQueue()
            .offering(readout("a", .done), holdFinishes: false, now: now)
            .offering(readout("b", .needsYou), holdFinishes: false, now: now)
        XCTAssertEqual(queue.current?.sessionId, "b")
        XCTAssertEqual(queue.next?.sessionId, "a")
    }

    func testOnlyOneReadoutWaitsAndTheMoreImportantOneKeepsTheSlot() {
        let queue = EarQueue()
            .offering(readout("a", .needsYou), holdFinishes: false, now: now)
            .offering(readout("b", .done), holdFinishes: false, now: now)
            .offering(readout("c", .failed), holdFinishes: false, now: now)
            .offering(readout("d", .done), holdFinishes: false, now: now)
        XCTAssertEqual(queue.current?.sessionId, "a")
        XCTAssertEqual(queue.next?.sessionId, "c")
    }

    func testExpiryPromotesTheWaitingReadoutWithAFreshTimer() {
        let queue = EarQueue()
            .offering(readout("a", .done), holdFinishes: false, now: now)
            .offering(readout("b", .done, at: now.addingTimeInterval(1)), holdFinishes: false, now: now.addingTimeInterval(1))
        XCTAssertEqual(queue.ticked(now: now.addingTimeInterval(3.9)).current?.sessionId, "a")

        let later = now.addingTimeInterval(4.1)
        let promoted = queue.ticked(now: later)
        XCTAssertEqual(promoted.current?.sessionId, "b")
        XCTAssertEqual(promoted.current?.until, later.addingTimeInterval(4))
        XCTAssertNil(promoted.next)
        XCTAssertNil(promoted.ticked(now: later.addingTimeInterval(4.1)).current)
    }

    func testNeedsYouLastsEightSecondsOrUntilResolved() {
        let queue = EarQueue().offering(readout("a", .needsYou), holdFinishes: false, now: now)
        XCTAssertEqual(queue.ticked(now: now.addingTimeInterval(7.9)).current?.sessionId, "a")
        XCTAssertNil(queue.ticked(now: now.addingTimeInterval(8.1)).current)
        XCTAssertNil(queue.resolvingNeedsYou(sessionId: "a", now: now.addingTimeInterval(1)).current)
    }

    func testFocusHoldsFinishesButNeverNeedsYou() {
        let held = EarQueue()
            .offering(readout("a", .done), holdFinishes: true, now: now)
            .offering(readout("b", .failed), holdFinishes: true, now: now)
        XCTAssertNil(held.current)
        let shown = held.offering(readout("c", .needsYou), holdFinishes: true, now: now)
        XCTAssertEqual(shown.current?.sessionId, "c")
    }

    func testTransitionsFindNewlyWaitingAndFinishedTurnsOnly() {
        let before = ["a": snap("a", .working), "b": snap("b", .idle), "c": snap("c", .working), "d": snap("d", .working)]
        let after = [snap("a", .waiting), snap("b", .idle), snap("c", .idle), snap("d", .idle, failed: true), snap("e", .waiting)]
        let found = EarTransitions.readouts(previous: before, current: after, now: now)
        XCTAssertEqual(found.map { "\($0.sessionId):\($0.status)" }, ["a:needsYou", "c:done", "d:failed", "e:needsYou"])
    }

    func testAlreadyWaitingSessionDoesNotAnnounceAgain() {
        let found = EarTransitions.readouts(previous: ["a": snap("a", .waiting)], current: [snap("a", .waiting)], now: now)
        XCTAssertTrue(found.isEmpty)
    }

    @MainActor
    func testHitAreaGrowsWithTheEarsAndShrinksBack() {
        let manager = NotchPanelManager(
            userDefaults: UserDefaults(suiteName: "EarReadoutTests.\(UUID().uuidString)")!,
            startEventMonitors: false,
            observeExternalState: false
        )
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 180, height: 32),
            notchRect: CGRect(x: 100, y: 0, width: 240, height: 32)
        )
        let base = manager.activeCollapsedRect
        manager.setEarGrowth(60)
        XCTAssertEqual(manager.activeCollapsedRect.width, base.width + 120)
        XCTAssertEqual(manager.activeCollapsedRect.midX, base.midX)
        manager.setEarGrowth(0)
        XCTAssertEqual(manager.activeCollapsedRect, base)
    }
}
