import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemePackSwissSignalTests: XCTestCase {
    private let pack = ThemePack.swissSignal
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }
    private func ratio(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "swiss-signal")?.id, "swiss-signal")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("swiss-signal"))
        XCTAssertEqual(pack.displayName, "Swiss Signal")
        XCTAssertEqual(pack.typography.design, .default)
        XCTAssertEqual(pack.typography.customFamily, "Helvetica Neue")
        XCTAssertEqual(pack.typography.dataFamily, "Menlo-Regular")
        XCTAssertTrue(pack.typography.headlineFollowsPack)
        XCTAssertEqual(pack.avatar, .dot)
        XCTAssertEqual(pack.corners, .square)
        XCTAssertEqual(pack.motion, .calm)
        XCTAssertEqual(pack.glow, .off)
        XCTAssertEqual(pack.colorScheme, .light)
        XCTAssertEqual(pack.twinId, "swiss-carbon")
        XCTAssertNil(pack.accentChoice)
        XCTAssertTrue(pack.moments.isEmpty)
        XCTAssertEqual(pack.creature?.id, "swiss-cross")
        XCTAssertEqual(pack.backdrop?.id, "swiss-grid")
        XCTAssertEqual(pack.accentLabel, "Emerald")
        XCTAssertEqual(pack.momentsLabel, "Crosshair · drafting grid")
        XCTAssertNil(p.panelTopLocation)
    }

    func testExactColours() {
        for c in [p.ground, p.panelTop, p.panelMid, p.panelBottom] { XCTAssertEqual(hex(c), "E8EAE4") }
        XCTAssertEqual(hex(p.well), "D7DBD0")
        XCTAssertEqual(hex(p.bandBlack), "000000")
        XCTAssertEqual(hex(p.inkPrimary), "11162B")
        XCTAssertEqual(hex(p.inkSecondary), "3A4361")
        XCTAssertEqual(hex(p.inkDim), "5B6482")
        XCTAssertEqual(hex(p.inkDimText), "505975")
        XCTAssertEqual(hex(p.slateDeep), "747D9C")
        XCTAssertEqual(hex(p.aliveFill), "00E083")
        XCTAssertEqual(hex(p.aliveInk), "00663B")
        XCTAssertEqual(hex(p.bandAlive), "1AFFA0")
        XCTAssertEqual(hex(p.needsYouFill), "FFB454")
        XCTAssertEqual(hex(p.needsYouInk), "6E4400")
        XCTAssertEqual(hex(p.fault), "98151A")
        XCTAssertEqual(hex(p.bandSlateDeep), "586282")
        XCTAssertEqual(hex(p.avatarRing ?? .clear), "11162B")
    }

    func testBackdropIsOffUnderIncreaseContrast() {
        XCTAssertEqual(pack.backdrop?.id, "swiss-grid")
        XCTAssertEqual(ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides()).backdrop?.id, "swiss-grid")
        XCTAssertNil(ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(), increaseContrast: true).backdrop)
    }

    func testContrastAndHueClearance() {
        for bg in [p.ground, p.well] {
            for ink in [p.inkPrimary, p.inkSecondary, p.inkDimText, p.aliveInk, p.needsYouInk, p.fault] {
                XCTAssertGreaterThanOrEqual(ratio(ink, bg), 4.5)
            }
        }
        XCTAssertEqual(ratio(p.inkPrimary, p.ground), 14.76, accuracy: 0.05)
        XCTAssertEqual(ratio(p.aliveInk, p.ground), 5.84, accuracy: 0.05)
        XCTAssertEqual(ratio(p.aliveInk, p.well), 5.04, accuracy: 0.05)
        XCTAssertEqual(ratio(p.inkDimText, p.ground), 5.72, accuracy: 0.05)
        XCTAssertEqual(ratio(p.inkDimText, p.well), 4.93, accuracy: 0.05)
        XCTAssertGreaterThanOrEqual(ratio(p.slateDeep, p.ground), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.bandSlateDeep, p.bandBlack), 3.0)
        XCTAssertGreaterThanOrEqual(ratio(p.bandAlive, p.bandBlack), 15.0)
        XCTAssertGreaterThanOrEqual(ratio(p.onAccent, p.aliveFill), 10.0)

        let antigravityTeal = Color(hex: "#4fc3d7")!
        XCTAssertGreaterThanOrEqual(ThemePalette.hueDistance(p.aliveFill, antigravityTeal) ?? 0, 25)
        XCTAssertGreaterThanOrEqual(ThemePalette.hueDistance(p.aliveInk, antigravityTeal) ?? 0, 25)
        XCTAssertGreaterThanOrEqual(ThemePalette.hueDistance(p.bandAlive, antigravityTeal) ?? 0, 25)
    }
}
