import AppKit
import CoreGraphics
import ImageIO
import Observation

/// Artwork decoded once per track and downsampled to the size each surface draws, so no view decodes in `body`.
@MainActor
final class ArtworkCache {
    static let shared = ArtworkCache()

    private var trackToken: String?
    private var images: [Int: NSImage] = [:]
    private var backdrops: [String: CGImage] = [:]

    private func token(for snapshot: NowPlayingSnapshot) -> String {
        snapshot.trackKey + "|\(snapshot.artworkData?.count ?? 0)"
    }

    /// The cover at `points` (rendered for 2x), or nil without artwork.
    func image(for snapshot: NowPlayingSnapshot?, points: CGFloat) -> NSImage? {
        guard let snapshot, let data = snapshot.artworkData else { return nil }
        let token = token(for: snapshot)
        if token != trackToken { trackToken = token; images = [:] }
        let pixels = Int((points * 2).rounded(.up))
        if let hit = images[pixels] { return hit }
        guard let cg = Self.thumbnail(from: data, maxPixels: pixels) else { return nil }
        let image = NSImage(cgImage: cg, size: NSSize(width: points, height: points))
        images[pixels] = image
        return image
    }

    /// The blurred, toned backdrop for the track, made once on a background queue and cached by track.
    func backdrop(for snapshot: NowPlayingSnapshot, tone: MusicBackdrop.Tone) async -> CGImage? {
        guard let data = snapshot.artworkData else { return nil }
        let key = token(for: snapshot) + "|\(tone.key)"
        if let hit = backdrops[key] { return hit }
        let image = await Task.detached(priority: .utility) { MusicBackdrop.render(from: data, tone: tone) }.value
        if let image {
            if backdrops.count > 4 { backdrops = [:] }
            backdrops[key] = image
        }
        return image
    }

