import AppKit
import CoreGraphics
import XCTest
@testable import lazynotch

final class DisplayPolicyTests: XCTestCase {
    private var defaultsSuiteNames: [String] = []

    override func tearDown() {
        for suiteName in defaultsSuiteNames {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        defaultsSuiteNames.removeAll()
        super.tearDown()
    }

    // MARK: - Follow Active Display Hysteresis

    func testHysteresisDoesNotMoveBeforeThreshold() {
        let since = Date(timeIntervalSinceReferenceDate: 100)
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: "screen-b",
                pointerScreenSince: since,
                now: since.addingTimeInterval(0.0),
                isExpanded: false,
                isPinned: false
            ),
            "screen-a"
        )
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: "screen-b",
                pointerScreenSince: since,
                now: since.addingTimeInterval(1.49),
                isExpanded: false,
                isPinned: false
            ),
            "screen-a"
        )
    }

    func testHysteresisMovesAtAndAfterThreshold() {
        let since = Date(timeIntervalSinceReferenceDate: 100)
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: "screen-b",
                pointerScreenSince: since,
                now: since.addingTimeInterval(1.5),
                isExpanded: false,
                isPinned: false
            ),
            "screen-b"
        )
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: "screen-b",
                pointerScreenSince: since,
                now: since.addingTimeInterval(2.5),
                isExpanded: false,
                isPinned: false
            ),
            "screen-b"
        )
    }

    func testHysteresisNeverMovesWhileExpandedOrPinned() {
        let since = Date(timeIntervalSinceReferenceDate: 100)
        let later = since.addingTimeInterval(10)

        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: "screen-b",
                pointerScreenSince: since,
                now: later,
                isExpanded: true,
                isPinned: false
            ),
            "screen-a"
        )
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: "screen-b",
                pointerScreenSince: since,
                now: later,
                isExpanded: false,
                isPinned: true
            ),
            "screen-a"
        )
    }

    func testHysteresisHandlesNilCurrentOrPointerScreen() {
        let now = Date(timeIntervalSinceReferenceDate: 100)
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: nil,
                pointerScreen: "screen-b",
                pointerScreenSince: nil,
                now: now,
                isExpanded: false,
                isPinned: false
            ),
            "screen-b"
        )
        XCTAssertEqual(
            DisplayPolicy.nextScreenID(
                current: "screen-a",
                pointerScreen: nil,
                pointerScreenSince: nil,
                now: now,
                isExpanded: false,
                isPinned: false
            ),
            "screen-a"
        )
    }

    // MARK: - Pill Mode

    func testUsesPillIsFalseWheneverScreenHasNotch() {
        XCTAssertFalse(DisplayPolicy.usesPill(hasNotch: true, setting: false))
        XCTAssertFalse(DisplayPolicy.usesPill(hasNotch: true, setting: true))
        XCTAssertFalse(DisplayPolicy.usesPill(hasNotch: false, setting: false))
        XCTAssertTrue(DisplayPolicy.usesPill(hasNotch: false, setting: true))
    }

    func testPillFrameCentersHorizontallyAndPositionsFourPointsBelowMenuBar() {
        let screenFrame = CGRect(x: 1920, y: 0, width: 2560, height: 1440)
        let visibleFrame = CGRect(x: 1920, y: 0, width: 2560, height: 1415)
        let size = CGSize(width: 260, height: 25)

        let frame = DisplayPolicy.pillFrame(screenFrame: screenFrame, visibleFrame: visibleFrame, size: size)

        XCTAssertEqual(frame.size, size)
        XCTAssertEqual(frame.midX, screenFrame.midX, accuracy: 0.001)
        XCTAssertEqual(frame.maxY, visibleFrame.maxY - 4, accuracy: 0.001)
        XCTAssertEqual(frame.minY, visibleFrame.maxY - 4 - size.height, accuracy: 0.001)

        let offset = DisplayPolicy.pillTopOffset(screenFrame: screenFrame, visibleFrame: visibleFrame)
        XCTAssertEqual(offset, 29, accuracy: 0.001)
        XCTAssertEqual(screenFrame.maxY - offset, frame.maxY, accuracy: 0.001)
    }

    // MARK: - Fullscreen

    func testOnlyAFullscreenSpaceOnTheNotchDisplayCounts() {
        func display(_ id: String, _ type: Int) -> [String: Any] { ["Display Identifier": id, "Current Space": ["type": type]] }

        XCTAssertTrue(DisplayPolicy.showsFullscreenSpace([display("A", 4)], displayUUID: "A"))
        XCTAssertFalse(DisplayPolicy.showsFullscreenSpace([display("A", 0)], displayUUID: "A"))
        XCTAssertFalse(DisplayPolicy.showsFullscreenSpace([display("A", 0), display("B", 4)], displayUUID: "A"))
        XCTAssertTrue(DisplayPolicy.showsFullscreenSpace([display("Main", 4)], displayUUID: "A"))
        XCTAssertFalse(DisplayPolicy.showsFullscreenSpace([], displayUUID: "A"))
    }

    /// Measured on a 14-inch MacBook Pro: the fullscreen window sits below the notch and the app owns the top strip.
    func testFullscreenBelowTheNotchCountsButAZoomedWindowDoesNot() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        func window(_ layer: Int, _ rect: CGRect, pid: pid_t = 200) -> [String: Any] {
            [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowLayer as String: NSNumber(value: layer),
             kCGWindowBounds as String: CGRectCreateDictionaryRepresentation(rect) as NSDictionary]
        }
        let content = window(0, CGRect(x: 0, y: 33, width: 1512, height: 949))
        let strip = window(26, CGRect(x: 0, y: 0, width: 1512, height: 33))
        func fullscreen(_ windows: [[String: Any]]) -> Bool {
            DisplayPolicy.containsFullscreenWindow(in: windows, screenBounds: screen, frontmostPID: 200, selfPID: 100)
        }
        XCTAssertTrue(fullscreen([strip, content]))
        // Zoomed: the same content area, but the strip above is the system menu bar, not the app's.
        XCTAssertFalse(fullscreen([window(25, CGRect(x: 0, y: 0, width: 1512, height: 32), pid: 1), content]))
        XCTAssertFalse(fullscreen([content]))
        // A strip that stops short of the content leaves the menu bar showing.
        XCTAssertFalse(fullscreen([window(26, CGRect(x: 0, y: 0, width: 1512, height: 20)), content]))
        // A window that doesn't reach the bottom (the Dock is showing) isn't fullscreen.
        XCTAssertFalse(fullscreen([strip, window(0, CGRect(x: 0, y: 33, width: 1512, height: 900))]))
        // Zoomed Chrome or Electron app: its own invisible strip over the top, but the system menu bar is on screen.
        let menuBar = window(Int(CGWindowLevelForKey(.mainMenuWindow)), CGRect(x: 0, y: 0, width: 1512, height: 33), pid: 1)
        XCTAssertFalse(fullscreen([menuBar, strip, content]))
    }

    func testContainsFullscreenWindowMatchesOnlyLayerZeroOfFrontmostNonSelfApp() {
        let screenBounds = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let fullBoundsDict = CGRectCreateDictionaryRepresentation(screenBounds) as NSDictionary
        let partialBoundsDict = CGRectCreateDictionaryRepresentation(CGRect(x: 0, y: 25, width: 1512, height: 957)) as NSDictionary

        let selfPID: pid_t = 100
        let frontmostPID: pid_t = 200
        let backgroundPID: pid_t = 300

        // Layer != 0 and non-frontmost and partial bounds should not trigger
        let nonMatching: [[String: Any]] = [
            [
                kCGWindowOwnerPID as String: NSNumber(value: frontmostPID),
                kCGWindowLayer as String: NSNumber(value: 1),
                kCGWindowBounds as String: fullBoundsDict,
            ],
            [
                kCGWindowOwnerPID as String: NSNumber(value: backgroundPID),
                kCGWindowLayer as String: NSNumber(value: 0),
                kCGWindowBounds as String: fullBoundsDict,
            ],
            [
                kCGWindowOwnerPID as String: NSNumber(value: frontmostPID),
                kCGWindowLayer as String: NSNumber(value: 0),
                kCGWindowBounds as String: partialBoundsDict,
            ],
        ]
        XCTAssertFalse(
            DisplayPolicy.containsFullscreenWindow(
                in: nonMatching,
                screenBounds: screenBounds,
                frontmostPID: frontmostPID,
                selfPID: selfPID
            )
        )

        let matching: [[String: Any]] = nonMatching + [
            [
                kCGWindowOwnerPID as String: NSNumber(value: frontmostPID),
                kCGWindowLayer as String: NSNumber(value: 0),
                kCGWindowBounds as String: fullBoundsDict,
            ],
        ]
        XCTAssertTrue(
            DisplayPolicy.containsFullscreenWindow(
                in: matching,
                screenBounds: screenBounds,
                frontmostPID: frontmostPID,
                selfPID: selfPID
            )
        )
        XCTAssertFalse(
            DisplayPolicy.containsFullscreenWindow(
                in: matching,
                screenBounds: screenBounds,
                frontmostPID: selfPID,
                selfPID: selfPID
            )
        )
    }

    // MARK: - Defaults & Panel Manager Integration

    @MainActor
    func testAppSettingsRegistersDisplayDefaultsAsFalse() {
        let defaults = makeDefaults()
        AppSettings.registerDefaults(in: defaults)

        XCTAssertFalse(AppSettings.usePillOnNotchlessScreens(in: defaults))
        XCTAssertFalse(AppSettings.hideInFullscreen(in: defaults))
        XCTAssertFalse(AppSettings.hideDuringFullscreenVideo(in: defaults))
    }

    func testOnlyAnAppFillingTheScreenAndKeepingItAwakePlaysVideo() {
        let screen = CGRect(x: 0, y: 0, width: 1512, height: 982)
        func window(_ pid: pid_t, layer: Int = 0, _ rect: CGRect) -> [String: Any] {
            [kCGWindowOwnerPID as String: NSNumber(value: pid), kCGWindowLayer as String: NSNumber(value: layer),
             kCGWindowBounds as String: rect.dictionaryRepresentation]
        }
        let filling = CGRect(x: 0, y: 33, width: 1512, height: 949)
        func plays(_ windows: [[String: Any]], awake: Set<pid_t>) -> Bool {
            DisplayPolicy.fillsScreen(in: windows, screenBounds: screen, keepingDisplayAwake: awake)
        }
        XCTAssertTrue(plays([window(7, filling)], awake: [7]))
        XCTAssertFalse(plays([window(7, filling)], awake: []))
        XCTAssertFalse(plays([window(7, filling)], awake: [8]))
        XCTAssertFalse(plays([window(7, filling), window(8, CGRect(x: 0, y: 0, width: 400, height: 300))], awake: [8]))
        XCTAssertFalse(plays([window(8, layer: 25, filling)], awake: [8]))
        XCTAssertFalse(plays([window(7, filling.offsetBy(dx: 1512, dy: 0))], awake: [7]))
    }

    @MainActor
    func testHiddenNotchReturnsZeroHitRectAndIgnoresMouseDown() {
        let defaults = makeDefaults()
        defaults.set(true, forKey: AppSettings.hideInFullscreenKey)

        var hasFullscreen = true

        let manager = NotchPanelManager(
            notificationCenter: NotificationCenter(),
            workspaceNotificationCenter: NotificationCenter(),
            userDefaults: defaults,
            activeSessionCountProvider: { 1 },
            collapsedRingVisibleProvider: { true },
            frontmostIsSelfProvider: { false },
            fullscreenWindowDetector: { _ in hasFullscreen },
            startEventMonitors: false,
            observeExternalState: false
        )
        let notchRect = CGRect(x: 100, y: 900, width: 274, height: 38)
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 224, height: 38),
            notchRect: notchRect,
            panelRect: CGRect(x: 40, y: 488, width: 450, height: 450)
        )

        XCTAssertTrue(manager.isHiddenForFullscreen)
        XCTAssertEqual(manager.activeCollapsedRect, .zero)
        // The hover tracking rect stays put while hidden so the area survives a rebuild during fullscreen.
        XCTAssertFalse(manager.collapsedTrackingRect.isEmpty)
        let trackingRectWhileHidden = manager.collapsedTrackingRect

        manager.handleMouseDownForTesting(at: CGPoint(x: notchRect.midX, y: notchRect.midY))
        XCTAssertFalse(manager.isExpanded)

        // When fullscreen exits, the notch comes back and reacts to clicks.
        hasFullscreen = false
        manager.refreshFullscreenState()
        XCTAssertFalse(manager.isHiddenForFullscreen)
        XCTAssertEqual(manager.activeCollapsedRect, notchRect)
        XCTAssertEqual(manager.collapsedTrackingRect, trackingRectWhileHidden)
        manager.handleMouseDownForTesting(at: CGPoint(x: notchRect.midX, y: notchRect.midY))
        XCTAssertTrue(manager.isExpanded)
    }

    private func makeDefaults() -> UserDefaults {
        let suiteName = "DisplayPolicyTests-\(UUID().uuidString)"
        defaultsSuiteNames.append(suiteName)
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}
