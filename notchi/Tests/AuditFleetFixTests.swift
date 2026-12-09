import SwiftUI
import XCTest
@testable import notchi

@MainActor
final class AuditFleetFixTests: XCTestCase {
    func testSystemPanelBlocksOutsideCollapse() {
        XCTAssertFalse(NotchPanelManager.blocksOutsideCollapse(colorPanelVisible: false, hasModalWindow: false, hasFilePanelOrSheet: false))
        XCTAssertTrue(NotchPanelManager.blocksOutsideCollapse(colorPanelVisible: true, hasModalWindow: false, hasFilePanelOrSheet: false))
        XCTAssertTrue(NotchPanelManager.blocksOutsideCollapse(colorPanelVisible: false, hasModalWindow: true, hasFilePanelOrSheet: false))
        XCTAssertTrue(NotchPanelManager.blocksOutsideCollapse(colorPanelVisible: false, hasModalWindow: false, hasFilePanelOrSheet: true))
    }

    func testAgendaEarGrowsOnlyWhenLabelOverflows() {
        XCTAssertEqual(AgendaEar<EmptyView>.growth(labelWidth: 28, fitWidth: 30), 0)
        XCTAssertGreaterThan(AgendaEar<EmptyView>.growth(labelWidth: 34, fitWidth: 30), 4)
    }

    func testWaitingSheetRisesAboveItsSquareButIdleDoesNot() {
        XCTAssertGreaterThan(MascotView.overhang(kind: .claude, mood: .needsYou, size: 22), 10)
        XCTAssertEqual(MascotView.overhang(kind: .claude, mood: .idle, size: 22), 0)
        XCTAssertEqual(MascotView.overhang(kind: .ferris, mood: .needsYou, size: 22), 0)
    }
}
