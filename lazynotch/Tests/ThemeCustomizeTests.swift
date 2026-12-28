import SwiftUI
import XCTest
@testable import lazynotch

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
        o.layout = .standard // cards adjust weak inks, tested in CardLayoutTests
        return ResolvedTheme.resolve(pack: pack, overrides: o).palette
    }

    func testOverrideResolvesAndDefaultClears() {
        let p = resolved(["alive": "#ff0000", "needsYou": "#00ff00"])
        XCTAssertEqual(p.aliveFill.hexString, "#ff0000")
        XCTAssertEqual(p.bandAlive.hexString, "#ff0000")
        // Needs you is amber in every pack: a stored pick is ignored.
        XCTAssertEqual(p.needsYouFill, ThemePack.night.palette.needsYouFill)
        XCTAssertEqual(resolved([:]), ThemePack.night.palette)
        XCTAssertEqual(resolved(nil), ThemePack.night.palette)
        var o = ThemeOverrides()
        XCTAssertTrue(o.isEmpty)
        o.colours = ["alive": "#ff0000"]
        XCTAssertFalse(o.isEmpty)
    }

    func testBandStaysBlack() {
        var all: [String: String] = [:]
        for role in ThemeColourRole.editable { all[role.rawValue] = "#336699" }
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
        XCTAssertNil(w[.alive], "amber picks are refused, not warned about")
        XCTAssertNil(ThemePalette.warnings(overrides: ThemeOverrides(), pack: .night)[.needsYou])
    }

    func testStatusPickNearAmberIsRefused() {
        XCTAssertTrue(ThemePalette.isReserved(hex: "#ffa040", for: .alive, in: .night))
        XCTAssertTrue(ThemePalette.isReserved(hex: "#ffb454", for: .failed, in: .neoMirai))
        XCTAssertFalse(ThemePalette.isReserved(hex: "#9df2c6", for: .alive, in: .night))
        XCTAssertFalse(ThemePalette.isReserved(hex: "#ffa040", for: .textPrimary, in: .night))
        // A stored amber pick never reaches the palette.
        XCTAssertEqual(resolved(["alive": "#ffa040"]).aliveFill, ThemePack.night.palette.aliveFill)
        XCTAssertEqual(resolved(["failed": "#ffb454"]).fault, ThemePack.night.palette.fault)
    }

    func testBusyFailedAndRestingStayDistinct() {
        var o = ThemeOverrides()
        o.colours = ["alive": "#ff6b6b"]
        XCTAssertTrue(ThemePalette.warnings(overrides: o, pack: .fern)[.alive]?.contains(.hueClash(.failed)) ?? false)
        o.colours = ["resting": "#e9f7a1"]
        XCTAssertTrue(ThemePalette.warnings(overrides: o, pack: .night)[.resting]?.contains(.hueClash(.alive)) ?? false)
        o.colours = ["alive": "#9df2c6"]
        XCTAssertNil(ThemePalette.warnings(overrides: o, pack: .night)[.alive])
    }

    func testAccentIsIncludedInWarnings() {
        // Lime Accent plus a Resting pick of the same hue: the warning must see the Accent.
        var o = ThemeOverrides(accent: .mint)
        o.colours = ["resting": "#9df2c6"]
        XCTAssertTrue(ThemePalette.warnings(overrides: o, pack: .night)[.resting]?.contains(.hueClash(.alive)) ?? false)
    }

    func testDarkTextPickKeepsThePackBandInk() {
        let p = resolved(["textPrimary": "#121a30", "textSecondary": "#465070"], pack: .daylight)
        XCTAssertEqual(p.inkPrimary.hexString, "#121a30")
        XCTAssertEqual(p.bandInk, ThemePack.daylight.palette.bandInk)
        XCTAssertEqual(p.bandInkSecondary, ThemePack.daylight.palette.bandInkSecondary)
        let bright = resolved(["textPrimary": "#f3efe4"])
        XCTAssertEqual(bright.bandInk.hexString, "#f3efe4")
        var o = ThemeOverrides()
        o.colours = ["textPrimary": "#121a30"]
        XCTAssertFalse(ThemePalette.warnings(overrides: o, pack: .daylight)[.textPrimary]?.contains(.bandHidden) ?? false)
    }

    func testPaleWellPickKeepsThePackBandWell() {
        let daylight = ThemePack.daylight.palette
        XCTAssertEqual(resolved(["well": "#e8e2d4"], pack: .daylight).bandWell, daylight.bandWell)
        XCTAssertEqual(resolved(["well": "#e8e2d4"], pack: .daylight).well.hexString, "#e8e2d4")
        XCTAssertEqual(resolved(["well": "#161c36"]).bandWell.hexString, "#161c36")
    }

    func testPickedGroundDecidesLightOrDark() {
        func scheme(_ hex: String, _ pack: ThemePack) -> ColorScheme? {
            var o = ThemeOverrides()
            o.colours = ["ground": hex]
            return ResolvedTheme.resolve(pack: pack, overrides: o).colorScheme
        }
        XCTAssertEqual(scheme("#f6f1e7", .night), .light)
        XCTAssertEqual(scheme("#0a0d1a", .daylight), .dark)
        XCTAssertEqual(scheme("#0a0d1a", .night), nil)
        XCTAssertEqual(ResolvedTheme.resolve(pack: .daylight, overrides: ThemeOverrides()).colorScheme, .light)
    }

    func testAccentIsDarkenedAgainstThePickedGround() {
        var o = ThemeOverrides(accent: .lime)
        o.colours = ["ground": "#f6f1e7", "well": "#e8e2d4"]
        let p = ResolvedTheme.resolve(pack: .night, overrides: o).palette
        XCTAssertGreaterThanOrEqual(ThemePalette.contrastRatio(p.aliveInk, p.ground), 4.5)
        XCTAssertGreaterThanOrEqual(ThemePalette.contrastRatio(p.aliveInk, p.well), 4.5)
    }

    func testAccentAndAliveColourReplaceEachOther() {
        var o = ThemeOverrides(accent: .lilac)
        o.setColour(.alive, "#9df2c6")
        XCTAssertNil(o.accent)
        XCTAssertTrue(o.hasCustomAlive)
        o.accentPick = .glacier
        XCTAssertEqual(o.accent, .glacier)
        XCTAssertFalse(o.hasCustomAlive)
        XCTAssertNil(o.colours)
        o.setColour(.textDim, "#7e84a5")
        o.accentPick = .mint
        XCTAssertEqual(o.colours, ["textDim": "#7e84a5"])
    }

    func testPackOwnValueIsTheDefaultNotASecondOption() {
        let night = ThemePack.night
        var o = ThemeOverrides(avatar: .glow, accent: .lime, corners: .round, motion: .lively, glow: .soft)
        XCTAssertTrue(o.normalized(for: night).isEmpty)
        o = ThemeOverrides(avatar: .orb, accent: .mint, motion: .calm)
        XCTAssertEqual(o.normalized(for: night), o)
        XCTAssertEqual(ThemePack.night.accentChoice, .lime)
        XCTAssertNil(ThemePack.neoMirai.accentChoice)
        XCTAssertEqual(ThemePack.neoMirai.accentLabel, "Gold")
        XCTAssertEqual(ThemePack.lab.accentLabel, "Sky")
        XCTAssertEqual(ThemePack.fern.accentLabel, "Sage")
        XCTAssertEqual(ThemePack.daylight.accentLabel, "Lime")
    }

    func testPresetsAreNamedUniqueAndNeverOfferAmberToStatusRoles() {
        let amber = Color(hex: "#ffb454")!
        for pack in ThemePack.allPacks {
            for role in ThemeColourRole.allCases {
                let presets = role.presets(in: pack)
                XCTAssertFalse(presets.isEmpty, "\(pack.id) \(role) offers no presets")
                XCTAssertEqual(Set(presets).count, presets.count, "\(pack.id) \(role) repeats a preset")
                XCTAssertFalse(presets.contains(role.color(in: pack.palette).hexString), "\(pack.id) \(role) offers its own default")
                for hex in presets {
                    XCTAssertNotEqual(role.presetName(hex, in: pack), hex, "\(pack.id) \(role) \(hex) has no name")
                    if role.isStatus, role != .needsYou {
                        XCTAssertFalse(ThemePalette.huesClash(amber, Color(hex: hex)!), "\(pack.id) \(role) offers near-amber \(hex)")
                    }
                }
            }
        }
    }

    func testPresetRowsLeadWithThePacksOwnTones() {
        let lab = ThemePack.lab
        XCTAssertEqual(ThemeColourRole.textPrimary.presets(in: lab).first, lab.palette.inkSecondary.hexString)
        XCTAssertEqual(ThemeColourRole.textPrimary.presetName(lab.palette.inkSecondary.hexString, in: lab), "Lab secondary text")
        XCTAssertFalse(ThemeColourRole.needsYou.presets(in: .night).contains("#ffd866"), "too close to Devin yellow")
        XCTAssertFalse(ThemeColourRole.promptBubble.presets(in: .night).contains("#c93400"), "too close to amber")
    }

    func testPickedBackgroundWarnsWhenInksCannotBeRead() {
        var o = ThemeOverrides()
        o.colours = ["ground": "#ffffff"]
        XCTAssertTrue(ThemePalette.warnings(overrides: o, pack: .night)[.ground]?.contains(.lowContrast) ?? false)
    }

    func testPromptBubbleHasNoRow() { XCTAssertFalse(ThemeColourRole.editable.contains(.promptBubble)) }
}
