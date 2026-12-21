import XCTest
@testable import lazynotch

final class EarReadoutTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    private func readout(_ id: String, _ status: EarReadout.Status, at time: Date? = nil) -> EarReadout {
        EarReadout(sessionId: id, name: id, status: status, now: time ?? now)
    }

    func testOnlyAWaitingAgentsNameTakesTheNeedsYouColour() {
        let now = Date()
        for (status, amber) in [(EarReadout.Status.needsYou, true), (.done, false), (.failed, false)] {
            XCTAssertEqual(EarReadout(sessionId: "a", name: "app", status: status, now: now).nameUsesNeedsYou, amber)
        }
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
        // The grown part is drawn black, so it takes the click; the base rect is what hover and the mouse-down monitor test.
        XCTAssertEqual(manager.activeCollapsedRect, base)
        XCTAssertEqual(manager.interactiveRect, manager.visibleCollapsedRect)
        manager.setEarGrowth(0)
        XCTAssertEqual(manager.visibleCollapsedRect, base)
    }

    @MainActor
    func testEachEarGrowsOnItsOwnSideOnly() {
        let manager = NotchPanelManager(
            userDefaults: UserDefaults(suiteName: "EarReadoutTests.\(UUID().uuidString)")!,
            startEventMonitors: false,
            observeExternalState: false
        )
        manager.setGeometryForTesting(notchSize: CGSize(width: 180, height: 32), notchRect: CGRect(x: 100, y: 0, width: 240, height: 32))
        let base = manager.activeCollapsedRect
        manager.setLabelGrowth(left: 0, right: 24)
        XCTAssertEqual(manager.visibleCollapsedRect.minX, base.minX)
        XCTAssertEqual(manager.visibleCollapsedRect.maxX, base.maxX + 24)
        // A readout's name line stacks on the left ear's labels; the right ear is the labels alone while only the name shows.
        manager.setLabelGrowth(left: 10, right: 24)
        manager.setEarGrowth(60, nameOnly: true)
        XCTAssertEqual(manager.earGrowthLeft, 70)
        XCTAssertEqual(manager.earGrowthRight, 24)
        manager.setEarGrowth(60)
        XCTAssertEqual(manager.earGrowthRight, 84)
    }

    func testOnlyASlotWithNothingToDrawIsEmpty() {
        XCTAssertTrue(EarLayout.slotIsEmpty(.ring, hasCreature: true, hasRing: false))
        XCTAssertFalse(EarLayout.slotIsEmpty(.ring, hasCreature: false, hasRing: true))
        XCTAssertTrue(EarLayout.slotIsEmpty(.nothing, hasCreature: true, hasRing: true))
        XCTAssertTrue(EarLayout.slotIsEmpty(.latest, hasCreature: false, hasRing: true))
        XCTAssertFalse(EarLayout.slotIsEmpty(.latest, hasCreature: true, hasRing: false))
        XCTAssertFalse(EarLayout.slotIsEmpty(.agenda, hasCreature: false, hasRing: false))
    }

    func testTheWaitReminderIsATextReadoutAndKeepsItsMarkWhenRestamped() {
        let reminder = EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "waiting 5m", isReminder: true, now: now.addingTimeInterval(5))
        XCTAssertTrue(reminder.isReminder)
        let queue = EarQueue()
            .offering(readout("b", .needsYou), holdFinishes: false, now: now)
            .offering(reminder, holdFinishes: false, now: now.addingTimeInterval(5))
        XCTAssertTrue(queue.next?.isReminder == true)
        XCTAssertTrue(queue.ticked(now: now.addingTimeInterval(9)).current?.isReminder == true)
        XCTAssertFalse(readout("a", .needsYou).isReminder)
    }

    @MainActor
    func testFrozenReadoutSurvivesItsDwellUntilCancelled() {
        let controller = EarReadoutController(panelManager: NotchPanelManager(
            userDefaults: UserDefaults(suiteName: "EarReadoutTests.\(UUID().uuidString)")!,
            startEventMonitors: false,
            observeExternalState: false
        ))
        controller.debugOffer(.done)
        XCTAssertNotNil(controller.current)
        controller.freeze()
        XCTAssertTrue(controller.isFrozen)
        controller.resolveNeedsYou(sessionId: "nobody")
        controller.resolveNeedsYou(sessionId: "nobody", now: Date().addingTimeInterval(60))
        XCTAssertNotNil(controller.current)
        controller.cancel()
        XCTAssertNil(controller.current)
        XCTAssertFalse(controller.isFrozen)
    }

    @MainActor
    func testNameOnlyReadoutNeedsNoStatusWidth() {
        let long = EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "Allow this very long command to run?", now: now)
        XCTAssertLessThanOrEqual(EarLayout.growth(for: long, showingAsk: true, nameOnly: true), EarLayout.growth(for: long, showingAsk: true))
        XCTAssertEqual(EarLayout.growth(for: long, showingAsk: true, nameOnly: true), EarLayout.minGrowth)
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

    func testFailedOnlyWhenTheTurnEndedOnTheError() {
        let since = now
        func event(_ status: ToolStatus, after seconds: Double) -> SessionEvent {
            SessionEvent(timestamp: now.addingTimeInterval(seconds), type: "PostToolUse", tool: "Bash", status: status, toolUseId: nil, description: nil)
        }
        let failedTool = event(.error, after: 5)
        XCTAssertTrue(SessionReducer.endedOnError(lastFinished: failedTool, lastReplyAt: nil, since: since))
        XCTAssertTrue(SessionReducer.endedOnError(lastFinished: failedTool, lastReplyAt: now.addingTimeInterval(2), since: since))
        XCTAssertFalse(SessionReducer.endedOnError(lastFinished: failedTool, lastReplyAt: now.addingTimeInterval(9), since: since))
        XCTAssertFalse(SessionReducer.endedOnError(lastFinished: event(.success, after: 5), lastReplyAt: nil, since: since))
        XCTAssertFalse(SessionReducer.endedOnError(lastFinished: event(.error, after: -5), lastReplyAt: nil, since: since))
        XCTAssertFalse(SessionReducer.endedOnError(lastFinished: nil, lastReplyAt: nil, since: since))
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
        // More than three others: two dots and a "+N" for the rest.
        XCTAssertEqual(ordered, [.needsYou, .needsYou])
        XCTAssertEqual(RollCallDots.ordered([.idle, .working, .asleep]), [.idle, .working, .asleep])
        XCTAssertTrue(RollCallDots.ordered([]).isEmpty)
    }

    @MainActor
    func testBlockedCreatureStopsBobbingAfterTheArcCloses() {
        let since = Date(timeIntervalSinceReferenceDate: 1_000)
        XCTAssertFalse(GlowPet.isLongWait(since: since, at: since.addingTimeInterval(BlockedArc.span - 1)))
        XCTAssertTrue(GlowPet.isLongWait(since: since, at: since.addingTimeInterval(BlockedArc.span)))
        XCTAssertFalse(GlowPet.isLongWait(since: nil, at: since))
    }

    @MainActor
    func testFleetSummaryNamesTheOthersByMood() {
        XCTAssertNil(NotchContentView.fleetSummary([]))
        XCTAssertEqual(NotchContentView.fleetSummary([.working]), "1 other agent: 1 busy")
        XCTAssertEqual(NotchContentView.fleetSummary([.working, .idle, .idle, .needsYou]), "4 other agents: 1 needs you, 1 busy, 2 resting")
    }
}

