import SwiftUI
import CoreGraphics
import ImageIO
import AppKit

/// Derives an accent colour from album artwork for Now Playing.
/// Warm hues (orange to amber to yellow-orange) are never returned, because amber means "needs you" in this app.
nonisolated enum ArtworkTint {
    struct RGB: Equatable {
        var r: Double
        var g: Double
        var b: Double
    }

    struct HSB: Equatable {
        /// Degrees, 0..<360.
        var h: Double
        var s: Double
        var b: Double
    }

    static let sampleSide = 8
    static let warmHueRange: ClosedRange<Double> = 15...60
    /// Warm samples move to this cool hue (blue) and lose saturation.
    static let coolTargetHue: Double = 210
    static let coolTargetMaxSaturation: Double = 0.35
    static let brightnessRange: ClosedRange<Double> = 0.35...0.95
    static let minimumContrast: Double = 3

    static func tint(from imageData: Data?, fallback: Color) -> Color {
        guard let imageData, let pixels = pixels(from: imageData, side: sampleSide) else { return fallback }
        return color(for: tintRGB(from: pixels))
    }

    // MARK: - Pure maths

    /// Picks the most saturated reasonably bright sample, then removes warm hues and lifts contrast against black.
    static func tintRGB(from pixels: [RGB]) -> RGB {
        let samples = pixels.map(hsb(of:))
        let bright = samples.filter { brightnessRange.contains($0.b) }
        guard let picked = (bright.isEmpty ? samples : bright).max(by: { $0.s < $1.s }) else {
            return RGB(r: 0.5, g: 0.5, b: 0.5)
        }
        var chosen = picked
        if warmHueRange.contains(chosen.h) {
            chosen.h = coolTargetHue
            chosen.s = min(chosen.s, coolTargetMaxSaturation)
        }
        return liftedToContrast(rgb(from: chosen))
    }

    /// WCAG contrast ratio of `c` against pure black.
    static func contrastAgainstBlack(_ c: RGB) -> Double {
        (relativeLuminance(c) + 0.05) / 0.05
    }

    static func hsb(of c: RGB) -> HSB {
        let maxC = max(c.r, c.g, c.b)
        let minC = min(c.r, c.g, c.b)
        let d = maxC - minC
        var h = 0.0
        if d > 0 {
            if maxC == c.r {
                var hh = (c.g - c.b) / d
                if hh < 0 { hh += 6 }
                h = 60 * hh
            } else if maxC == c.g {
                h = 60 * ((c.b - c.r) / d + 2)
            } else {
                h = 60 * ((c.r - c.g) / d + 4)
            }
        }
        return HSB(h: h, s: maxC == 0 ? 0 : d / maxC, b: maxC)
    }

    static func rgb(from hsb: HSB) -> RGB {
        let c = hsb.b * hsb.s
        let hp = (hsb.h.truncatingRemainder(dividingBy: 360)) / 60
        let x = c * (1 - abs(hp.truncatingRemainder(dividingBy: 2) - 1))
        let m = hsb.b - c
        let (r, g, b): (Double, Double, Double)
        switch Int(hp) {
        case 0: (r, g, b) = (c, x, 0)
        case 1: (r, g, b) = (x, c, 0)
        case 2: (r, g, b) = (0, c, x)
        case 3: (r, g, b) = (0, x, c)
        case 4: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        return RGB(r: r + m, g: g + m, b: b + m)
    }

    /// Blends toward white until the colour reaches the minimum contrast against black. Hue is preserved.
    static func liftedToContrast(_ c: RGB) -> RGB {
        var t = 0.0
        var out = c
        while contrastAgainstBlack(out) < minimumContrast, t < 1 {
            t = min(1, t + 0.02)
            out = RGB(r: c.r + (1 - c.r) * t, g: c.g + (1 - c.g) * t, b: c.b + (1 - c.b) * t)
        }
        return out
    }

    static func relativeLuminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    // MARK: - Image and colour bridging

    /// Downscales to `side`×`side` through CoreGraphics, which averages the source pixels.
    static func pixels(from data: Data, side: Int) -> [RGB]? {
        guard side > 0,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let bytesPerRow = side * 4
        var buffer = [UInt8](repeating: 0, count: side * bytesPerRow)
        let drawn: Bool = buffer.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(
                data: raw.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }
        return stride(from: 0, to: buffer.count, by: 4).map { (i: Int) -> RGB in
            RGB(r: Double(buffer[i]) / 255, g: Double(buffer[i + 1]) / 255, b: Double(buffer[i + 2]) / 255)
        }
    }

    static func color(for c: RGB) -> Color {
        Color(red: c.r, green: c.g, blue: c.b)
    }

    static func rgb(of color: Color) -> RGB {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
        return RGB(r: Double(ns.redComponent), g: Double(ns.greenComponent), b: Double(ns.blueComponent))
    }
}
