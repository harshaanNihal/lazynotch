import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemePackPrismTests: XCTestCase {
    private let pack = ThemePack.prism
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }
    private func ratio(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "prism")?.id, "prism")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("prism"))
        XCTAssertEqual(pack.displayName, "Prism")
        XCTAssertEqual(pack.typography.design, .default)
        XCTAssertEqual(pack.typography.customFamily, "Futura")
        XCTAssertEqual(pack.typography.dataFamily, "Menlo-Regular")
        XCTAssertTrue(pack.typography.headlineFollowsPack)
        XCTAssertEqual(pack.avatar, .dot)
        XCTAssertEqual(pack.corners, .round)
        XCTAssertEqual(pack.motion, .calm)
        XCTAssertEqual(pack.glow, .bright)
        XCTAssertNil(pack.colorScheme)
        XCTAssertEqual(pack.twinId, "quartz")
        XCTAssertNil(pack.accentChoice)
        XCTAssertEqual(pack.creature?.id, "prism-diamond")
        XCTAssertEqual(pack.creature?.label, "Facet")
        XCTAssertEqual(pack.backdrop?.id, "prism-caustic")
        XCTAssertEqual(pack.moments, [.glowReveal])
        XCTAssertEqual(pack.accentLabel, "Ultraviolet")
        XCTAssertEqual(pack.momentsLabel, "Caustic facets · reveal")
    }

    func testExactColours() {
        let expected: [(Color, String)] = [
            (p.bandBlack, "000000"),
            (p.ground, "090714"),
            (p.panelTop, "090714"),
            (p.panelBottom, "090714"),
            (p.well, "16112B"),
            (p.bandWell, "16112B"),
            (p.inkPrimary, "EBE6FA"),
            (p.inkSecondary, "ACA0D4"),
            (p.inkDim, "6B5F94"),
            (p.inkDimText, "8478AD"),
            (p.slateDeep, "62568A"),
            (p.bandSlateDeep, "62568A"),
            (p.aliveFill, "C46BFF"),
            (p.aliveInk, "C46BFF"),
            (p.bandAlive, "C46BFF"),
            (p.needsYouFill, "FFB454"),
            (p.fault, "FF6B6B"),
            (p.bandFault, "FF6B6B"),
            (p.onAccent, "090714"),
            (p.promptBubbleFill, "16112B"),
        ]
        for (color, want) in expected { XCTAssertEqual(hex(color), want) }
    }

    func testContrastAndIncreaseContrastBackdropDrop() {
        XCTAssertGreaterThanOrEqual(ratio(p.inkPrimary, p.ground), 16.0)
        XCTAssertGreaterThanOrEqual(ratio(p.inkSecondary, p.ground), 8.0)
        XCTAssertGreaterThanOrEqual(ratio(p.inkDimText, p.ground), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(p.inkDimText, p.well), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(p.aliveInk, p.ground), 6.0)
        XCTAssertGreaterThanOrEqual(ratio(p.aliveInk, p.well), 5.5)
        XCTAssertGreaterThanOrEqual(ratio(p.slateDeep, p.ground), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.bandSlateDeep, p.bandBlack), 3.0)

        let normal = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides())
        XCTAssertEqual(normal.backdrop?.id, "prism-caustic")
        XCTAssertTrue(CreatureSignature.revealsGlow(normal))

        let highContrast = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: true)
        XCTAssertNil(highContrast.backdrop)
    }

    func testFontsResolveCleanly() {
        XCTAssertNotNil(NSFont(name: "Futura", size: 13))
        XCTAssertNotNil(NSFont(name: "Menlo-Regular", size: 13))
    }
}
