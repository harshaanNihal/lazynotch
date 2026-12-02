import SwiftUI
import XCTest
@testable import notchi

@MainActor
final class TerminalColorsTests: XCTestCase {
    func testUsageColorIsNightGlowBelowFiftyPercent() {
        XCTAssertEqual(TerminalColors.usageColor(forPercentUsed: 0), NightPalette.glow)
        XCTAssertEqual(TerminalColors.usageColor(forPercentUsed: 49), NightPalette.glow)
    }

    func testUsageColorIsMoonInkFromFiftyToBelowEightyPercent() {
        XCTAssertEqual(TerminalColors.usageColor(forPercentUsed: 50), NightPalette.ink)
        XCTAssertEqual(TerminalColors.usageColor(forPercentUsed: 79), NightPalette.ink)
    }

    func testUsageColorIsRedFromEightyPercent() {
        XCTAssertEqual(TerminalColors.usageColor(forPercentUsed: 80), TerminalColors.red)
        XCTAssertEqual(TerminalColors.usageColor(forPercentUsed: 100), TerminalColors.red)
    }
}
