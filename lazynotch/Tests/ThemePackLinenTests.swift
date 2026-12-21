import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemePackLinenTests: XCTestCase {
    private let linen = ThemePack.linen
    private var p: ThemePalette { linen.palette }

    private func cr(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }
    private func hue(_ a: Color, _ b: Color) throws -> Double { try XCTUnwrap(ThemePalette.hueDistance(a, b)) }

    func testRegistryAndFacts() {
        XCTAssertEqual(ThemePack.pack(id: "linen")?.id, "linen")
        XCTAssertTrue(ThemePack.allPacks.contains { $0.id == "linen" })
        XCTAssertEqual(linen.displayName, "Linen")
        XCTAssertEqual(linen.colorScheme, .light)
        XCTAssertEqual(linen.typography.design, .serif)
        XCTAssertNil(linen.typography.customFamily)
        XCTAssertEqual(linen.avatar, .orb)
        XCTAssertEqual(linen.corners, .soft)
        XCTAssertEqual(linen.motion, .calm)
        XCTAssertEqual(linen.glow, .off)
        XCTAssertNil(p.panelTopLocation)
        XCTAssertEqual(linen.accentChoice, .orchid)
        XCTAssertEqual(linen.accentLabel, "Orchid")
        XCTAssertEqual(linen.momentsLabel, "Leaf light · linen grain")
    }

    func testExactHexes() {
        XCTAssertEqual(p.ground.hexString, "#f4efe6")
        XCTAssertEqual(p.well.hexString, "#e8e0d3")
        XCTAssertEqual(p.aliveFill.hexString, "#f5b0ec")
        XCTAssertEqual(p.aliveInk.hexString, "#8f2480")
        XCTAssertEqual(p.needsYouFill.hexString, "#ffb454")
        XCTAssertEqual(p.needsYouInk.hexString, "#784b00")
        XCTAssertEqual(p.fault.hexString, "#a7191f")
        XCTAssertEqual(p.avatarRing?.hexString, p.inkPrimary.hexString)
        XCTAssertEqual(p.bandBlack.hexString, "#000000")
        XCTAssertEqual(p.bandFault.hexString, "#ff6b6b")
        XCTAssertEqual(p.bandAlive.hexString, "#f5b0ec")
        XCTAssertEqual(p.bandNeedsYou.hexString, "#ffb454")
    }

    func testHueClearanceAndTheAliveInkVersusFaultGap() throws {
        for (name, c) in [("fill", p.aliveFill), ("ink", p.aliveInk)] {
            for (other, tone) in [("amber", p.needsYouFill), ("claude", p.claudeTone), ("devin", p.devinTone),
                                  ("codex", p.codexTone), ("antigravity", TerminalColors.antigravityAccent), ("fault", p.fault)] {
                XCTAssertGreaterThanOrEqual(try hue(c, tone), 25, "alive \(name) vs \(other)")
            }
        }
        // Flagged risk: deep magenta ink and crimson fault are close in lightness, so the hue gap must carry them.
        XCTAssertGreaterThanOrEqual(try hue(p.aliveInk, p.fault), 45)
        XCTAssertGreaterThanOrEqual(try hue(p.fault, p.needsYouFill), 25)
    }

    func testContrastOnGroundAndWell() {
        let on = [p.ground, p.well]
        XCTAssertEqual(cr(p.inkPrimary, p.ground), 14.63, accuracy: 0.05)
        XCTAssertEqual(cr(p.inkSecondary, p.ground), 7.00, accuracy: 0.05)
        XCTAssertEqual(cr(p.inkDimText, p.ground), 5.28, accuracy: 0.05)
        XCTAssertEqual(cr(p.inkDim, p.ground), 4.89, accuracy: 0.05)
        XCTAssertEqual(cr(p.aliveInk, p.ground), 6.71, accuracy: 0.05)
        XCTAssertEqual(cr(p.aliveInk, p.well), 5.87, accuracy: 0.05)
        // Fallback inks (A4): 6.54 / 5.72 for needs-you.
        XCTAssertEqual(cr(p.needsYouInk, p.ground), 6.54, accuracy: 0.05)
        XCTAssertEqual(cr(p.needsYouInk, p.well), 5.72, accuracy: 0.05)
        for ink in [p.inkPrimary, p.inkSecondary, p.inkDimText, p.aliveInk, p.needsYouInk, p.fault] {
            for bg in on { XCTAssertGreaterThanOrEqual(cr(ink, bg), 4.5) }
        }
        XCTAssertGreaterThanOrEqual(cr(p.avatarRing ?? p.inkPrimary, p.ground), 3)
        XCTAssertEqual(cr(p.promptBubbleInk, p.promptBubbleFill), 4.87, accuracy: 0.05)
    }

    func testBandStaysTrueBlackAndReadable() {
        let b = p.bandBlack
        XCTAssertEqual(cr(p.bandInk, b), 17.61, accuracy: 0.05)
        XCTAssertEqual(cr(p.bandInkSecondary, b), 10.06, accuracy: 0.05)
        XCTAssertEqual(cr(p.bandAlive, b), 12.30, accuracy: 0.05)
        XCTAssertEqual(cr(p.bandNeedsYou, b), 11.91, accuracy: 0.05)
        XCTAssertEqual(cr(p.bandFault, b), 7.57, accuracy: 0.05)
        XCTAssertEqual(cr(p.bandSlate, b), 4.93, accuracy: 0.05)
        let icon = ThemePalette.mix(p.bandWell, p.bandInk, 0.7)
        XCTAssertEqual(cr(icon, p.bandWell), 7.21, accuracy: 0.05)
    }

    func testIncreaseContrastKeepsStatusInksReadableOnTheLiftedWell() {
        let ic = p.increasedContrast()
        XCTAssertGreaterThanOrEqual(cr(ic.well, ic.ground), 1.4)
        XCTAssertEqual(ic.avatarRing?.hexString, p.inkPrimary.hexString)
        for ink in [ic.aliveInk, ic.needsYouInk, ic.fault] {
            XCTAssertGreaterThanOrEqual(cr(ink, ic.well), 4.5)
            XCTAssertGreaterThanOrEqual(cr(ink, ic.ground), 4.5)
        }
    }

    func testStatusInksHoldOnTheirOwnWash() {
        func wash(_ ink: Color, _ a: Double, over base: Color) -> Color { ThemePalette.mix(base, ink, a) }
        let card = wash(p.well, 0.5, over: p.ground)
        XCTAssertGreaterThanOrEqual(cr(p.aliveInk, wash(p.aliveInk, 0.06, over: card)), 4.5)
        XCTAssertGreaterThanOrEqual(cr(p.fault, wash(p.fault, 0.06, over: card)), 4.5)
        XCTAssertGreaterThanOrEqual(cr(p.aliveInk, wash(p.aliveInk, 0.08, over: p.ground)), 4.5)
        XCTAssertGreaterThanOrEqual(cr(p.green, p.ground), 4.5)
    }

    func testPaperGrainIsLinenAndFernOnly() {
        XCTAssertEqual(ResolvedTheme.resolve(pack: .linen, overrides: ThemeOverrides(), increaseContrast: false).backdrop?.id, "paper-grain")
        XCTAssertNil(ResolvedTheme.resolve(pack: .linen, overrides: ThemeOverrides(), increaseContrast: true).backdrop)
        XCTAssertNil(ResolvedTheme.resolve(pack: .daylight, overrides: ThemeOverrides(), increaseContrast: false).backdrop)
    }
}
