import XCTest
@testable import lazynotch

/// When an alert card may drop, and how long it stays.
@MainActor
final class AlertCardTests: XCTestCase {
    private let needsYou = AttentionMoment.needsYou(ask: "Allow Bash?")
    private var mouse = CGPoint(x: -500, y: -500)
    private var fullscreen = false

    private func manager() -> NotchPanelManager {
        let defaults = UserDefaults(suiteName: "alert-card-tests")!
        defaults.removePersistentDomain(forName: "alert-card-tests")
        let manager = NotchPanelManager(
            notificationCenter: NotificationCenter(), userDefaults: defaults,
            fullscreenWindowDetector: { [unowned self] _ in fullscreen }, mouseLocationProvider: { [unowned self] in mouse },
            startEventMonitors: false, observeExternalState: false
        )
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 224, height: 38), notchRect: CGRect(x: 100, y: 900, width: 274, height: 38), panelRect: CGRect(x: 40, y: 488, width: 450, height: 450)
        )
        return manager
    }

    private func card(_ id: String, _ status: EarReadout.Status, now: Date) -> EarReadout {
        EarReadout(sessionId: id, name: id, status: status, dwell: status == .needsYou ? nil : AlertCardController.finishDwell, now: now)
    }

    func testACardNeedsTheSwitchAndStaysAwayFromCallsFocusAndFullscreen() {
        XCTAssertNil(AttentionPolicy.decide(needsYou, AttentionContext()).card)
        XCTAssertEqual(AttentionPolicy.decide(needsYou, AttentionContext(alertCards: true)).card, .needsYou)
        XCTAssertNil(AttentionPolicy.decide(needsYou, AttentionContext(alertCards: true, isQuiet: true)).card)
        XCTAssertNil(AttentionPolicy.decide(needsYou, AttentionContext(focusHoldsFinishes: true, alertCards: true)).card)
        XCTAssertNil(AttentionPolicy.decide(needsYou, AttentionContext(hiddenForFullscreen: true, alertCards: true)).card)
    }

    func testTheThemeDecidesOnlyUntilTheUserDoes() {
        let defaults = UserDefaults(suiteName: "alert-card-switch-tests")!
        defaults.removePersistentDomain(forName: "alert-card-switch-tests")
        XCTAssertFalse(AppSettings.alertCards(in: defaults, themeDrops: false))
        XCTAssertTrue(AppSettings.alertCards(in: defaults, themeDrops: true))
        defaults.set(false, forKey: AppSettings.alertCardsKey)
        XCTAssertFalse(AppSettings.alertCards(in: defaults, themeDrops: true))
        defaults.set(true, forKey: AppSettings.alertCardsKey)
        XCTAssertTrue(AppSettings.alertCards(in: defaults, themeDrops: false))
    }

    func testHidingForFullscreenEndsTheCard() {
        let manager = manager()
        UserDefaults(suiteName: "alert-card-tests")!.set(true, forKey: AppSettings.hideInFullscreenKey)
        let cards = AlertCardController(panelManager: manager)
        XCTAssertTrue(cards.offer(card("a", .done, now: Date())))
        fullscreen = true
        manager.refreshFullscreenState()
        XCTAssertTrue(manager.isHiddenForFullscreen)
        XCTAssertFalse(manager.isCard)
        fullscreen = false
        manager.refreshFullscreenState()
        XCTAssertFalse(manager.isCard, "a card nobody saw must not come back")
    }

    /// A request that replaced another carries no ask of its own; the agent's last message would be the wrong words.
    func testANeedsYouCardNeverShowsTheLastMessage() {
        XCTAssertNil(AlertCardView.detail(card("a", .needsYou, now: Date()), session: nil))
        XCTAssertEqual(AlertCardView.detail(EarReadout(sessionId: "a", name: "a", status: .needsYou, ask: "Allow Bash?", now: Date()), session: nil), "Allow Bash?")
    }

    func testAFinishedCardLeavesAfterSevenSecondsUnlessThePointerIsOnIt() {
        let manager = manager()
        let cards = AlertCardController(panelManager: manager)
        let start = Date()
        XCTAssertTrue(cards.offer(card("a", .done, now: start), now: start))
        XCTAssertTrue(manager.isCard)
        XCTAssertFalse(manager.isExpanded)
        cards.tick(now: start.addingTimeInterval(6.9))
        XCTAssertTrue(manager.isCard)
        mouse = CGPoint(x: manager.cardRect.midX, y: manager.cardRect.midY)
        cards.tick(now: start.addingTimeInterval(8))
        XCTAssertTrue(manager.isCard)
        mouse = CGPoint(x: -500, y: -500)
        cards.tick(now: start.addingTimeInterval(9))
        XCTAssertEqual(manager.presentation, .closed)
        XCTAssertNil(cards.current)
    }

    func testAnAnsweredRequestTakesItsCardAway() {
        let manager = manager()
        let cards = AlertCardController(panelManager: manager)
        cards.offer(card("a", .needsYou, now: Date()))
        cards.resolveNeedsYou(sessionId: "b")
        XCTAssertTrue(manager.isCard)
        cards.resolveNeedsYou(sessionId: "a")
        XCTAssertEqual(manager.presentation, .closed)
    }

    func testACardNeverCoversAnOpenPanelAndDoesNotComeBackAfterOne() {
        let manager = manager()
        let cards = AlertCardController(panelManager: manager)
        manager.expand()
        XCTAssertFalse(cards.offer(card("a", .needsYou, now: Date())))
        XCTAssertEqual(manager.presentation, .full)
        manager.collapse()

        cards.offer(card("old", .needsYou, now: Date()))
        manager.expand()
        manager.collapse()
        cards.offer(card("new", .done, now: Date()))
        XCTAssertEqual(cards.current?.sessionId, "new")
        cards.dismiss()
    }

    func testACardTakesOnlyItsOwnClicks() {
        let manager = manager()
        let cards = AlertCardController(panelManager: manager)
        cards.offer(card("a", .done, now: Date()))
        XCTAssertEqual(manager.interactiveRect, manager.cardRect)
        XCTAssertLessThan(manager.cardRect.height, 140)
        cards.dismiss()
        XCTAssertEqual(manager.presentation, .closed)
    }
}
