import AppKit
import SwiftUI
import XCTest
@testable import notchi

@MainActor
final class ThemePackPhosphorTests: XCTestCase {
    private let pack = ThemePack.phosphor
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "phosphor")?.id, "phosphor")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("phosphor"))
        XCTAssertEqual(pack.displayName, "Phosphor")
        XCTAssertEqual(pack.typography.design, .monospaced)
        XCTAssertNil(pack.typography.customFamily)
        XCTAssertTrue(pack.typography.headlineFollowsPack)
        XCTAssertEqual(pack.avatar, .dot)
        XCTAssertEqual(pack.corners, .round)
        XCTAssertEqual(pack.motion, .calm)
        XCTAssertEqual(pack.glow, .bright)
        XCTAssertNil(pack.colorScheme)
        XCTAssertNil(pack.twinId)
        XCTAssertNil(pack.accentChoice)
        XCTAssertEqual(pack.moments, [.glowReveal])
        XCTAssertEqual(pack.backdrop?.id, "phosphor-raster")
        XCTAssertEqual(pack.creature?.id, "phosphor-sprite")
        XCTAssertEqual(pack.creature?.label, "Sprite")
        XCTAssertEqual(pack.accentLabel, "Green")
        XCTAssertEqual(pack.momentsLabel, "Raster · warm-up")
    }

    func testExactColours() {
        let expected: [(Color, String)] = [
            (p.bandBlack, "000000"), (p.ground, "04100A"), (p.panelTop, "04100A"), (p.panelBottom, "04100A"),
            (p.well, "0C2116"), (p.bandWell, "0C2116"),
            (p.inkPrimary, "C4FFDA"), (p.inkSecondary, "86D6A7"), (p.inkDim, "4C8F6B"),
            (p.inkDimText, "68B88A"), (p.slateDeep, "37694D"), (p.bandSlateDeep, "37694D"),
            (p.aliveFill, "33FF7E"), (p.aliveInk, "33FF7E"), (p.bandAlive, "33FF7E"),
            (p.needsYouFill, "FFB454"), (p.fault, "FF6464"), (p.bandFault, "FF6464"),
            (p.onAccent, "04100A"), (p.promptBubbleFill, "0C2116"), (p.promptBubbleInk, "C4FFDA"),
            (p.planMode, "86D6A7"), (p.gitBranch, "86D6A7"), (p.pullRequest, "86D6A7"),
        ]
        for (color, want) in expected { XCTAssertEqual(hex(color), want) }
    }

    func testResolvesWithGlowRevealGate() {
        XCTAssertTrue(CreatureSignature.revealsGlow(.resolve(pack: pack, overrides: ThemeOverrides())))
    }
}
