import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ThemePackStickerTests: XCTestCase {
    private let pack = ThemePack.sticker
    private var p: ThemePalette { pack.palette }

    private func hex(_ c: Color) -> String { c.hexString.uppercased().replacingOccurrences(of: "#", with: "") }
    private func ratio(_ a: Color, _ b: Color) -> Double { ThemePalette.contrastRatio(a, b) }

    func testIdentityAndStyle() {
        XCTAssertEqual(ThemePack.pack(id: "sticker")?.id, "sticker")
        XCTAssertTrue(ThemePack.allPacks.map(\.id).contains("sticker"))
        XCTAssertEqual(pack.displayName, "Sticker")
        XCTAssertEqual(pack.typography.design, .rounded)
        XCTAssertNil(pack.typography.customFamily)
        XCTAssertTrue(pack.typography.headlineFollowsPack)
        XCTAssertEqual(pack.avatar, .dot)
        XCTAssertEqual(pack.corners, .round)
        XCTAssertEqual(pack.motion, .lively)
        XCTAssertEqual(pack.glow, .off)
        XCTAssertEqual(pack.colorScheme, .light)
        XCTAssertNil(pack.twinId)
        XCTAssertNil(pack.accentChoice)
        XCTAssertTrue(pack.moments.isEmpty)
        XCTAssertEqual(pack.creature?.id, "sticker-flower")
        XCTAssertEqual(pack.backdrop?.id, "sticker-halftone")
        XCTAssertEqual(pack.accentLabel, "Pink")
        XCTAssertEqual(pack.momentsLabel, "Die-cut · halftone")
        XCTAssertNil(p.panelTopLocation)
    }

    func testExactColours() {
        for c in [p.ground, p.panelTop, p.panelMid, p.panelBottom] { XCTAssertEqual(hex(c), "D3E8FF") }
        XCTAssertEqual(hex(p.well), "F6FAFF")
        XCTAssertEqual(hex(p.bandBlack), "000000")
        XCTAssertEqual(hex(p.inkPrimary), "1A1033")
        XCTAssertEqual(hex(p.inkSecondary), "473C6B")
        XCTAssertEqual(hex(p.inkDim), "6F7AAE")
        XCTAssertEqual(hex(p.inkDimText), "5A507F")
        XCTAssertEqual(hex(p.slateDeep), "A9BCDD")
        XCTAssertEqual(hex(p.aliveFill), "FF3DAE")
        XCTAssertEqual(hex(p.bandAlive), "FF3DAE")
        XCTAssertEqual(hex(p.aliveInk), "8C107B")
        XCTAssertEqual(hex(p.needsYouFill), "FFB454")
        XCTAssertEqual(hex(p.needsYouInk), "6E4400")
        XCTAssertEqual(hex(p.fault), "98151A")
        XCTAssertEqual(hex(p.bandSlateDeep), "5A6286")
        XCTAssertEqual(hex(p.avatarRing ?? .clear), "1A1033")
    }

    func testTextContrast() {
        for bg in [p.ground, p.well] {
            for ink in [p.inkPrimary, p.inkSecondary, p.inkDimText, p.aliveInk, p.needsYouInk, p.fault] {
                XCTAssertGreaterThanOrEqual(ratio(ink, bg), 4.5)
            }
        }
        XCTAssertEqual(ratio(p.inkPrimary, p.ground), 14.37, accuracy: 0.02)
        XCTAssertEqual(ratio(p.aliveInk, p.ground), 6.77, accuracy: 0.02)
        XCTAssertEqual(ratio(p.fault, p.ground), 6.82, accuracy: 0.02)
        XCTAssertGreaterThanOrEqual(ratio(p.inkDim, p.ground), 3.0)
    }

    func testBandContrastOnBlack() {
        for c in [p.bandAlive, p.bandNeedsYou, p.bandFault, p.bandSlate, p.bandSlateDeep] {
            XCTAssertGreaterThanOrEqual(ratio(c, p.bandBlack), 3.0)
        }
        XCTAssertEqual(ratio(p.bandSlateDeep, p.bandBlack), 3.53, accuracy: 0.02)
    }
}