@MainActor
final class EarAnnouncementTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    func testNeedsYouIsSpokenByTheAnnouncerNotTheEarsButDoneFailedAndReminderStayWithTheEars() {
        XCTAssertNil(EarReadoutController.announcement(for: EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "Allow Bash?", now: now)))
        XCTAssertEqual(EarReadoutController.announcement(for: EarReadout(sessionId: "a", name: "a", status: .done, now: now)), "a, done")
        XCTAssertEqual(EarReadoutController.announcement(for: EarReadout(sessionId: "a", name: "a", status: .failed, now: now)), "a, failed")
        let reminder = EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "waiting 5m", isReminder: true, now: now)
        XCTAssertEqual(EarReadoutController.announcement(for: reminder), "a, waiting 5m")
    }

    func testOfferedReadoutsShowAndResolveNeedsYouDropsOnlyThatSession() {
        let controller = EarReadoutController(
            panelManager: NotchPanelManager(
                userDefaults: UserDefaults(suiteName: "EarReadoutTests.\(UUID().uuidString)")!,
                startEventMonitors: false, observeExternalState: false
            ),
            anyoneWaiting: { true }
        )
        controller.offer(EarReadout(sessionId: "a", name: "a", status: .needsYou, now: Date()))
        XCTAssertEqual(controller.current?.sessionId, "a")
        XCTAssertTrue(controller.drawsAsLabels(controller.current!))
        controller.resolveNeedsYou(sessionId: "b")
        XCTAssertEqual(controller.current?.sessionId, "a")
        controller.resolveNeedsYou(sessionId: "a")
        XCTAssertNil(controller.current)
    }
}
