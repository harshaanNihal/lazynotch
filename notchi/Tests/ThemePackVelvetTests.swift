import AppKit
import SwiftUI
import XCTest
@testable import notchi

@MainActor
final class ThemePackVelvetTests: XCTestCase {
    private let pack = ThemePack.velvet
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }
    private func ratio(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "velvet")?.id, "velvet")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("velvet"))
        XCTAssertEqual(pack.displayName, "Velvet")
        XCTAssertEqual(pack.typography.design, .serif)
        XCTAssertNil(pack.typography.customFamily)
        XCTAssertEqual(pack.avatar, .glow)
        XCTAssertEqual(pack.corners, .soft)
        XCTAssertEqual(pack.motion, .calm)
        XCTAssertEqual(pack.glow, .bright)
        XCTAssertNil(pack.colorScheme)
        XCTAssertNil(p.panelTopLocation)
        XCTAssertEqual(pack.accentChoice, .orchid)
        XCTAssertEqual(pack.accentLabel, "Orchid")
        XCTAssertEqual(pack.momentsLabel, "Relit · slow reveal")
    }

    func testExactColours() {
        XCTAssertEqual(hex(p.ground), "1C111F")
        XCTAssertEqual(hex(p.panelTop), "1C111F")
        XCTAssertEqual(hex(p.panelBottom), "1C111F")
        XCTAssertEqual(hex(p.well), "2B1D30")
        XCTAssertEqual(hex(p.bandBlack), "000000")
        XCTAssertEqual(hex(p.aliveFill), "F5B0EC")
        XCTAssertEqual(hex(p.aliveInk), "F5B0EC")
        XCTAssertEqual(hex(p.bandAlive), "F5B0EC")
        XCTAssertEqual(hex(p.needsYouFill), "FFB454")
        XCTAssertEqual(hex(p.needsYouInk), "FFB454")
        XCTAssertEqual(hex(p.fault), "FF6B6B")
        XCTAssertEqual(hex(p.inkPrimary), "F2E8F3")
        XCTAssertEqual(hex(p.inkSecondary), "BFAEC3")
        XCTAssertEqual(hex(p.inkDim), "847689")
        XCTAssertEqual(hex(p.inkDimText), "A090A6")
        XCTAssertEqual(hex(p.slateDeep), "523F58")
    }

    func testTextContrast() {
        for bg in [p.ground, p.well] {
            XCTAssertGreaterThanOrEqual(ratio(p.inkPrimary, bg), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(p.inkSecondary, bg), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(p.inkDimText, bg), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(p.aliveInk, bg), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(p.needsYouInk, bg), 4.5)
            XCTAssertGreaterThanOrEqual(ratio(p.fault, bg), 4.5)
        }
        XCTAssertEqual(ratio(p.inkPrimary, p.ground), 15.32, accuracy: 0.02)
        XCTAssertEqual(ratio(p.aliveInk, p.ground), 10.71, accuracy: 0.02)
        XCTAssertEqual(ratio(p.fault, p.ground), 6.58, accuracy: 0.02)
        XCTAssertGreaterThanOrEqual(ratio(p.inkDim, p.ground), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.promptBubbleInk, p.promptBubbleFill), 4.5)
    }

    func testBandContrastOnBlack() {
        XCTAssertGreaterThanOrEqual(ratio(p.bandInk, p.bandBlack), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(p.bandInkSecondary, p.bandBlack), 4.5)
        for c in [p.bandAlive, p.bandNeedsYou, p.bandFault, p.bandSlate] {
            XCTAssertGreaterThanOrEqual(ratio(c, p.bandBlack), 3.0)
        }
        let icon = ThemePalette.mix(p.bandWell, p.bandInk, 0.7)
        XCTAssertGreaterThanOrEqual(ratio(icon, p.bandWell), 3.0)
        XCTAssertEqual(ratio(p.bandInk, p.bandBlack), 17.61, accuracy: 0.05)
        XCTAssertEqual(ratio(p.ground, p.bandBlack), 1.15, accuracy: 0.02)
    }

    func testHueDistances() throws {
        let amber = p.needsYouFill
        do {
            let tone = p.aliveFill
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ThemePalette.hueDistance(tone, amber)), 25)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ThemePalette.hueDistance(tone, p.codexTone)), 25)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ThemePalette.hueDistance(tone, p.claudeTone)), 25)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ThemePalette.hueDistance(tone, p.devinTone)), 25)
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(ThemePalette.hueDistance(tone, p.fault)), 25)
        }
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(ThemePalette.hueDistance(p.fault, amber)), 25)
    }

    func testResolvesWithGlowRevealGate() {
        XCTAssertTrue(CreatureSignature.revealsGlow(packId: pack.id, glow: pack.glow, motion: pack.motion))
    }
}
