import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemePackVoltBrutalTests: XCTestCase {
    private let pack = ThemePack.voltBrutal
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }
    private func ratio(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "volt-brutal")?.id, "volt-brutal")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("volt-brutal"))
        XCTAssertEqual(pack.displayName, "Volt Brutal")
        XCTAssertEqual(pack.typography.design, .monospaced)
        XCTAssertNil(pack.typography.customFamily)
        XCTAssertTrue(pack.typography.headlineFollowsPack)
        XCTAssertEqual(pack.avatar, .dot)
        XCTAssertEqual(pack.corners, .square)
        XCTAssertEqual(pack.motion, .lively)
        XCTAssertEqual(pack.glow, .bright)
        XCTAssertNil(pack.colorScheme)
        XCTAssertEqual(pack.twinId, "volt-paper")
        XCTAssertNil(pack.accentChoice)
        XCTAssertEqual(pack.moments, [.glowReveal])
        XCTAssertEqual(pack.backdrop?.id, "volt-grid")
        XCTAssertEqual(pack.creature?.id, "volt-block")
        XCTAssertEqual(pack.creature?.label, "Signal block")
        XCTAssertEqual(pack.accentLabel, "Chartreuse")
        XCTAssertEqual(pack.momentsLabel, "Signal block · grid")
    }

    func testExactColours() {
        let expected: [(Color, String)] = [
            (p.bandBlack, "000000"), (p.ground, "0B0E06"), (p.panelTop, "0B0E06"), (p.panelBottom, "0B0E06"),
            (p.well, "171D0D"), (p.bandWell, "171D0D"),
            (p.inkPrimary, "EDF5DC"), (p.inkSecondary, "B3C29B"), (p.inkDim, "73805E"),
            (p.inkDimText, "8A9874"), (p.slateDeep, "586642"), (p.bandSlateDeep, "586642"),
            (p.aliveFill, "9DFF1A"), (p.aliveInk, "9DFF1A"), (p.bandAlive, "9DFF1A"),
            (p.needsYouFill, "FFB454"), (p.fault, "FF6464"), (p.bandFault, "FF6464"),
            (p.onAccent, "0B0E06"), (p.promptBubbleInk, "EDF5DC"),
        ]
        for (color, want) in expected { XCTAssertEqual(hex(color), want) }
    }

    func testContrastAndIncreaseContrast() {
        XCTAssertGreaterThanOrEqual(ratio(p.inkPrimary, p.ground), 17.0)
        XCTAssertGreaterThanOrEqual(ratio(p.inkSecondary, p.ground), 10.0)
        XCTAssertGreaterThanOrEqual(ratio(p.inkDimText, p.well), 4.5)
        XCTAssertGreaterThanOrEqual(ratio(p.slateDeep, p.ground), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.bandSlateDeep, p.bandBlack), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.aliveInk, p.ground), 15.0)
        XCTAssertGreaterThanOrEqual(ratio(p.aliveInk, p.bandBlack), 16.0)

        let normal = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: false)
        let ic = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: true)
        XCTAssertEqual(normal.backdrop?.id, "volt-grid")
        XCTAssertNil(ic.backdrop)
        XCTAssertTrue(CreatureSignature.revealsGlow(normal))
    }
}
