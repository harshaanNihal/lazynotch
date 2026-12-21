import XCTest
@testable import lazynotch

@MainActor
final class IslandPlayerTests: XCTestCase {
    func testClickOpensIslandOnlyForMusic() {
        XCTAssertEqual(PanelPresentation.forClick(mode: .music), .island)
        for mode in [ClosedNotchMode.focus, .needsYou, .slots] {
            XCTAssertEqual(PanelPresentation.forClick(mode: mode), .full)
        }
    }

    func testNeedsYouCollapsesIslandOnly() {
        XCTAssertEqual(PanelPresentation.island.afterNeedsYou(true), .closed)
        XCTAssertEqual(PanelPresentation.island.afterNeedsYou(false), .island)
        XCTAssertEqual(PanelPresentation.full.afterNeedsYou(true), .full)
        XCTAssertEqual(PanelPresentation.closed.afterNeedsYou(true), .closed)
    }

    func testManagerIslandLifecycle() {
        let manager = NotchPanelManager.shared
        manager.collapse()
        manager.setClosedMode(.music)
        manager.showIsland(reason: .automatic)
        XCTAssertEqual(manager.presentation, .island)
        XCTAssertFalse(manager.isExpanded)
        manager.applyNeedsYou(true)
        XCTAssertEqual(manager.presentation, .closed)
        manager.setClosedMode(.slots)
        manager.showIsland(reason: .automatic)
        manager.expand()
        XCTAssertEqual(manager.presentation, .full)
        manager.collapse()
        XCTAssertEqual(manager.presentation, .closed)
    }

    private func makeIslandManager(mouse: @escaping @MainActor () -> CGPoint) -> NotchPanelManager {
        let manager = NotchPanelManager(
            notificationCenter: NotificationCenter(),
            workspaceNotificationCenter: NotificationCenter(),
            userDefaults: UserDefaults(suiteName: "IslandPlayerTests-\(UUID().uuidString)")!,
            islandExitDelay: .milliseconds(20),
            activeSessionCountProvider: { 0 },
            collapsedRingVisibleProvider: { false },
            mouseLocationProvider: mouse,
            startEventMonitors: false,
            observeExternalState: false
        )
        manager.setGeometryForTesting(
            notchSize: CGSize(width: 224, height: 38),
            notchRect: CGRect(x: 100, y: 900, width: 274, height: 38),
            panelRect: CGRect(x: 40, y: 488, width: 450, height: 450)
        )
        return manager
    }

    func testIslandClosesAfterGraceWhenPointerIsOutside() async throws {
        let manager = makeIslandManager { CGPoint(x: -500, y: -500) }
        manager.showIsland(reason: .automatic)
        XCTAssertTrue(manager.isIsland)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(manager.presentation, .closed)
    }

    func testIslandStaysOpenWhilePointerInsideOrPinned() async throws {
        var mouse = CGPoint.zero
        let manager = makeIslandManager { mouse }
        mouse = CGPoint(x: manager.islandRect.midX, y: manager.islandRect.midY)
        manager.showIsland(reason: .automatic)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(manager.isIsland)

        // Pointer leaves (tracking-area exit), but the island is pinned.
        manager.togglePin()
        mouse = CGPoint(x: -500, y: -500)
        manager.scheduleIslandExitIfOutside()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(manager.isIsland)

        // Unpinning with the pointer away closes it.
        manager.togglePin()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(manager.presentation, .closed)
    }

    func testIslandExitEventClosesAndReenterCancels() async throws {
        var mouse = CGPoint.zero
        let manager = makeIslandManager { mouse }
        mouse = CGPoint(x: manager.islandRect.midX, y: manager.islandRect.midY)
        manager.showIsland(reason: .automatic)

        mouse = CGPoint(x: -500, y: -500)
        manager.scheduleIslandExitIfOutside()
        manager.handleIslandHoverEntered()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertTrue(manager.isIsland, "re-entering cancels the pending close")

        manager.scheduleIslandExitIfOutside()
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(manager.presentation, .closed)
    }
}
