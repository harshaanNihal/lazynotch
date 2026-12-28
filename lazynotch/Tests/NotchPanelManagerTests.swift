import AppKit
import XCTest
@testable import lazynotch

@MainActor
final class NotchPanelManagerTests: XCTestCase {
    private final class SessionCountBox {
        var value: Int

        init(_ value: Int) {
            self.value = value
        }
    }

    private final class MouseLocationBox {
        var value: CGPoint

        init(_ value: CGPoint) {
            self.value = value
        }
    }

    private final class RingVisibleBox {
        var value: Bool

        init(_ value: Bool) {
            self.value = value
        }
    }

    private final class HoverFeedbackBox {
        var count = 0
    }

    private final class PinFeedbackBox {
        var count = 0
    }

    private final class NotificationCountBox {
        var value = 0
    }

    private final class TextEditingBox {
        var value = false
    }

    private final class MouseButtonDownBox {
        var value = false
    }

    private var defaultsSuiteNames: [String] = []

    override func tearDown() {
        for suiteName in defaultsSuiteNames {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        defaultsSuiteNames.removeAll()
        super.tearDown()
    }

    func testHideSpriteWhenIdleOffKeepsNormalCollapsedWithNoSessions() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.notchRect.width, accuracy: 0.5)
    }

    func testHideSpriteWhenIdleOnWithNoSessionsEntersCompactIdle() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)

        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertEqual(manager.compactNotchRect.width, manager.notchSize.width + 16, accuracy: 0.5)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.compactNotchRect.width, accuracy: 0.5)
    }

    func testNoSessionsWithHiddenRingEntersCompactIdleDespiteSpriteWhenIdleOn() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let ringVisible = RingVisibleBox(false)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, ringVisible: ringVisible)

        configureGeometry(for: manager)

        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.compactNotchRect.width, accuracy: 0.5)
    }

    func testRingBecomingVisibleExitsCompactIdle() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let ringVisible = RingVisibleBox(false)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, ringVisible: ringVisible)

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)

        ringVisible.value = true
        manager.refreshIdleMode()

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.notchRect.width, accuracy: 0.5)
    }

    func testIdleNotchKeepsRingWhenOnlyANonLastUsedProviderHasUsage() async {
        let codex = CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: { .signedOut }, fetchAPIUsage: { _ in nil }, now: { Date() }
        ))
        codex.currentUsage = QuotaPeriod(utilization: 40, resetDate: nil)

        // Explicit inputs only: the live Claude accounts, Devin and Antigravity stores can hold real usage in the test host.
        let window = UsageWindow.tightest(
            UsageWindow.all(claude: [ClaudeUsageService()], codex: codex, devin: nil, antigravity: nil),
            preferring: .claude
        )
        XCTAssertEqual(window?.source, .codex)
        XCTAssertEqual(window?.percentage, 40)

        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let manager = makeManager(sessionCount: SessionCountBox(0), defaults: defaults, ringVisible: RingVisibleBox(window != nil))
        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, NotchPanelManager.CollapsedMode.normalCollapsed)
    }

    func testHiddenRingWithActiveSessionKeepsNormalCollapsed() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(1)
        let ringVisible = RingVisibleBox(false)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, ringVisible: ringVisible)

        configureGeometry(for: manager)

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
    }

    func testFirstSessionStartExitsCompactIdle() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)

        sessionCount.value = 1
        manager.refreshIdleMode()

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.notchRect.width, accuracy: 0.5)
    }

    func testLastSessionEndReturnsToCompactIdleWhenCollapsed() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(1)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)

        sessionCount.value = 0
        manager.refreshIdleMode()

        XCTAssertEqual(manager.collapsedMode, .compactIdle)
    }

    func testLastSessionEndWhileExpandedLeavesPanelOpenUntilCollapse() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(1)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        manager.expand()
        XCTAssertTrue(manager.isExpanded)

        sessionCount.value = 0
        manager.refreshIdleMode()

        XCTAssertTrue(manager.isExpanded)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)

        manager.collapse()

        XCTAssertFalse(manager.isExpanded)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
    }

    func testCompactHoverExpansionStartsImmediatelyAndReturnsAfterDelay() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExitDelay: .milliseconds(10)
        )

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertFalse(manager.isCollapsedHovered)

        manager.handleMouseLocationChanged(compactHoverPoint(for: manager))
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertTrue(manager.isCollapsedHovered)
        XCTAssertEqual(
            manager.activeCollapsedRect.width,
            manager.compactNotchRect.width + (NotchPanelManager.collapsedHoverHorizontalInset * 2),
            accuracy: 0.5
        )
        XCTAssertEqual(
            manager.activeCollapsedRect.height,
            manager.compactNotchRect.height + NotchPanelManager.collapsedHoverBottomInset,
            accuracy: 0.5
        )

        manager.handleMouseLocationChanged(outsideNotchPoint(for: manager))
        try? await Task.sleep(for: .milliseconds(30))

        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertFalse(manager.isCollapsedHovered)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.compactNotchRect.width, accuracy: 0.5)
        XCTAssertEqual(manager.activeCollapsedRect.height, manager.compactNotchRect.height, accuracy: 0.5)
    }

    func testMouseMovementOutsideCompactIdleDoesNotEnterHoverExpansion() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)

        manager.handleMouseLocationChanged(CGPoint(x: 0, y: 0))

        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertFalse(manager.isCollapsedHovered)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.compactNotchRect.width, accuracy: 0.5)
    }

    func testNormalCollapsedHoverExpansionStartsImmediatelyAndReturnsAfterDelay() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExitDelay: .milliseconds(10)
        )

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertFalse(manager.isCollapsedHovered)

        manager.handleMouseLocationChanged(CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertTrue(manager.isCollapsedHovered)
        XCTAssertEqual(
            manager.activeCollapsedRect.width,
            manager.notchRect.width + (NotchPanelManager.collapsedHoverHorizontalInset * 2),
            accuracy: 0.5
        )
        XCTAssertEqual(
            manager.activeCollapsedRect.height,
            manager.notchRect.height + NotchPanelManager.collapsedHoverBottomInset,
            accuracy: 0.5
        )

        manager.handleMouseLocationChanged(outsideNotchPoint(for: manager))
        try? await Task.sleep(for: .milliseconds(30))

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertFalse(manager.isCollapsedHovered)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.notchRect.width, accuracy: 0.5)
        XCTAssertEqual(manager.activeCollapsedRect.height, manager.notchRect.height, accuracy: 0.5)
    }

    func testDisablingHideSpriteWhenIdleFromCollapsedHoverReturnsToNormalCollapsed() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)
        mouseLocation.value = compactHoverPoint(for: manager)
        manager.handleMouseLocationChanged(mouseLocation.value)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertTrue(manager.isCollapsedHovered)

        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        manager.refreshIdleMode()

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertTrue(manager.isCollapsedHovered)
        XCTAssertEqual(
            manager.activeCollapsedRect.width,
            manager.notchRect.width + (NotchPanelManager.collapsedHoverHorizontalInset * 2),
            accuracy: 0.5
        )
        XCTAssertEqual(
            manager.activeCollapsedRect.height,
            manager.notchRect.height + NotchPanelManager.collapsedHoverBottomInset,
            accuracy: 0.5
        )
    }

    func testDisablingHideSpriteWhenIdleClearsHoverIfMouseAlreadyLeftNotch() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExitDelay: .zero,
            mouseLocation: mouseLocation
        )

        configureGeometry(for: manager)
        mouseLocation.value = compactHoverPoint(for: manager)
        manager.handleMouseLocationChanged(mouseLocation.value)
        XCTAssertTrue(manager.isCollapsedHovered)

        mouseLocation.value = outsideNotchPoint(for: manager)
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        manager.refreshIdleMode()

        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
        XCTAssertFalse(manager.isCollapsedHovered)
        XCTAssertEqual(manager.activeCollapsedRect.width, manager.notchRect.width, accuracy: 0.5)
    }

    func testExpandFromCompactHoverKeepsPanelOpenAndReturnsToCompactIdleOnCollapse() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        manager.handleMouseLocationChanged(compactHoverPoint(for: manager))
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertTrue(manager.isCollapsedHovered)

        manager.expand()

        XCTAssertTrue(manager.isExpanded)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertFalse(manager.isCollapsedHovered)

        manager.collapse()

        XCTAssertFalse(manager.isExpanded)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)
        XCTAssertFalse(manager.isCollapsedHovered)
    }

    func testCollapsedHoverEnterFeedbackFiresOnlyOnDistinctEntries() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let feedback = HoverFeedbackBox()
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExitDelay: .zero,
            hoverFeedback: feedback
        )

        configureGeometry(for: manager)

        let insidePoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        let deeperInsidePoint = CGPoint(x: manager.notchRect.midX + 10, y: manager.notchRect.midY)

        manager.handleMouseLocationChanged(insidePoint)
        manager.handleMouseLocationChanged(deeperInsidePoint)

        XCTAssertEqual(feedback.count, 1)

        manager.handleMouseLocationChanged(outsideNotchPoint(for: manager))
        manager.handleMouseLocationChanged(insidePoint)

        XCTAssertEqual(feedback.count, 2)
    }

    func testPinToggleFeedbackFiresForEachToggle() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let feedback = PinFeedbackBox()
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            pinFeedback: feedback
        )

        manager.togglePin()
        XCTAssertTrue(manager.isPinned)
        XCTAssertEqual(feedback.count, 1)

        manager.togglePin()
        XCTAssertFalse(manager.isPinned)
        XCTAssertEqual(feedback.count, 2)
    }

    func testHandleMouseDownUsesProvidedClickLocationToExpand() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(CGPoint(x: 0, y: 0))
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)

        manager.handleMouseDownForTesting(at: CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))

        XCTAssertTrue(manager.isExpanded)
    }

    func testHandleMouseDownUsesProvidedClickLocationToCollapse() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(CGPoint(x: 0, y: 0))
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)
        manager.expand()

        manager.handleMouseDownForTesting(
            at: CGPoint(x: manager.panelRect.maxX + 20, y: manager.panelRect.maxY + 20)
        )

        XCTAssertFalse(manager.isExpanded)
    }

    func testOpenFromEarClickOpensTheIslandInMusicModeAndIsIdempotent() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let manager = makeManager(sessionCount: SessionCountBox(0), defaults: defaults)
        configureGeometry(for: manager)

        manager.setClosedMode(.music)
        manager.openFromEarClick()
        let opened = manager.presentation
        XCTAssertEqual(opened, .island)

        manager.openFromEarClick()
        XCTAssertEqual(manager.presentation, opened)
    }

    func testOpenFromEarClickExpandsInSlotsMode() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let manager = makeManager(sessionCount: SessionCountBox(0), defaults: defaults)
        configureGeometry(for: manager)
        manager.openFromEarClick()
        XCTAssertTrue(manager.isExpanded)
    }

    func testCollapsedTrackingRectCoversHoverCompactAndHoveredRects() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)

        let expectedTrackingRect = CGRect(x: 92.5, y: -5, width: 289, height: 43)
        XCTAssertEqual(manager.collapsedTrackingRect, expectedTrackingRect)
        XCTAssertTrue(manager.collapsedTrackingRect.contains(manager.compactNotchRect))

        manager.handleMouseLocationChanged(CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))
        XCTAssertTrue(manager.isCollapsedHovered)
        XCTAssertTrue(manager.collapsedTrackingRect.contains(manager.activeCollapsedRect))
    }

    func testHandleCollapsedHoverExitedClearsHoverAfterDelay() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExitDelay: .milliseconds(10)
        )

        configureGeometry(for: manager)
        manager.handleMouseLocationChanged(CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))
        XCTAssertTrue(manager.isCollapsedHovered)

        manager.handleCollapsedHoverExited()
        try? await Task.sleep(for: .milliseconds(30))

        XCTAssertFalse(manager.isCollapsedHovered)
    }

    func testHideSpritePreferenceGateSkipsRedundantIdleRefresh() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.showSpriteWhenIdleKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        XCTAssertEqual(manager.collapsedMode, .compactIdle)

        sessionCount.value = 1
        manager.refreshIdleModeIfShowSpritePreferenceChanged()
        XCTAssertEqual(manager.collapsedMode, .compactIdle)

        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        manager.refreshIdleModeIfShowSpritePreferenceChanged()
        XCTAssertEqual(manager.collapsedMode, .normalCollapsed)
    }

    func testExpandOnHoverExpandsWhenCursorRestsOnNotch() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)
        let insidePoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = insidePoint

        manager.handleMouseLocationChanged(insidePoint)

        XCTAssertTrue(manager.isExpanded)
    }

    /// A notch at the top of the panel, as on screen, so the island's rect covers the notch row.
    private func configureTopNotchGeometry(for manager: NotchPanelManager) {
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 224, height: 38),
            notchRect: CGRect(x: 100, y: 412, width: 274, height: 38),
            panelRect: CGRect(x: 12, y: 0, width: 450, height: 450)
        )
    }

    func testHoverOverMusicOpensTheCompactPlayerEvenFromAnEar() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: SessionCountBox(1), defaults: defaults, mouseLocation: mouseLocation)
        configureTopNotchGeometry(for: manager)
        manager.setClosedMode(.music)

        // Beside the hardware notch, where the art sits: outside the zone that opens the full panel.
        let earPoint = CGPoint(x: manager.notchRect.minX + 4, y: manager.notchRect.midY)
        mouseLocation.value = earPoint
        manager.handleMouseLocationChanged(earPoint)

        XCTAssertEqual(manager.presentation, .island)
        XCTAssertTrue(manager.openedByHover)
    }

    func testHoverOutsideMusicStillOpensTheFullPanel() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: SessionCountBox(1), defaults: defaults, mouseLocation: mouseLocation)
        configureTopNotchGeometry(for: manager)
        manager.setClosedMode(.focus)

        let point = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = point
        manager.handleMouseLocationChanged(point)

        XCTAssertEqual(manager.presentation, .full)
    }

    func testAClickOnAHoveredPlayerKeepsItAndASecondClickOnTheNotchClosesIt() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: SessionCountBox(1), defaults: defaults, mouseLocation: mouseLocation)
        configureTopNotchGeometry(for: manager)
        manager.setClosedMode(.music)
        let notchPoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = notchPoint
        manager.handleMouseLocationChanged(notchPoint)
        XCTAssertEqual(manager.presentation, .island)

        manager.handleMouseDownForTesting(at: notchPoint)
        XCTAssertEqual(manager.presentation, .island)
        XCTAssertFalse(manager.openedByHover)

        manager.handleMouseDownForTesting(at: notchPoint)
        XCTAssertEqual(manager.presentation, .closed)

        // The pointer is still on the band: hover must not pop the player straight back.
        manager.handleMouseLocationChanged(CGPoint(x: notchPoint.x + 1, y: notchPoint.y))
        XCTAssertEqual(manager.presentation, .closed)

        // Once it has left and come back, hover works again.
        let away = outsideNotchPoint(for: manager)
        mouseLocation.value = away
        manager.handleMouseLocationChanged(away)
        mouseLocation.value = notchPoint
        manager.handleMouseLocationChanged(notchPoint)
        XCTAssertEqual(manager.presentation, .island)
    }

    func testAnEmptyEarGivesItsWidthBackUntilItHasSomethingToShow() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let manager = makeManager(sessionCount: SessionCountBox(1), defaults: defaults)
        configureGeometry(for: manager)
        let base = manager.activeCollapsedRect
        let shrink = manager.emptyEarShrink
        XCTAssertGreaterThan(shrink, 0)
        manager.setEmptyEars(left: false, right: true)
        XCTAssertEqual(manager.visibleCollapsedRect.minX, base.minX)
        XCTAssertEqual(manager.visibleCollapsedRect.maxX, base.maxX - shrink)
        // A label or readout on that side keeps it open; two empty ears leave the notch as it is.
        manager.setLabelGrowth(left: 0, right: 12)
        XCTAssertEqual(manager.earGrowthRight, 12)
        manager.setLabelGrowth(left: 0, right: 0)
        manager.setEmptyEars(left: true, right: true)
        XCTAssertEqual(manager.visibleCollapsedRect, base)
        manager.setEmptyEars(left: false, right: false)
        XCTAssertEqual(manager.visibleCollapsedRect, base)
    }

    func testHoverFollowsTheGrownEarsSoAReadoutCanBeReachedFor() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let manager = makeManager(sessionCount: SessionCountBox(1), defaults: defaults)
        configureGeometry(for: manager)

        let restingLeft = manager.collapsedTrackingRect.minX
        manager.setLabelGrowth(left: 30, right: 0)
        XCTAssertEqual(manager.collapsedTrackingRect.minX, restingLeft - 30)

        manager.handleMouseLocationChanged(CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))
        XCTAssertTrue(manager.isCollapsedHovered)

        manager.handleMouseLocationChanged(CGPoint(x: restingLeft - 10, y: manager.notchRect.midY))
        XCTAssertTrue(manager.isCollapsedHovered)

        manager.handleMouseLocationChanged(CGPoint(x: restingLeft - 60, y: manager.notchRect.midY))
        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertFalse(manager.isCollapsedHovered)
    }

    func testHoverClearsWhenTheGrowthShrinksUnderAStillPointer() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.showSpriteWhenIdleKey)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: SessionCountBox(1), defaults: defaults, mouseLocation: mouseLocation)
        configureGeometry(for: manager)

        let restingLeft = manager.collapsedTrackingRect.minX
        manager.setLabelGrowth(left: 30, right: 0)
        manager.handleMouseLocationChanged(CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))
        XCTAssertTrue(manager.isCollapsedHovered)

        let pointer = CGPoint(x: restingLeft - 10, y: manager.notchRect.midY)
        mouseLocation.value = pointer
        manager.handleMouseLocationChanged(pointer)
        XCTAssertTrue(manager.isCollapsedHovered)

        manager.setLabelGrowth(left: 0, right: 0)
        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertFalse(manager.isCollapsedHovered)
    }

    func testHoveringAnEarDoesNotExpandButMovingToTheMiddleDoes() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(1)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)
        // The ear holding the usage ring sits outside the hardware notch's width.
        let earPoint = CGPoint(x: manager.notchRect.maxX - 4, y: manager.notchRect.midY)
        XCTAssertGreaterThan(abs(earPoint.x - manager.notchRect.midX), manager.notchSize.width / 2)
        mouseLocation.value = earPoint
        manager.handleMouseLocationChanged(earPoint)
        XCTAssertTrue(manager.isCollapsedHovered)
        XCTAssertFalse(manager.isExpanded)

        let middle = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = middle
        manager.handleMouseLocationChanged(middle)
        XCTAssertTrue(manager.isExpanded)
    }

    func testExpandOnHoverDoesNotExpandWhenSettingOff() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)
        let insidePoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = insidePoint

        manager.handleMouseLocationChanged(insidePoint)

        XCTAssertFalse(manager.isExpanded)
        XCTAssertTrue(manager.isCollapsedHovered)
    }

    func testExpandOnHoverCancelsWhenCursorLeavesBeforeDwellElapses() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExitDelay: .zero,
            hoverExpandDelay: .milliseconds(20),
            mouseLocation: mouseLocation
        )

        configureGeometry(for: manager)
        let insidePoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = insidePoint
        manager.handleMouseLocationChanged(insidePoint)
        XCTAssertFalse(manager.isExpanded)

        mouseLocation.value = outsideNotchPoint(for: manager)
        manager.handleMouseLocationChanged(outsideNotchPoint(for: manager))
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertFalse(manager.isExpanded)
    }

    func testExpandOnHoverExpandsAfterNonzeroDwellDelay() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExpandDelay: .milliseconds(10),
            mouseLocation: mouseLocation
        )

        configureGeometry(for: manager)
        let insidePoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = insidePoint
        manager.handleMouseLocationChanged(insidePoint)
        XCTAssertFalse(manager.isExpanded)

        let expanded = await waitUntil { manager.isExpanded }
        XCTAssertTrue(expanded)
    }

    func testExpandOnHoverAbortsWhenCursorAlreadyLeftAtFireTime() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, mouseLocation: mouseLocation)

        configureGeometry(for: manager)
        mouseLocation.value = outsideNotchPoint(for: manager)

        manager.handleMouseLocationChanged(CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY))

        XCTAssertFalse(manager.isExpanded)
        XCTAssertTrue(manager.isCollapsedHovered)
    }

    func testDisablingSettingDuringDwellPreventsExpand() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseLocation = MouseLocationBox(.zero)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverExpandDelay: .milliseconds(20),
            mouseLocation: mouseLocation
        )

        configureGeometry(for: manager)
        let insidePoint = CGPoint(x: manager.notchRect.midX, y: manager.notchRect.midY)
        mouseLocation.value = insidePoint
        manager.handleMouseLocationChanged(insidePoint)
        XCTAssertFalse(manager.isExpanded)

        defaults.set(false, forKey: AppSettings.expandOnHoverKey)
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertFalse(manager.isExpanded)
    }

    func testDisablingSettingDuringGracePreventsCollapse() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverCollapseDelay: .milliseconds(20)
        )

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()
        manager.handleExpandedPanelHoverExited()

        defaults.set(false, forKey: AppSettings.expandOnHoverKey)
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertTrue(manager.isExpanded)
    }

    func testExpandedPanelHoverExitCollapsesAfterGrace() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()

        manager.handleExpandedPanelHoverExited()

        XCTAssertFalse(manager.isExpanded)
    }

    func testExpandedPanelHoverExitWithoutPriorEntryDoesNotCollapse() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        manager.expand()

        manager.handleExpandedPanelHoverExited()

        XCTAssertTrue(manager.isExpanded)
    }

    func testExpandedPanelHoverExitDoesNotCollapseWhenSettingOff() async {
        let defaults = makeDefaults()
        defaults.set(false, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()

        manager.handleExpandedPanelHoverExited()

        XCTAssertTrue(manager.isExpanded)
    }

    func testPinBlocksHoverCollapse() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults)

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()
        manager.togglePin()

        manager.handleExpandedPanelHoverExited()

        XCTAssertTrue(manager.isExpanded)
    }

    func testReEnterCancelsPendingHoverCollapse() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverCollapseDelay: .milliseconds(20)
        )

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()

        manager.handleExpandedPanelHoverExited()
        manager.handleExpandedPanelHoverEntered()
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertTrue(manager.isExpanded)
    }

    func testTextEditingBlocksHoverCollapse() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            isTextEditingActive: { true }
        )

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()

        manager.handleExpandedPanelHoverExited()

        XCTAssertTrue(manager.isExpanded)
    }

    func testHoverCollapseResumesAfterTextEditingEnds() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let editing = TextEditingBox()
        editing.value = true
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverCollapseDelay: .milliseconds(10),
            isTextEditingActive: { editing.value }
        )

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()
        manager.handleExpandedPanelHoverExited()

        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertTrue(manager.isExpanded)

        editing.value = false
        let collapsed = await waitUntil { !manager.isExpanded }
        XCTAssertTrue(collapsed)
    }

    func testMouseButtonDownBlocksHoverCollapseAndResumesOnRelease() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.expandOnHoverKey)
        let sessionCount = SessionCountBox(0)
        let mouseDown = MouseButtonDownBox()
        mouseDown.value = true
        let manager = makeManager(
            sessionCount: sessionCount,
            defaults: defaults,
            hoverCollapseDelay: .milliseconds(10),
            isMouseButtonDown: { mouseDown.value }
        )

        configureGeometry(for: manager)
        manager.expand()
        manager.handleExpandedPanelHoverEntered()
        manager.handleExpandedPanelHoverExited()

        try? await Task.sleep(for: .milliseconds(40))
        XCTAssertTrue(manager.isExpanded)

        mouseDown.value = false
        let collapsed = await waitUntil { !manager.isExpanded }
        XCTAssertTrue(collapsed)
    }

    func testExpandAndCollapsePostExpansionChangeNotification() async {
        let defaults = makeDefaults()
        let sessionCount = SessionCountBox(0)
        let center = NotificationCenter()
        let received = NotificationCountBox()
        let token = center.addObserver(
            forName: .lazyNotchPanelExpansionDidChange,
            object: nil,
            queue: nil
        ) { _ in
            received.value += 1
        }
        defer { center.removeObserver(token) }
        let manager = makeManager(sessionCount: sessionCount, defaults: defaults, notificationCenter: center)

        configureGeometry(for: manager)
        manager.expand()
        manager.collapse()

        XCTAssertEqual(received.value, 2)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "NotchPanelManagerTests-\(UUID().uuidString)"
        defaultsSuiteNames.append(suiteName)
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }

    private func configureGeometry(for manager: NotchPanelManager) {
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 224, height: 38),
            notchRect: CGRect(x: 100, y: 0, width: 274, height: 38),
            panelRect: CGRect(x: 40, y: 0, width: 450, height: 450)
        )
    }

    private func compactHoverPoint(for manager: NotchPanelManager) -> CGPoint {
        CGPoint(x: manager.compactNotchRect.midX, y: manager.compactNotchRect.midY)
    }

    /// Polls `condition` on the main actor until it holds or `timeout` elapses.
    private func waitUntil(timeout: TimeInterval = 5, condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return condition()
    }

    private func outsideNotchPoint(for manager: NotchPanelManager) -> CGPoint {
        CGPoint(x: manager.notchRect.maxX + 20, y: manager.notchRect.maxY + 20)
    }

    func testLeavingFullscreenReplaysOnce() async {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.hideInFullscreenKey)
        final class Flag: @unchecked Sendable { var fullscreen = true }
        let flag = Flag()
        let manager = NotchPanelManager(
            notificationCenter: NotificationCenter(),
            userDefaults: defaults,
            frontmostIsSelfProvider: { false },
            fullscreenWindowDetector: { _ in flag.fullscreen },
            startEventMonitors: false,
            observeExternalState: false
        )
        var cleared = 0
        manager.onFullscreenCleared = { cleared += 1 }

        XCTAssertTrue(manager.isHiddenForFullscreen)
        manager.refreshFullscreenState()
        XCTAssertEqual(cleared, 0)

        flag.fullscreen = false
        manager.refreshFullscreenState()
        XCTAssertEqual(cleared, 1)
        manager.refreshFullscreenState()
        XCTAssertEqual(cleared, 1)
    }

    func testVideoSwitchHidesOnlyWhileAFullscreenVideoPlays() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.hideDuringFullscreenVideoKey)
        final class State: @unchecked Sendable { var fullscreen = true, video = false }
        let state = State()
        let manager = NotchPanelManager(
            notificationCenter: NotificationCenter(),
            userDefaults: defaults,
            frontmostIsSelfProvider: { false },
            fullscreenWindowDetector: { _ in state.fullscreen },
            fullscreenVideoDetector: { _ in state.video },
            startEventMonitors: false,
            observeExternalState: false
        )
        var cleared = 0
        manager.onFullscreenCleared = { cleared += 1 }
        XCTAssertFalse(manager.isHiddenForFullscreen)

        state.video = true
        manager.refreshFullscreenState()
        XCTAssertTrue(manager.isHiddenForFullscreen)

        state.video = false
        manager.refreshFullscreenState()
        XCTAssertFalse(manager.isHiddenForFullscreen)
        XCTAssertEqual(cleared, 1)

        state.video = true
        state.fullscreen = false
        manager.refreshFullscreenState()
        XCTAssertFalse(manager.isHiddenForFullscreen)

        state.fullscreen = true
        manager.refreshFullscreenState()
        defaults.set(false, forKey: AppSettings.hideDuringFullscreenVideoKey)
        manager.refreshHideInFullscreenIfPreferenceChanged()
        XCTAssertFalse(manager.isHiddenForFullscreen)
    }

    private func makeManager(
        sessionCount: SessionCountBox,
        defaults: UserDefaults,
        hoverExitDelay: Duration = .milliseconds(10),
        hoverExpandDelay: Duration = .zero,
        hoverCollapseDelay: Duration = .zero,
        notificationCenter: NotificationCenter = NotificationCenter(),
        mouseLocation: MouseLocationBox? = nil,
        ringVisible: RingVisibleBox? = nil,
        hoverFeedback: HoverFeedbackBox? = nil,
        pinFeedback: PinFeedbackBox? = nil,
        isTextEditingActive: @escaping @MainActor () -> Bool = { false },
        isMouseButtonDown: @escaping @MainActor () -> Bool = { false }
    ) -> NotchPanelManager {
        NotchPanelManager(
            notificationCenter: notificationCenter,
            userDefaults: defaults,
            hoverExitDelay: hoverExitDelay,
            hoverExpandDelay: hoverExpandDelay,
            hoverCollapseDelay: hoverCollapseDelay,
            activeSessionCountProvider: { sessionCount.value },
            collapsedRingVisibleProvider: { ringVisible?.value ?? true },
            mouseLocationProvider: { mouseLocation?.value ?? .zero },
            isTextEditingActive: isTextEditingActive,
            isMouseButtonDown: isMouseButtonDown,
            collapsedHoverEnterFeedback: {
                hoverFeedback?.count += 1
            },
            pinToggleFeedback: {
                pinFeedback?.count += 1
            },
            startEventMonitors: false,
            observeExternalState: false
        )
    }
}
