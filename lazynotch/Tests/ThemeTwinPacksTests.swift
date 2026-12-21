import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemeTwinPacksTests: XCTestCase {
    func testNewTwinPairsAndFraming() {
        let pairs: [(dark: String, light: String)] = [
            ("volt-brutal", "volt-paper"),
            ("swiss-carbon", "swiss-signal"),
            ("prism", "quartz"),
        ]

        for (darkId, lightId) in pairs {
            guard let dark = ThemePack.pack(id: darkId), let light = ThemePack.pack(id: lightId) else {
                return XCTFail("Missing twin pair \(darkId) / \(lightId)")
            }
            XCTAssertEqual(dark.twinId, lightId)
            XCTAssertEqual(light.twinId, darkId)
            XCTAssertNotEqual(dark.colorScheme, .light)
            XCTAssertEqual(light.colorScheme, .light)
            XCTAssertEqual(dark.creature?.id, light.creature?.id)
            XCTAssertEqual(dark.backdrop?.id, light.backdrop?.id)
            XCTAssertEqual(dark.framing, light.framing)
            XCTAssertGreaterThan(dark.framing.strokeWidth, 0)
            XCTAssertNil(ResolvedTheme.resolve(pack: light, overrides: ThemeOverrides(), increaseContrast: true).backdrop)
            XCTAssertNil(ResolvedTheme.resolve(pack: dark, overrides: ThemeOverrides(), increaseContrast: true).backdrop)
        }
    }

    func testFramingOptInLeavesLegacyPacksUnchanged() {
        let legacyIds = ["night", "daylight", "minimal-mono", "neo-mirai", "lab", "fern", "velvet", "linen", "phosphor", "constellation"]
        for id in legacyIds {
            XCTAssertEqual(ThemePack.pack(id: id)?.framing, ThemeFraming.none, id)
        }
        XCTAssertGreaterThan(ThemePack.sticker.framing.shadowOffset, 0)
        XCTAssertGreaterThan(ThemePack.voltBrutal.framing.shadowOffset, 0)
        XCTAssertGreaterThan(ThemePack.swissSignal.framing.strokeWidth, 0)
        XCTAssertGreaterThan(ThemePack.prism.framing.strokeWidth, 0)
    }
}
