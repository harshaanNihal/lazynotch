import SwiftUI
import XCTest
@testable import notchi

final class ThemeCustomizeTests: XCTestCase {
    func testOverrideWinsAndNilFollowsPack() {
        let pack = ThemePack.night
        var overrides = ThemeOverrides()
        XCTAssertEqual(ThemeCustomizeTests.resolve(pack, overrides).motion, pack.motion)
        XCTAssertEqual(ThemeCustomizeTests.resolve(pack, overrides).corners, pack.corners)

        overrides.motion = .still
        overrides.corners = .square
        overrides.glow = .bright
        overrides.avatar = .monogram
        let resolved = ThemeCustomizeTests.resolve(pack, overrides)
        XCTAssertEqual(resolved.motion, .still)
        XCTAssertEqual(resolved.corners, .square)
        XCTAssertEqual(resolved.glow, .bright)
        XCTAssertEqual(resolved.avatar, .monogram)

        overrides.motion = nil
        XCTAssertEqual(ThemeCustomizeTests.resolve(pack, overrides).motion, pack.motion)
    }

    private static func resolve(_ pack: ThemePack, _ overrides: ThemeOverrides) -> ResolvedTheme {
        ResolvedTheme.resolve(pack: pack, overrides: overrides)
    }
}

final class ThemeColourOverrideTests: XCTestCase {
    private func resolved(_ colours: [String: String]?, pack: ThemePack = .night) -> ThemePalette {
        var o = ThemeOverrides()
        o.colours = colours
        return ResolvedTheme.resolve(pack: pack, overrides: o).palette
    }

    func testOverrideResolvesAndDefaultClears() {
        let p = resolved(["alive": "#ff0000", "needsYou": "#00ff00"])
        XCTAssertEqual(p.aliveFill.hexString, "#ff0000")
        XCTAssertEqual(p.bandAlive.hexString, "#ff0000")
        XCTAssertEqual(p.needsYouFill.hexString, "#00ff00")
        XCTAssertEqual(resolved([:]), ThemePack.night.palette)
        XCTAssertEqual(resolved(nil), ThemePack.night.palette)
        var o = ThemeOverrides()
        XCTAssertTrue(o.isEmpty)
        o.colours = ["alive": "#ff0000"]
        XCTAssertFalse(o.isEmpty)
    }

    func testBandStaysBlack() {
        var all: [String: String] = [:]
        for role in ThemeColourRole.allCases { all[role.rawValue] = "#336699" }
        XCTAssertEqual(resolved(all).bandBlack.hexString, "#000000")
        XCTAssertEqual(resolved(all, pack: .daylight).bandBlack.hexString, "#000000")
    }

    func testLightGroundInkDarkensToContrast() {
        let p = resolved(["alive": "#e9f7a1"], pack: .daylight)
        XCTAssertGreaterThanOrEqual(ThemePalette.contrastRatio(p.aliveInk, p.ground), 4.5)
        XCTAssertEqual(p.aliveFill.hexString, "#e9f7a1")
    }

    func testOldStoredOverridesStillDecode() throws {
        let decoded = try JSONDecoder().decode(ThemeOverrides.self, from: Data(#"{"motion":"calm"}"#.utf8))
        XCTAssertNil(decoded.colours)
    }

    func testContrastWarningPredicate() {
        let ground = Color(hex: "#0a0d1a")!
        XCTAssertTrue(ThemePalette.isLowContrast(Color(hex: "#2a2f45")!, on: [ground]))
        XCTAssertFalse(ThemePalette.isLowContrast(Color(hex: "#e6e8f2")!, on: [ground]))
        var o = ThemeOverrides()
        o.colours = ["textDim": "#1a1d2e"]
        let w = ThemePalette.warnings(overrides: o, pack: .night)
        XCTAssertTrue(w[.textDim]?.contains(.lowContrast) ?? false)
        XCTAssertTrue(w[.textDim]?.contains(.bandHidden) == false)
    }

    func testHueCollisionPredicate() {
        let amber = Color(hex: "#ffb454")!
        XCTAssertTrue(ThemePalette.huesClash(amber, Color(hex: "#ffa040")!))
        XCTAssertFalse(ThemePalette.huesClash(amber, Color(hex: "#9df2c6")!))
        XCTAssertFalse(ThemePalette.huesClash(amber, Color(hex: "#808080")!))
        var o = ThemeOverrides()
        o.colours = ["alive": "#ffa040"]
        let w = ThemePalette.warnings(overrides: o, pack: .night)
        XCTAssertTrue(w[.alive]?.contains(.hueClash(.needsYou)) ?? false)
        XCTAssertNil(ThemePalette.warnings(overrides: ThemeOverrides(), pack: .night)[.needsYou])
    }

    func testPresetsKeepAmberForNeedsYouAndInksTinted() {
        let amber = Color(hex: "#ffb454")!
        for isLight in [false, true] {
            for role in ThemeColourRole.allCases {
                let presets = role.presets(isLight: isLight)
                XCTAssertFalse(presets.isEmpty)
                for hex in presets {
                    let color = Color(hex: hex)!
                    if role != .needsYou, role != .promptBubble { // the bubble is a fixed-colour chat surface, not a status hue
                        XCTAssertFalse(ThemePalette.huesClash(amber, color), "\(role) offers near-amber \(hex)")
                    }
                    if role.isText {
                        let c = ThemePalette.sRGBComponents(of: color)
                        let spread = max(c.r, c.g, c.b) - min(c.r, c.g, c.b)
                        XCTAssertGreaterThan(spread, 0.04, "\(role) offers neutral \(hex)")
                        XCTAssertNotEqual(hex, "#ffffff")
                    }
                }
            }
        }
    }

    func testPickedBackgroundWarnsWhenInksCannotBeRead() {
        var o = ThemeOverrides()
        o.colours = ["ground": "#ffffff"]
        XCTAssertTrue(ThemePalette.warnings(overrides: o, pack: .night)[.ground]?.contains(.lowContrast) ?? false)
    }
}