    nonisolated static func thumbnail(from data: Data, maxPixels: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, maxPixels),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

/// A soft, dark (or light, on light themes) wash of the cover for the top of the Music tab.
/// Blur, toning, edge fade and scrim are all baked into one small bitmap, so nothing re-renders live.
nonisolated enum MusicBackdrop {
    /// What the backdrop must stay inside so the page's inks keep 4.5:1 over it.
    struct Tone: Equatable, Sendable {
        var isLight: Bool
        /// Relative luminance the toned pixels may not pass (dark: ceiling, light: floor).
        var luminanceBound: Double

        var key: String { "\(isLight ? "l" : "d")\(Int(luminanceBound * 1000))" }

        /// Derives the bound from the page's inks: the weakest ink must keep `minimumContrast` over the backdrop.
        static func make(isLight: Bool, inkLuminances: [Double]) -> Tone {
            let margin = 4.8
            if isLight {
                let darkest = inkLuminances.max() ?? 0
                return Tone(isLight: true, luminanceBound: min(1, margin * (darkest + 0.05) - 0.05))
            }
            let dimmest = inkLuminances.min() ?? 1
            return Tone(isLight: false, luminanceBound: max(0, (dimmest + 0.05) / margin - 0.05))
        }
    }

    static let width = 64
    static let height = 40
    static let blurRadius = 5

    static func render(from data: Data, tone: Tone) -> CGImage? {
        guard let thumb = ArtworkCache.thumbnail(from: data, maxPixels: 96) else { return nil }
        let bytesPerRow = width * 4
        var buffer = [UInt8](repeating: 0, count: height * bytesPerRow)
        let space = CGColorSpaceCreateDeviceRGB()
        let drew: Bool = buffer.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .high
            // Aspect-fill the cover into the wide backdrop.
            let scale = max(CGFloat(width) / CGFloat(thumb.width), CGFloat(height) / CGFloat(thumb.height))
            let w = CGFloat(thumb.width) * scale, h = CGFloat(thumb.height) * scale
            ctx.draw(thumb, in: CGRect(x: (CGFloat(width) - w) / 2, y: (CGFloat(height) - h) / 2, width: w, height: h))
            return true
        }
        guard drew else { return nil }

        var rgb = stride(from: 0, to: buffer.count, by: 4).map { (i: Int) -> ArtworkTint.RGB in
            ArtworkTint.RGB(r: Double(buffer[i]) / 255, g: Double(buffer[i + 1]) / 255, b: Double(buffer[i + 2]) / 255)
        }
        rgb = blurred(rgb)
        for y in 0..<height {
            for x in 0..<width {
                let c = toned(rgb[y * width + x], tone: tone)
                let a = alpha(x: x, y: y)
                let i = (y * width + x) * 4
                buffer[i] = UInt8((c.r * a * 255).rounded())
                buffer[i + 1] = UInt8((c.g * a * 255).rounded())
                buffer[i + 2] = UInt8((c.b * a * 255).rounded())
                buffer[i + 3] = UInt8((a * 255).rounded())
            }
        }
        return buffer.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }
    }

    // MARK: - Pure maths

    /// Warm hues lose most of their saturation (amber means "needs you"), then the pixel is pushed inside the tone's luminance bound.
    static func toned(_ c: ArtworkTint.RGB, tone: Tone) -> ArtworkTint.RGB {
        var hsb = ArtworkTint.hsb(of: c)
        if ArtworkTint.warmHueRange.contains(hsb.h) { hsb.s *= 0.2 }
        hsb.s = min(hsb.s, 0.7)
        var out = ArtworkTint.rgb(from: hsb)
        if tone.isLight {
            // Lighten toward white.
            let base = out
            var t = 0.0
            while ArtworkTint.relativeLuminance(out) < tone.luminanceBound, t < 1 {
                t = min(1, t + 0.02)
                out = ArtworkTint.RGB(r: base.r + (1 - base.r) * t, g: base.g + (1 - base.g) * t, b: base.b + (1 - base.b) * t)
            }
        } else {
            while ArtworkTint.relativeLuminance(out) > tone.luminanceBound, out.r + out.g + out.b > 0.001 {
                out = ArtworkTint.RGB(r: out.r * 0.92, g: out.g * 0.92, b: out.b * 0.92)
            }
        }
        return out
    }

    /// Fades in over the first ~16 pt (of the 230 pt backdrop) so there is no hard seam under the tab row.
    static let topFade = 16.0 / 230

    /// Fading in at the top, opaque, then fading to nothing by the bottom, with soft left and right edges.
    static func alpha(x: Int, y: Int) -> Double {
        let t = Double(y) / Double(height - 1)
        let vertical = smoothstep(t / topFade) * (t < 0.3 ? 1 : 1 - smoothstep((t - 0.3) / 0.7))
        let u = Double(x) / Double(width - 1)
        let edge = min(u, 1 - u) / 0.18
        return vertical * smoothstep(min(1, edge))
    }

    private static func smoothstep(_ t: Double) -> Double { let c = min(1, max(0, t)); return c * c * (3 - 2 * c) }

    /// Two box-blur passes in each direction.
    static func blurred(_ pixels: [ArtworkTint.RGB]) -> [ArtworkTint.RGB] {
        var out = pixels
        for _ in 0..<2 {
            out = boxPass(out, horizontal: true)
            out = boxPass(out, horizontal: false)
        }
        return out
    }

    private static func boxPass(_ src: [ArtworkTint.RGB], horizontal: Bool) -> [ArtworkTint.RGB] {
        var dst = src
        let r = blurRadius
        for y in 0..<height {
            for x in 0..<width {
                var sum = (0.0, 0.0, 0.0), n = 0.0
                for k in -r...r {
                    let xx = horizontal ? min(width - 1, max(0, x + k)) : x
                    let yy = horizontal ? y : min(height - 1, max(0, y + k))
                    let p = src[yy * width + xx]
                    sum.0 += p.r; sum.1 += p.g; sum.2 += p.b; n += 1
                }
                dst[y * width + x] = ArtworkTint.RGB(r: sum.0 / n, g: sum.1 / n, b: sum.2 / n)
            }
        }
        return dst
    }
}
