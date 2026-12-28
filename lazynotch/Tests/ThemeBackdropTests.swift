import SwiftUI
import XCTest
@testable import lazynotch

/// Any background goes with any theme, so every mix keeps the text readable, not only the ones a pack ships.
@MainActor
final class ThemeBackdropTests: XCTestCase {
    /// The lowest contrast any text ink has over any pixel the theme's ground draws below the band.
    private func worst(_ theme: ResolvedTheme) throws -> (ratio: Double, ink: String) {
        let width = 320, height = 200, band = 36
        let renderer = ImageRenderer(content: PanelGround(theme: theme, bandHeight: CGFloat(band)).frame(width: 320, height: 200).environment(\.isAnimationPaused, true))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = try XCTUnwrap(CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        var seen = Set<UInt32>()
        for i in ((band + 1) * width)..<(width * height) {
            seen.insert(UInt32(bytes[i * 4]) << 16 | UInt32(bytes[i * 4 + 1]) << 8 | UInt32(bytes[i * 4 + 2]))
        }
        let p = theme.palette
        let inks = [("inkPrimary", p.inkPrimary), ("inkSecondary", p.inkSecondary), ("inkDimText", p.inkDimText),
                    ("aliveInk", p.aliveInk), ("needsYouInk", p.needsYouInk), ("fault", p.fault)]
        var worst = (ratio: Double.infinity, ink: "")
        for rgb in seen {
            let pixel = Color(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
            for (name, ink) in inks {
                let ratio = ThemePalette.contrastRatio(ink, pixel)
                if ratio < worst.ratio { worst = (ratio, name) }
            }
        }
        return worst
    }

    func testTextStaysReadableOnEveryBackgroundInEveryTheme() throws {
        for pack in ThemePack.allPacks {
            for backdrop in ThemeBackdrop.allCases where backdrop != .own(pack) {
                let theme = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(backdrop: backdrop))
                XCTAssertEqual(theme.backdrop == nil, backdrop == .plain)
                let worst = try worst(theme)
                XCTAssertGreaterThanOrEqual(worst.ratio, 4.5, "\(backdrop) in \(pack.id): \(worst.ink)")
            }
        }
    }

    func testEachPackOwnsTheBackgroundItShipsWith() {
        XCTAssertEqual(ThemeBackdrop.own(.night), .plain)
        XCTAssertEqual(ThemeBackdrop.own(.fern), .paper)
        for pack in ThemePack.allPacks where pack.backdrop != nil { XCTAssertNotEqual(ThemeBackdrop.own(pack), .plain, pack.id) }
    }
}
