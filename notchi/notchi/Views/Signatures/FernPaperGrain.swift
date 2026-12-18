import SwiftUI

/// Fern and Linen: a faint paper-fibre grain over the paper or moss ground, never over the black band.
/// One small tileable image is generated once; nothing runs per frame.
enum FernPaperGrain {
    static let tile: CGImage? = makeTile(size: 128, seed: 0x5EED_F3A7)

    static func isEnabled(_ theme: ResolvedTheme) -> Bool {
        (theme.packId == ThemePack.fern.id || theme.packId == ThemePack.linen.id) && !ThemeStore.shared.increaseContrast
    }

    /// Horizontal fibres plus fine speckle, wrapped at the edges so tiles join seamlessly.
    static func makeTile(size: Int, seed: UInt64) -> CGImage? {
        var rng = SplitMix(seed: seed)
        var lift = [Float](repeating: 0, count: size * size)
        for _ in 0..<(size * 5) {
            let x = Int(rng.next() % UInt64(size)), y = Int(rng.next() % UInt64(size))
            let length = 6 + Int(rng.next() % 14)
            let amount = (Float(rng.next() % 1000) / 1000 - 0.5) * 2
            for i in 0..<length {
                lift[y * size + (x + i) % size] += amount * 0.7
            }
        }
        for i in lift.indices { lift[i] += (Float(rng.next() % 1000) / 1000 - 0.5) * 0.5 }
        // About ±1.5% lightness: white or black at up to 3% alpha, premultiplied.
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        for i in lift.indices {
            let v = max(-1, min(1, lift[i]))
            let alpha = UInt8(abs(v) * 0.03 * 255)
            let gray: UInt8 = v > 0 ? alpha : 0
            pixels[i * 4] = gray; pixels[i * 4 + 1] = gray; pixels[i * 4 + 2] = gray; pixels[i * 4 + 3] = alpha
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: size * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        )
    }
}

private struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

struct FernPaperGrainView: View {
    let bandHeight: CGFloat

    var body: some View {
        if let tile = FernPaperGrain.tile {
            Image(decorative: tile, scale: 1)
                .resizable(resizingMode: .tile)
                .padding(.top, bandHeight)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
