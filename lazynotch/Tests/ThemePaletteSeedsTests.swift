import SwiftUI
import XCTest
@testable import lazynotch

/// The palette seeds rebuild four shipped packs role by role, so a new pack built from a seed gets the same
/// structure (band, provider tones, secondary tuning) the shipped ones have.
@MainActor
final class ThemePaletteSeedsTests: XCTestCase {
    private func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }

    private func assertSame(_ built: ThemePalette, _ shipped: ThemePalette, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let a = built.rolesByName, b = shipped.rolesByName
        XCTAssertEqual(Set(a.keys), Set(b.keys), name, file: file, line: line)
        for key in b.keys.sorted() { XCTAssertEqual(a[key], b[key], "\(name).\(key)", file: file, line: line) }
    }

    func testDarkSeedRebuildsVelvetFernAndNeoMirai() {
        assertSame(.dark(
            ground: hex(28, 17, 31), well: hex(43, 29, 48), inkPrimary: hex(242, 232, 243), inkSecondary: hex(191, 174, 195),
            inkDim: hex(132, 118, 137), inkDimText: hex(160, 144, 166), slateDeep: hex(82, 63, 88),
            alive: AccentChoice.orchid.fill, fault: hex(255, 107, 107)), ThemePack.velvet.palette, "velvet")
        assertSame(.dark(
            ground: hex(19, 28, 17), well: hex(30, 42, 27), inkPrimary: hex(240, 236, 224), inkSecondary: hex(180, 194, 171),
            inkDim: hex(125, 139, 116), inkDimText: hex(149, 164, 139), slateDeep: hex(62, 76, 57),
            alive: hex(133, 181, 126), fault: hex(255, 107, 107)), ThemePack.fern.palette, "fern")
        assertSame(.dark(
            ground: hex(29, 31, 33), well: hex(35, 44, 43), inkPrimary: hex(255, 246, 230), inkSecondary: hex(170, 158, 138),
            inkDim: hex(122, 116, 103), inkDimText: hex(151, 145, 132), slateDeep: hex(69, 66, 59),
            alive: hex(204, 204, 56), fault: hex(255, 92, 138)), ThemePack.neoMirai.palette, "neo-mirai")
    }

    func testLightSeedRebuildsLinen() {
        assertSame(.light(
            ground: hex(244, 239, 230), well: hex(232, 224, 211), inkPrimary: hex(36, 26, 40), inkSecondary: hex(89, 76, 94),
            inkDim: hex(113, 99, 118), inkDimText: hex(108, 94, 112), slateDeep: hex(183, 171, 185),
            alive: hex(245, 176, 236), aliveInk: hex(143, 36, 128), needsYouInk: hex(120, 75, 0), fault: hex(167, 25, 31),
            band: ThemePack.velvet.palette), ThemePack.linen.palette, "linen")
    }
}
