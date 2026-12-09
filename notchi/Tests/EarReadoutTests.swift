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
        XCTAssertEqual(manager.visibleCollapsedRect.width, base.width + 120)
        XCTAssertEqual(manager.visibleCollapsedRect.midX, base.midX)
        // The grown part lies over other apps' menu-bar items, so clicks and hits keep the base rect.
        XCTAssertEqual(manager.activeCollapsedRect, base)
        manager.setEarGrowth(0)
        XCTAssertEqual(manager.visibleCollapsedRect, base)
    }

    func testNeedsYouReadoutCarriesTheAskButOtherStatusesDoNot() {
        let asking = EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "Allow Bash?", now: now)
        XCTAssertEqual(asking.ask, "Allow Bash?")
        XCTAssertEqual(EarLayout.statusLine(asking, showingAsk: false), "needs you")
        XCTAssertEqual(EarLayout.statusLine(asking, showingAsk: true), "Allow Bash?")
        let done = EarReadout(sessionId: "a", name: "a", status: .done, ask: "ignored", now: now)
        XCTAssertNil(done.ask)
        XCTAssertEqual(EarLayout.statusLine(done, showingAsk: true), "done")
    }

    func testTransitionCopiesTheAskIntoTheReadout() {
        let waiting = EarSessionSnapshot(id: "a", name: "a", task: .waiting, failed: false, ask: "Edit NotchShape.swift?")
        let found = EarTransitions.readouts(previous: ["a": snap("a", .working)], current: [waiting], now: now)
        XCTAssertEqual(found.first?.ask, "Edit NotchShape.swift?")
    }

    func testFailedOnlyWhenTheTurnEndedOnTheError() {
        let since = now
        func event(_ status: ToolStatus, after seconds: Double) -> SessionEvent {
            SessionEvent(timestamp: now.addingTimeInterval(seconds), type: "PostToolUse", tool: "Bash", status: status, toolUseId: nil, description: nil)
        }
        let failedTool = event(.error, after: 5)
        XCTAssertTrue(EarSessionSnapshot.endedOnError(lastFinished: failedTool, lastReplyAt: nil, since: since))
        XCTAssertTrue(EarSessionSnapshot.endedOnError(lastFinished: failedTool, lastReplyAt: now.addingTimeInterval(2), since: since))
        XCTAssertFalse(EarSessionSnapshot.endedOnError(lastFinished: failedTool, lastReplyAt: now.addingTimeInterval(9), since: since))
        XCTAssertFalse(EarSessionSnapshot.endedOnError(lastFinished: event(.success, after: 5), lastReplyAt: nil, since: since))
        XCTAssertFalse(EarSessionSnapshot.endedOnError(lastFinished: event(.error, after: -5), lastReplyAt: nil, since: since))
        XCTAssertFalse(EarSessionSnapshot.endedOnError(lastFinished: nil, lastReplyAt: nil, since: since))
    }

    func testBlockedArcClosesInTenSecondStepsOverFiveMinutes() {
        XCTAssertEqual(BlockedArc.fraction(waited: 0), 0)
        XCTAssertEqual(BlockedArc.fraction(waited: 9.9), 0)
        XCTAssertEqual(BlockedArc.fraction(waited: 10), 1.0 / 30)
        XCTAssertEqual(BlockedArc.fraction(waited: 150), 0.5)
        XCTAssertEqual(BlockedArc.fraction(waited: 300), 1)
        XCTAssertEqual(BlockedArc.fraction(waited: 4_000), 1)
        XCTAssertEqual(BlockedArc.fraction(waited: -3), 0)
    }

    func testRollCallPutsNeedsYouFirstAndCapsTheDots() {
        let ordered = RollCallDots.ordered([.idle, .working, .needsYou, .asleep, .needsYou])
        XCTAssertEqual(ordered, [.needsYou, .needsYou, .idle])
        XCTAssertTrue(RollCallDots.ordered([]).isEmpty)
    }
}
