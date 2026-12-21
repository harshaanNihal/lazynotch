import AppKit
import XCTest
@testable import notchi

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
        XCTAssertTrue(screens.frames[0].contains(manager.panelRect), "the display shrank")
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
        XCTAssertTrue(screens.frames[0].contains(third.panelRect), "the second display is unplugged")
    }

    func testAMoveIsClampedAndStoredInTheInjectedDefaultsOnly() {
        let defaults = makeDefaults()
        let manager = makeManager(defaults: defaults)
        pinnedFloating(manager)
        let off = CGRect(x: -900, y: 2000, width: 490, height: 458)
        let frame = manager.floatingWindowDidMove(to: off)
        XCTAssertEqual(manager.panelRect.minX, 0)
        XCTAssertEqual(manager.panelRect.maxY, 875)
        XCTAssertEqual(NotchPanelManager.panelRect(inWindow: frame, topInset: manager.windowTopInset), manager.panelRect)
        XCTAssertEqual(defaults.array(forKey: NotchPanelManager.floatingOriginKey) as? [Double], [0, 875])
    }

    func testTheWindowInsetIsTheShadowRoomWhileFloatingAndThePillGapWhileDocked() {
        let manager = makeManager(defaults: makeDefaults())
        XCTAssertEqual(manager.windowTopInset, manager.pillTopOffset)
        pinnedFloating(manager)
        XCTAssertEqual(manager.windowTopInset, NotchPanelManager.floatingShadowInset)
    }

    // MARK: Clamping

    func testClampKeepsTheWholePanelOnTheScreenItOverlapsMost() {
        let a = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let b = CGRect(x: 1000, y: 0, width: 1000, height: 800)
        let size = CGSize(width: 400, height: 300)
        let inside = CGRect(x: 100, y: 200, width: 400, height: 300)
        XCTAssertEqual(DisplayPolicy.clampedFloatingRect(inside, screens: [a, b]), inside)
        // Straddling, mostly on b: pulled fully onto b.
        let straddle = DisplayPolicy.clampedFloatingRect(CGRect(x: 900, y: 100, width: 400, height: 300), screens: [a, b])
        XCTAssertEqual(straddle.minX, 1000)
        // Past every edge.
        XCTAssertEqual(DisplayPolicy.clampedFloatingRect(CGRect(x: 5000, y: -900, width: 400, height: 300), screens: [a, b]),
                       CGRect(x: 1600, y: 0, width: 400, height: 300))
        // Nowhere near a screen: the nearest one.
        let lost = DisplayPolicy.clampedFloatingRect(CGRect(origin: CGPoint(x: -3000, y: 100), size: size), screens: [a, b])
        XCTAssertEqual(lost.minX, 0)
        XCTAssertEqual(DisplayPolicy.clampedFloatingRect(inside, screens: []), inside)
    }

    func testClampPinsAPanelBiggerThanTheScreenToItsTopLeft() {
        let tiny = CGRect(x: 0, y: 0, width: 300, height: 200)
        let clamped = DisplayPolicy.clampedFloatingRect(CGRect(x: 50, y: -100, width: 400, height: 300), screens: [tiny])
        XCTAssertEqual(clamped.minX, 0)
        XCTAssertEqual(clamped.maxY, 200)
    }
}
