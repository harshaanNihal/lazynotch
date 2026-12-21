import SwiftUI
import XCTest
@testable import lazynotch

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

    func testPermissionOptionsStackWhenThreeOptionsOrDescriptionsExist() {
        let twoPlain: [(label: String, description: String?)] = [
            ("Yes", nil),
            ("No", nil),
        ]
        XCTAssertTrue(QuestionPromptView.usesHorizontalOptionsLayout(isPermissionRequest: true, options: twoPlain))
        XCTAssertFalse(QuestionPromptView.usesHorizontalOptionsLayout(isPermissionRequest: false, options: twoPlain))

        let threeWithRule: [(label: String, description: String?)] = [
            ("Yes", nil),
            ("Yes, and don't ask again", "Allows Bash(npm test:*) in this project, for you only"),
            ("No", nil),
        ]
        XCTAssertFalse(QuestionPromptView.usesHorizontalOptionsLayout(isPermissionRequest: true, options: threeWithRule))
    }

    func testFlockCreatureAccessibilityLabelIncludesDurationForHookedSession() {
        let member = FlockMember(
            id: "claude:1",
            title: "web-app",
            mood: .needsYou,
            startedAt: Date().addingTimeInterval(-600),
            waitingSince: Date().addingTimeInterval(-300)
        )
        let label = FlockStrip.creatureAccessibilityLabel(member: member, mood: .needsYou, captionMinutes: 5)
        XCTAssertTrue(label.contains("web-app"))
        XCTAssertTrue(label.contains(PetMood.needsYou.label))
        XCTAssertTrue(label.contains("5"))
    }
}
