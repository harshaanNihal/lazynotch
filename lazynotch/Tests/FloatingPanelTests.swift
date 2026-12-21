import AppKit
import XCTest
@testable import lazynotch

@MainActor
final class FloatingPanelTests: XCTestCase {
    private final class Screens { var frames = [CGRect(x: 0, y: 0, width: 1440, height: 875)] }

    private var suites: [String] = []

    override func tearDown() {
        suites.forEach { UserDefaults(suiteName: $0)?.removePersistentDomain(forName: $0) }
        suites.removeAll()
        super.tearDown()
    }

    private func makeDefaults() -> UserDefaults {
        let name = "FloatingPanelTests-\(UUID().uuidString)"
        suites.append(name)
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func makeManager(defaults: UserDefaults, screens: Screens = Screens(), center: NotificationCenter = NotificationCenter()) -> NotchPanelManager {
        let manager = NotchPanelManager(
            notificationCenter: center,
            userDefaults: defaults,
            activeSessionCountProvider: { 0 },
            mouseLocationProvider: { .zero },
            pinToggleFeedback: {},
            screenFramesProvider: { screens.frames },
            startEventMonitors: false,
            observeExternalState: false
        )
        setGeometry(manager)
        return manager
    }

    /// A notch at the top centre of a 1440 x 900 screen (menu bar 25 pt) and the panel hanging from it.
    private func setGeometry(_ manager: NotchPanelManager, panelSize: CGSize = CGSize(width: 490, height: 450)) {
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 190, height: 38),
            notchRect: CGRect(x: 600, y: 862, width: 240, height: 38),
            panelRect: CGRect(x: 720 - panelSize.width / 2, y: 900 - panelSize.height, width: panelSize.width, height: panelSize.height)
        )
    }

    private func pinnedFloating(_ manager: NotchPanelManager) {
        manager.expand()
        manager.togglePin()
        manager.float()
    }

    // MARK: Floating state

    func testFloatNeedsAPinnedFullPanel() {
        let manager = makeManager(defaults: makeDefaults())
        manager.float()
        XCTAssertFalse(manager.isFloating, "closed")
        manager.expand()
        manager.float()
        XCTAssertFalse(manager.isFloating, "open but not pinned")
        manager.togglePin()
        manager.float()
        XCTAssertTrue(manager.isFloating)
    }

    func testFirstFloatSitsBelowTheNotchAndDockReturnsToIt() {
        let manager = makeManager(defaults: makeDefaults())
        let docked = manager.panelRect
        pinnedFloating(manager)
        XCTAssertEqual(manager.panelRect.midX, manager.notchRect.midX, accuracy: 0.5)
        XCTAssertLessThan(manager.panelRect.maxY, manager.notchRect.minY)
        XCTAssertEqual(manager.panelRect.size, docked.size)
        manager.dock()
        XCTAssertFalse(manager.isFloating)
        XCTAssertTrue(manager.isExpanded)
        XCTAssertTrue(manager.isPinned)
        XCTAssertEqual(manager.panelRect, docked)
    }

    func testCollapseEndsFloatingSoTheNextOpenIsDocked() {
        let manager = makeManager(defaults: makeDefaults())
        let docked = manager.panelRect
        pinnedFloating(manager)
        manager.collapse()
        XCTAssertFalse(manager.isFloating)
        XCTAssertFalse(manager.isPinned)
        manager.expand()
        XCTAssertEqual(manager.panelRect, docked)
    }

    func testOutsideClickAndPinToggleLeaveAFloatingPanelAlone() {
        let manager = makeManager(defaults: makeDefaults())
        pinnedFloating(manager)
        manager.handleMouseDownForTesting(at: CGPoint(x: 5, y: 5))
        manager.togglePin()
        XCTAssertTrue(manager.isExpanded)
        XCTAssertTrue(manager.isFloating)
        XCTAssertTrue(manager.isPinned)
    }

    func testTheHitRectFollowsAMove() {
        let manager = makeManager(defaults: makeDefaults())
        pinnedFloating(manager)
        let window = NotchPanelManager.windowFrame(around: manager.panelRect, topInset: manager.windowTopInset)
        let moved = manager.floatingWindowDidMove(to: window.offsetBy(dx: -200, dy: -100))
        XCTAssertEqual(manager.interactiveRect.minX, window.minX - 200, accuracy: 0.5)
        XCTAssertEqual(NotchPanelManager.panelRect(inWindow: moved, topInset: manager.windowTopInset), manager.panelRect)
        XCTAssertTrue(manager.interactiveRect.contains(CGPoint(x: manager.panelRect.midX, y: manager.panelRect.midY)))
    }

    func testFloatAndDockEachTellTheWindowOnce() {
        let center = NotificationCenter()
        let manager = makeManager(defaults: makeDefaults(), center: center)
        manager.expand()
        manager.togglePin()
        var posts = 0
        let token = center.addObserver(forName: .lazyNotchPanelExpansionDidChange, object: nil, queue: nil) { _ in posts += 1 }
        defer { center.removeObserver(token) }
        manager.float()
        manager.float()
        XCTAssertEqual(posts, 1)
        manager.dock()
        manager.dock()
        XCTAssertEqual(posts, 2)
    }

    func testEscNeverClosesAFloatingPanelAndCmdWAlwaysCloses() {
        XCTAssertEqual(NotchContentView.collapseAnswer(isClose: false, stepsBack: false, isFloating: false), .close)
        XCTAssertEqual(NotchContentView.collapseAnswer(isClose: false, stepsBack: false, isFloating: true), .stay)
        for floating in [false, true] {
            XCTAssertEqual(NotchContentView.collapseAnswer(isClose: false, stepsBack: true, isFloating: floating), .goBack)
            for steps in [false, true] {
                XCTAssertEqual(NotchContentView.collapseAnswer(isClose: true, stepsBack: steps, isFloating: floating), .close)
            }
        }
    }

    // MARK: Position

    func testGeometryUpdateKeepsAFloatingPanelWhereItWasAndClampsIt() {
        let screens = Screens()
        let manager = makeManager(defaults: makeDefaults(), screens: screens)
        pinnedFloating(manager)
        let window = NotchPanelManager.windowFrame(around: manager.panelRect, topInset: manager.windowTopInset)
        manager.floatingWindowDidMove(to: window.offsetBy(dx: 300, dy: -200))
        let placed = manager.panelRect

        setGeometry(manager)
        XCTAssertEqual(manager.panelRect, placed, "a geometry update keeps it")

        setGeometry(manager, panelSize: CGSize(width: 600, height: 560))
        XCTAssertEqual(manager.panelRect.minX, placed.minX, accuracy: 0.5)
        XCTAssertEqual(manager.panelRect.maxY, placed.maxY, accuracy: 0.5, "a bigger panel grows down and right")

        screens.frames = [CGRect(x: 0, y: 0, width: 800, height: 600)]
        setGeometry(manager)
        assertHeaderReachable(manager.panelRect, on: screens.frames[0], "the display shrank")
    }

    func testTheSavedPositionIsReusedAtTheNextFloatAndClampedWhenItsScreenIsGone() {
        let defaults = makeDefaults()
        let screens = Screens()
        screens.frames = [CGRect(x: 0, y: 0, width: 1440, height: 875), CGRect(x: 1440, y: 0, width: 1920, height: 1055)]
        let first = makeManager(defaults: defaults, screens: screens)
        pinnedFloating(first)
        let window = NotchPanelManager.windowFrame(around: first.panelRect, topInset: first.windowTopInset)
        first.floatingWindowDidMove(to: window.offsetBy(dx: 1000, dy: -100))
        let saved = first.panelRect
        XCTAssertGreaterThan(saved.minX, 1440, "it was dragged onto the second display")

        let second = makeManager(defaults: defaults, screens: screens)
        pinnedFloating(second)
        XCTAssertEqual(second.panelRect, saved)

        screens.frames = [CGRect(x: 0, y: 0, width: 1440, height: 875)]
        let third = makeManager(defaults: defaults, screens: screens)
        pinnedFloating(third)
        assertHeaderReachable(third.panelRect, on: screens.frames[0], "the second display is unplugged")
    }

    func testAMoveIsClampedAndStoredInTheInjectedDefaultsOnly() {
        let defaults = makeDefaults()
        let manager = makeManager(defaults: defaults)
        pinnedFloating(manager)
        let off = CGRect(x: -900, y: 2000, width: 490, height: 458)
        let frame = manager.floatingWindowDidMove(to: off)
        XCTAssertEqual(manager.panelRect.minX, -290)
        XCTAssertEqual(manager.panelRect.maxY, 875)
        XCTAssertEqual(NotchPanelManager.panelRect(inWindow: frame, topInset: manager.windowTopInset), manager.panelRect)
        XCTAssertEqual(defaults.array(forKey: NotchPanelManager.floatingOriginKey) as? [Double], [-290, 875])
    }

    func testTheWindowInsetIsTheShadowRoomWhileFloatingAndThePillGapWhileDocked() {
        let manager = makeManager(defaults: makeDefaults())
        XCTAssertEqual(manager.windowTopInset, manager.pillTopOffset)
        pinnedFloating(manager)
        XCTAssertEqual(manager.windowTopInset, NotchPanelManager.floatingShadowInset)
    }

    // MARK: Clamping

    func testClampLetsAPanelHangOffAScreenButKeepsItsHeaderInReach() {
        let a = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let b = CGRect(x: 1000, y: 0, width: 1000, height: 800)
        func clamped(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            DisplayPolicy.clampedFloatingRect(CGRect(x: x, y: y, width: 400, height: 300), screens: [a, b]).origin
        }
        XCTAssertEqual(clamped(100, 200), CGPoint(x: 100, y: 200), "inside")
        XCTAssertEqual(clamped(900, 100), CGPoint(x: 900, y: 100), "across two displays")
        XCTAssertEqual(clamped(-150, -200), CGPoint(x: -150, y: -200), "partly off the left and bottom")
        XCTAssertEqual(clamped(100, 700), CGPoint(x: 100, y: 500), "never under the menu bar")
        XCTAssertEqual(clamped(5000, -900), CGPoint(x: 1800, y: -240), "past the right and bottom")
        XCTAssertEqual(clamped(-3000, 100), CGPoint(x: -200, y: 100), "nowhere near a screen: the nearest one")
        let alone = CGRect(x: -3000, y: 100, width: 400, height: 300)
        XCTAssertEqual(DisplayPolicy.clampedFloatingRect(alone, screens: []), alone)
    }

    private func assertHeaderReachable(_ panel: CGRect, on screen: CGRect, _ message: String) {
        let header = CGRect(x: panel.minX, y: panel.maxY - 60, width: panel.width, height: 60).intersection(screen)
        XCTAssertGreaterThanOrEqual(header.width, 200, message)
        XCTAssertEqual(header.height, 60, message)
    }
}
