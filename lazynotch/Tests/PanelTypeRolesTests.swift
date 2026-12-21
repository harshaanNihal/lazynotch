import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class PanelTypeRolesTests: XCTestCase {
    func testRoleSpecs() {
        XCTAssertEqual(PanelTypeRole.headline.design, .serif)
        XCTAssertEqual(PanelTypeRole.machine.design, .monospaced)
        XCTAssertNil(PanelTypeRole.kicker.design, "kicker follows the pack's design")
        XCTAssertEqual(ThemeStore.shared.resolved.typography.design, .rounded)
        XCTAssertEqual(PanelTypeRole.headline.size, 20)
        XCTAssertEqual(PanelTypeRole.sessionTitle.size, 16)
        XCTAssertEqual(PanelTypeRole.sessionTitle.design, .serif)
        XCTAssertEqual(PanelTypeRole.sessionTitle.weight, .semibold)
        XCTAssertEqual(PanelTypeRole.kicker.size, 10)
        XCTAssertEqual(PanelTypeRole.machine.size, 12)
    }

    func testScaledSizes() {
        XCTAssertEqual(PanelTypeRole.headline.size * PanelTypography.fontScale(panelScale: 1), 20)
        XCTAssertEqual(PanelTypeRole.headline.size * PanelTypography.fontScale(panelScale: 1.2), 22.5)
        XCTAssertEqual(PanelTypeRole.kicker.size * PanelTypography.fontScale(panelScale: 1.2), 11.25)
    }
}
