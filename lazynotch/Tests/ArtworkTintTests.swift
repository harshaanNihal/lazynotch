import SwiftUI
import XCTest
import ImageIO
import UniformTypeIdentifiers
@testable import lazynotch

final class ArtworkTintTests: XCTestCase {
    private let fallback = Color(red: 0.2, green: 0.9, blue: 0.4)

    /// Solid-colour PNG, encoded in memory.
    private func solidPNG(red: Double, green: Double, blue: Double) -> Data {
        let side = 16
        let ctx = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.setFillColor(red: red, green: green, blue: blue, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
        let image = ctx.makeImage()!
        let out = NSMutableData()
        let dest = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return out as Data
    }

    private func hue(of color: Color) -> Double {
        ArtworkTint.hsb(of: ArtworkTint.rgb(of: color)).h
    }

    private func isAmber(hue h: Double) -> Bool {
        ArtworkTint.warmHueRange.contains(h)
    }

    func testOrangeImageDoesNotReturnAmberHue() {
        // Pure orange (hue 30) and amber-yellow (hue 45) both sit in the warm band.
        for (r, g, b) in [(1.0, 0.5, 0.0), (1.0, 0.75, 0.0)] {
            let tint = ArtworkTint.tint(from: solidPNG(red: r, green: g, blue: b), fallback: fallback)
            let h = hue(of: tint)
            XCTAssertFalse(isAmber(hue: h), "returned amber hue \(h) for (\(r), \(g), \(b))")
        }
    }

    func testBlueImageStaysBlue() {
        let tint = ArtworkTint.tint(from: solidPNG(red: 0.1, green: 0.3, blue: 1.0), fallback: fallback)
        let h = hue(of: tint)
        XCTAssertGreaterThan(h, 190, "hue drifted to \(h)")
        XCTAssertLessThan(h, 260, "hue drifted to \(h)")
    }

    func testNilReturnsFallback() {
        XCTAssertEqual(ArtworkTint.tint(from: nil, fallback: fallback).hexString, fallback.hexString)
    }

    func testUndecodableDataReturnsFallback() {
        let junk = Data([0x00, 0x01, 0x02])
        XCTAssertEqual(ArtworkTint.tint(from: junk, fallback: fallback).hexString, fallback.hexString)
    }

    func testContrastIsAtLeastThreeToOne() {
        let inputs: [(Double, Double, Double)] = [
            (1.0, 0.5, 0.0),   // orange
            (0.0, 0.0, 1.0),   // pure blue, lowest-luminance hue at full value
            (0.05, 0.05, 0.1), // near-black
            (0.9, 0.9, 0.2),   // yellow
            (0.3, 0.2, 0.25),  // dull
        ]
        for (r, g, b) in inputs {
            let tint = ArtworkTint.tint(from: solidPNG(red: r, green: g, blue: b), fallback: fallback)
            let ratio = ArtworkTint.contrastAgainstBlack(ArtworkTint.rgb(of: tint))
            XCTAssertGreaterThanOrEqual(ratio, 3.0, "contrast \(ratio) for (\(r), \(g), \(b))")
        }
    }

    func testHSBRoundTripIsStable() {
        let c = ArtworkTint.RGB(r: 0.2, g: 0.6, b: 0.9)
        let back = ArtworkTint.rgb(from: ArtworkTint.hsb(of: c))
        XCTAssertEqual(back.r, c.r, accuracy: 1e-9)
        XCTAssertEqual(back.g, c.g, accuracy: 1e-9)
        XCTAssertEqual(back.b, c.b, accuracy: 1e-9)
    }
}
