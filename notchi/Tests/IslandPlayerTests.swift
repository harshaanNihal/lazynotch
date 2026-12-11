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
