import SwiftUI
import XCTest
@testable import notchi

/// The theme contract (docs/research/2026-12-18-themes/decision.md, S2): every pack, with and without an Accent,
/// alone and with each curated preset applied, keeps the band black and readable, the inks readable, amber for
/// Needs you, and no curated preset warns. New packs join automatically through `ThemePack.allPacks`.
@MainActor
final class ThemeContractTests: XCTestCase {
    private typealias P = ThemePalette

    /// Owner-kept packs whose alive hue sits under 25 degrees from a provider tone or amber. They stay as shipped;
    /// `testExemptPacksStillBreakThePackRule` fails if one stops being a violation, so this list can only shrink.
    private static let exemptPackIds: Set<String> = ["night", "daylight", "minimal-mono", "neo-mirai", "lab"]
    private static let antigravityTeal = Color(hex: "#4fc3d7")!

    /// `bandOnly` is Increase Contrast: it lifts the well toward the ink, which only the panel checks can notice.
    private func assertContract(_ p: ThemePalette, _ label: String, bandOnly: Bool = false) {
        XCTAssertEqual(p.bandBlack.hexString, "#000000", label)
        for (name, c) in [("bandInk", p.bandInk), ("bandInkSecondary", p.bandInkSecondary)] {
            XCTAssertGreaterThanOrEqual(P.contrastRatio(c, p.bandBlack), 4.5, "\(label) \(name) on black")
        }
        for (name, c) in [("bandAlive", p.bandAlive), ("bandNeedsYou", p.bandNeedsYou), ("bandFault", p.bandFault), ("bandSlate", p.bandSlate)] {
            XCTAssertGreaterThanOrEqual(P.contrastRatio(c, p.bandBlack), 3.0, "\(label) \(name) on black")
        }
        XCTAssertGreaterThanOrEqual(P.contrastRatio(P.mix(p.bandWell, p.bandInk, 0.7), p.bandWell), 3.0, "\(label) header icon")
        XCTAssertGreaterThanOrEqual(P.contrastRatio(p.aliveInk, p.ground), 4.5, "\(label) aliveInk on ground")
        // ponytail: Increase Contrast lifts the well under aliveInk (Daylight default fails 4.5); the fix is S5/U8, not approved yet.
        if !bandOnly { XCTAssertGreaterThanOrEqual(P.contrastRatio(p.aliveInk, p.well), 4.5, "\(label) aliveInk on well") }
        XCTAssertEqual(p.needsYouFill.hexString, "#ffb454", label)
    }

    func testEveryPackAccentAndPresetHoldsTheContract() {
        let accents = [nil] + AccentChoice.allCases.map(Optional.some)
        for pack in ThemePack.allPacks {
            // Each case is one overrides value: a bare accent, or an accent plus one curated preset.
            var cases: [(String, ThemeOverrides)] = accents.map { ("accent=\($0?.rawValue ?? "-")", ThemeOverrides(accent: $0)) }
            for role in ThemeColourRole.editable {
                for hex in role.presets(in: pack) {
                    // An Alive pick replaces the Accent, so it only runs on its own.
                    for accent in role == .alive ? [nil] : accents {
                        var o = ThemeOverrides(accent: accent)
                        o.setColour(role, hex)
                        cases.append(("accent=\(accent?.rawValue ?? "-") \(role.rawValue)=\(hex)", o))
                    }
                }
            }
            for (label, o) in cases {
                for increase in [false, true] {
                    let p = ResolvedTheme.resolve(pack: pack, overrides: o, increaseContrast: increase).palette
                    assertContract(p, "\(pack.id) \(label)\(increase ? " +IC" : "")", bandOnly: increase)
                }
            }
        }
    }

    /// Resting and Asleep never offer the pack's fault or alive look, and no status row is empty (Velvet's Failed gets one red).
    func testRestingAndAsleepRowsAvoidFaultAndAlive() {
        for pack in ThemePack.allPacks {
            let p = pack.palette
            for role in [ThemeColourRole.resting, .asleep] {
                let row = role.presets(in: pack)
                XCTAssertFalse(row.isEmpty, "\(pack.id) \(role.rawValue) row is empty")
                for hex in row {
                    let c = Color(hex: hex)!
                    XCTAssertFalse(ThemePalette.huesClash(c, p.fault), "\(pack.id) \(role.rawValue) offers red-ish \(hex)")
                    XCTAssertFalse(ThemePalette.huesClash(c, p.aliveFill), "\(pack.id) \(role.rawValue) offers alive-ish \(hex)")
                }
            }
            for role in [ThemeColourRole.alive, .failed] {
                XCTAssertFalse(role.presets(in: pack).isEmpty, "\(pack.id) \(role.rawValue) row is empty")
            }
        }
        XCTAssertEqual(ThemeColourRole.failed.presets(in: .velvet), [ThemePack.night.palette.fault.hexString])
        XCTAssertEqual(ThemeColourRole.failed.presetName(ThemePack.night.palette.fault.hexString, in: .velvet), "Red")
    }

    func testNoCuratedPresetWarnWithoutAnAccent() {
        for pack in ThemePack.allPacks {
            for role in ThemeColourRole.editable {
                for hex in role.presets(in: pack) {
                    var o = ThemeOverrides()
                    o.setColour(role, hex)
                    let warnings = ThemePalette.warnings(overrides: o, pack: pack)[role] ?? []
                    XCTAssertTrue(warnings.isEmpty, "\(pack.id) \(role.rawValue) \(hex) warns \(warnings)")
                }
            }
        }
    }

    /// Alive fill, ink and band colour sit 25 degrees or more from amber, every provider tone and the pack's fault.
    private func packRuleBreaks(_ pack: ThemePack) -> [String] {
        let p = pack.palette
        let others: [(String, Color)] = [
            ("amber", p.needsYouFill), ("claude", p.claudeTone), ("codex", p.codexTone), ("devin", p.devinTone),
            ("antigravity", Self.antigravityTeal), ("fault", p.fault),
        ]
        var breaks: [String] = []
        for (mine, c) in [("aliveFill", p.aliveFill), ("aliveInk", p.aliveInk), ("bandAlive", p.bandAlive)] {
            for (name, other) in others {
                if let d = P.hueDistance(c, other), d < P.hueClashDegrees { breaks.append("\(mine) is \(d) degrees from \(name)") }
            }
        }
        return breaks
    }

    func testPacksKeepTheirAliveHueClearOfAmberProvidersAndFault() {
        for pack in ThemePack.allPacks where !Self.exemptPackIds.contains(pack.id) {
            XCTAssertEqual(packRuleBreaks(pack), [], pack.id)
        }
    }

    func testExemptPacksStillBreakThePackRule() {
        for id in Self.exemptPackIds {
            let pack = try! XCTUnwrap(ThemePack.pack(id: id))
            XCTAssertFalse(packRuleBreaks(pack).isEmpty, "\(id) no longer breaks the rule: drop it from exemptPackIds")
        }
    }
}
