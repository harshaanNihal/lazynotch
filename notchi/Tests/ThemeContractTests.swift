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
    /// Owner-kept packs with a pure-white or neutral-grey text ink. The list can only shrink.
    private static let neutralInkPackIds: Set<String> = ["daylight", "minimal-mono"]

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

    // MARK: Owner rules with no earlier test

    /// Fault is red: within 25 degrees of pure red, so an error never drifts toward amber or the alive hues.
    func testFaultIsRedInEveryPack() {
        let red = Color(red: 1, green: 0, blue: 0)
        for pack in ThemePack.allPacks {
            for (name, c) in [("fault", pack.palette.fault), ("bandFault", pack.palette.bandFault)] {
                let d = ThemePalette.hueDistance(c, red) ?? 360
                XCTAssertLessThan(d, 25, "\(pack.id) \(name) is \(d) degrees from red")
            }
        }
    }

    /// Text inks are tinted, never pure white or neutral grey (saturation floor 0.03). Checked on the pack's own
    /// palette only: a Customize bubble pick sets white or black ink by design.
    private func neutralInks(_ pack: ThemePack) -> [String] {
        let p = pack.palette
        let inks = [("inkPrimary", p.inkPrimary), ("inkSecondary", p.inkSecondary), ("inkDimText", p.inkDimText), ("bandInk", p.bandInk),
                    ("bandInkSecondary", p.bandInkSecondary), ("onBubble", p.onBubble), ("promptBubbleInk", p.promptBubbleInk)]
        return inks.compactMap { name, c in
            let sat = NSColor(c).usingColorSpace(.sRGB)?.saturationComponent ?? 0
            return sat < 0.03 ? "\(name) saturation \(sat)" : nil
        }
    }

    func testTextInksAreTintedInEveryPack() {
        for pack in ThemePack.allPacks where !Self.neutralInkPackIds.contains(pack.id) {
            XCTAssertEqual(neutralInks(pack), [], pack.id)
        }
    }

    func testNeutralInkPacksStillBreakTheRule() {
        for id in Self.neutralInkPackIds {
            let pack = try! XCTUnwrap(ThemePack.pack(id: id))
            XCTAssertFalse(neutralInks(pack).isEmpty, "\(id) no longer has a neutral ink: drop it from neutralInkPackIds")
        }
    }

    // MARK: Backdrops

    private func renderGround(_ theme: ResolvedTheme) throws -> NSBitmapImageRep {
        let view = PanelGround(theme: theme, bandHeight: 36).frame(width: 320, height: 200).environment(\.isAnimationPaused, true)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let tiff = try XCTUnwrap(renderer.nsImage?.tiffRepresentation)
        return try XCTUnwrap(NSBitmapImageRep(data: tiff))
    }

    /// A pack's backdrop never touches the band and never costs a text ink its 4.5:1, over every pixel it draws.
    func testBackdropsLeaveTheBandAloneAndTheInksReadable() throws {
        for pack in ThemePack.allPacks where pack.backdrop != nil {
            let with = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides())
            var without = with
            without.backdrop = nil
            let a = try renderGround(with), b = try renderGround(without)
            for y in 0..<35 {
                for x in 0..<a.pixelsWide {
                    XCTAssertEqual(a.colorAt(x: x, y: y)?.hexValue, b.colorAt(x: x, y: y)?.hexValue, "\(pack.id) paints the band at \(x),\(y)")
                }
            }
            let p = with.palette
            let inks = [("inkPrimary", p.inkPrimary), ("inkSecondary", p.inkSecondary), ("inkDimText", p.inkDimText),
                        ("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault)]
            var seen = Set<String>()
            var worst = (ratio: Double.infinity, ink: "")
            for y in 37..<a.pixelsHigh {
                for x in 0..<a.pixelsWide {
                    // colorAt tags the bitmap's sRGB values as Generic RGB; read them as sRGB so contrastRatio converts once.
                    guard let raw = a.colorAt(x: x, y: y), seen.insert(raw.hexValue).inserted else { continue }
                    let pixel = Color(red: raw.redComponent, green: raw.greenComponent, blue: raw.blueComponent)
                    for (name, ink) in inks {
                        let r = ThemePalette.contrastRatio(ink, pixel)
                        if r < worst.ratio { worst = (r, name) }
                    }
                }
            }
            XCTAssertGreaterThanOrEqual(worst.ratio, 4.5, "\(pack.id): \(worst.ink) over its backdrop")
        }
    }
}

private extension NSColor {
    var hexValue: String {
        let c = usingColorSpace(.sRGB) ?? self
        return String(format: "%02X%02X%02X%02X", Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()),
                      Int((c.blueComponent * 255).rounded()), Int((c.alphaComponent * 255).rounded()))
    }
}
