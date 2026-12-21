import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemePackConstellationTests: XCTestCase {
    private let pack = ThemePack.constellation
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }
    private func ratio(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "constellation")?.id, "constellation")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("constellation"))
        XCTAssertEqual(pack.displayName, "Constellation")
        XCTAssertEqual(pack.typography.design, .default)
        XCTAssertEqual(pack.typography.customFamily, "Avenir Next")
        XCTAssertTrue(pack.typography.headlineFollowsPack)
        XCTAssertEqual(pack.avatar, .dot)
        XCTAssertEqual(pack.corners, .square)
        XCTAssertEqual(pack.motion, .calm)
        XCTAssertEqual(pack.glow, .bright)
        XCTAssertNil(pack.colorScheme)
        XCTAssertNil(pack.twinId)
        XCTAssertNil(pack.accentChoice)
        XCTAssertEqual(pack.creature?.id, "constellation-triangle")
        XCTAssertEqual(pack.backdrop?.id, "constellation-drift")
        XCTAssertEqual(pack.moments, [.glowReveal])
        XCTAssertEqual(pack.accentLabel, "Violet")
        XCTAssertEqual(pack.momentsLabel, "Slow drift · starlight")
    }

    func testExactColours() {
        XCTAssertEqual(hex(p.ground), "07060E")
        XCTAssertEqual(hex(p.panelTop), "07060E")
        XCTAssertEqual(hex(p.panelBottom), "07060E")
        XCTAssertEqual(hex(p.well), "191536")
        XCTAssertEqual(hex(p.bandBlack), "000000")
        XCTAssertEqual(hex(p.inkPrimary), "ECE8FA")
        XCTAssertEqual(hex(p.inkSecondary), "B4ADD0")
        XCTAssertEqual(hex(p.inkDim), "807E93")
        XCTAssertEqual(hex(p.inkDimText), "9C94C4")
        XCTAssertEqual(hex(p.slateDeep), "5D5979")
        XCTAssertEqual(hex(p.aliveFill), "C48AFF")
        XCTAssertEqual(hex(p.aliveInk), "C48AFF")
        XCTAssertEqual(hex(p.bandAlive), "C48AFF")
        XCTAssertEqual(hex(p.needsYouFill), "FFB454")
        XCTAssertEqual(hex(p.fault), "FF6B6B")
        XCTAssertEqual(hex(p.onAccent), "07060E")
        XCTAssertEqual(hex(p.promptBubbleFill), "191536")
        XCTAssertEqual(hex(p.bandSlateDeep), "5D5979")
    }

    func testContrast() {
        XCTAssertEqual(ratio(p.inkPrimary, p.ground), 16.79, accuracy: 0.05)
        XCTAssertEqual(ratio(p.aliveInk, p.ground), 8.09, accuracy: 0.05)
        XCTAssertEqual(ratio(p.inkDim, p.ground), 5.11, accuracy: 0.05)
        XCTAssertGreaterThanOrEqual(ratio(p.slateDeep, p.ground), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.bandSlateDeep, p.bandBlack), 3.0)
        XCTAssertEqual(ratio(p.ground, p.bandBlack), 1.04, accuracy: 0.02)
    }

    func testResolvesWithGlowRevealGate() {
        XCTAssertTrue(CreatureSignature.revealsGlow(.resolve(pack: pack, overrides: ThemeOverrides())))
    }
}
