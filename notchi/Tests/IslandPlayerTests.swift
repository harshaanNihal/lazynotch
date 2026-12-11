import XCTest
@testable import notchi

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

    func testClockFormatting() {
        XCTAssertEqual(IslandPlayerLayout.clock(65), "1:05")
        XCTAssertEqual(IslandPlayerLayout.clock(3723), "1:02:03")
        XCTAssertEqual(IslandPlayerLayout.clock(-4), "0:00")
        XCTAssertEqual(IslandPlayerLayout.clock(nil), "--:--")
        XCTAssertEqual(IslandPlayerLayout.remaining(elapsed: 50, duration: 200), "-2:30")
        XCTAssertEqual(IslandPlayerLayout.remaining(elapsed: nil, duration: 200), "--:--")
        XCTAssertEqual(IslandPlayerLayout.remaining(elapsed: 10, duration: 0), "--:--")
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
}
