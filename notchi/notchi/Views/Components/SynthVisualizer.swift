import SwiftUI

/// Decorative synthesized equaliser bars. No audio is analysed: heights come from seeded noise and a 2 Hz pulse.
struct SynthVisualizer: View {
    /// The most the bars may tick anywhere: the closed notch asks for 8, the island 12.
    static let maxFramesPerSecond = 12.0

    let barCount: Int
    let tint: Color
    let isPlaying: Bool
    let seed: UInt64
    var spacing: CGFloat = 2
    /// Frames per second, capped at `maxFramesPerSecond`. Heights step at this rate instead of gliding.
    var framesPerSecond: Double = 12

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    private static let pausedOpacity = 0.5
    private static let minLevel = 0.25

    private var fps: Double { max(1, min(framesPerSecond, Self.maxFramesPerSecond)) }

    var body: some View {
        let still = reduceMotion || ThemeStore.shared.resolved.motion == .still
        let frozen = still || !isPlaying || isAnimationPaused
        TimelineView(.animation(minimumInterval: 1.0 / fps, paused: frozen)) { context in
            // Quantised so each frame is a clean step.
            let time = (context.date.timeIntervalSinceReferenceDate * fps).rounded(.down) / fps
            Canvas { gc, size in
                draw(into: gc, size: size, time: time, animated: !frozen)
            }
        }
        .opacity(isPlaying ? 1 : Self.pausedOpacity)
        .accessibilityHidden(true)
    }

    private func draw(into gc: GraphicsContext, size: CGSize, time: Double, animated: Bool) {
        guard barCount > 0, size.width > 0, size.height > 0 else { return }
        let count = CGFloat(barCount)
        let barWidth = max(1, (size.width - spacing * (count - 1)) / count)
        for bar in 0..<barCount {
            // Frozen (paused, Still, hidden): one varied frame, never a flat row of identical bars.
            let level: Double
            if animated {
                let pulse = 0.5 + 0.5 * sin(2 * .pi * 2 * time - Double(bar) * 0.3)
                level = Self.level(bar: bar, time: time, seed: seed, pulse: pulse)
            } else {
                level = Self.level(bar: bar, time: 0, seed: seed, pulse: 0.5)
            }
            let height = size.height * CGFloat(level)
            let x = CGFloat(bar) * (barWidth + spacing)
            let rect = CGRect(x: x, y: size.height - height, width: barWidth, height: height)
            let path = Path(roundedRect: rect, cornerRadius: min(barWidth / 2, 2))
            gc.fill(path, with: .color(tint))
        }
    }

    /// Stable across launches (FNV-1a), unlike `hashValue`.
    static func seed(for text: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }

    // MARK: - Pure maths

    /// Bar height as a fraction of full height, between `minLevel` and 1.
    static func level(bar: Int, time: Double, seed: UInt64, pulse: Double) -> Double {
        let noise = valueNoise(x: Double(bar) * 0.6, y: time * 1.2, seed: seed)
        let mixed = min(1, max(0, noise * 0.8 + pulse * 0.2))
        return minLevel + (1 - minLevel) * mixed
    }

    /// Smooth 2D value noise in 0...1, deterministic for a given seed.
    static func valueNoise(x: Double, y: Double, seed: UInt64) -> Double {
        let x0 = floor(x), y0 = floor(y)
        let fx = smooth(x - x0), fy = smooth(y - y0)
        let i = Int(x0), j = Int(y0)
        let a = lattice(i, j, seed), b = lattice(i + 1, j, seed)
        let c = lattice(i, j + 1, seed), d = lattice(i + 1, j + 1, seed)
        return lerp(lerp(a, b, fx), lerp(c, d, fx), fy)
    }

    private static func lattice(_ i: Int, _ j: Int, _ seed: UInt64) -> Double {
        unitHash(seed ^ (UInt64(bitPattern: Int64(i)) &* 0x9E37_79B9_7F4A_7C15) ^ (UInt64(bitPattern: Int64(j)) &* 0xC2B2_AE3D_27D4_EB4F))
    }

    /// SplitMix64 finaliser mapped to 0...1.
    private static func unitHash(_ x: UInt64) -> Double {
        var z = x &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }

    private static func smooth(_ t: Double) -> Double { t * t * (3 - 2 * t) }
    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
}
