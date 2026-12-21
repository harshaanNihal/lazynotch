import AppKit
import SwiftUI

/// Decorative synthesized equaliser bars. No audio is analysed: heights come from seeded noise and a 2 Hz pulse.
///
/// The bars are Core Animation layers with one looping stepped animation each, so the render server ticks them and the app
/// does no work per frame (a SwiftUI timeline re-laid the whole panel on every tick). Heights step at `framesPerSecond`.
struct SynthVisualizer: View {
    /// The most the bars may tick anywhere: the closed notch asks for 8, the island 12.
    static let maxFramesPerSecond = 12.0
    /// Length of the looping animation, in seconds.
    static let loopSeconds = 4.0

    let barCount: Int
    let tint: Color
    let isPlaying: Bool
    let seed: UInt64
    var spacing: CGFloat = 2
    /// Frames per second, capped at `maxFramesPerSecond`.
    var framesPerSecond: Double = 12

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    private static let pausedOpacity = 0.5
    private static let minLevel = 0.25

    private var fps: Double { max(1, min(framesPerSecond, Self.maxFramesPerSecond)) }

    var body: some View {
        let still = reduceMotion || ThemeStore.shared.resolved.motion == .still
        // Frozen (paused, Still, hidden): one varied frame, never a flat row of identical bars.
        let frozen = still || !isPlaying || isAnimationPaused
        SynthBarsLayerView(barCount: barCount, color: NSColor(tint), seed: seed, spacing: spacing, fps: fps, animated: !frozen)
            .opacity(isPlaying ? 1 : Self.pausedOpacity)
            .accessibilityHidden(true)
    }

    /// One bar's heights (0...1) for each step of the loop, plus the hold-and-jump keyframes that make them step.
    static func stepLevels(bar: Int, seed: UInt64, fps: Double) -> [Double] {
        let steps = Int((loopSeconds * fps).rounded())
        return (0..<steps).map { step in
            let time = Double(step) / fps
            let pulse = 0.5 + 0.5 * sin(2 * .pi * 2 * time - Double(bar) * 0.3)
            return level(bar: bar, time: time, seed: seed, pulse: pulse)
        }
    }

    /// Each level is held for its whole step, then the next one takes over (linear interpolation between two equal values is flat).
    static func steppedKeyframes(_ levels: [Double]) -> (values: [Double], keyTimes: [Double]) {
        let n = Double(levels.count)
        var values: [Double] = [], times: [Double] = []
        for (i, level) in levels.enumerated() {
            values += [level, level]
            times += [Double(i) / n, i == levels.count - 1 ? 1 : (Double(i + 1) / n) - 0.0001]
        }
        return (values, times)
    }

    static func frozenLevel(bar: Int, seed: UInt64) -> Double { level(bar: bar, time: 0, seed: seed, pulse: 0.5) }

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

private struct SynthBarsLayerView: NSViewRepresentable {
    let barCount: Int
    let color: NSColor
    let seed: UInt64
    let spacing: CGFloat
    let fps: Double
    let animated: Bool

    func makeNSView(context: Context) -> SynthBarsNSView { SynthBarsNSView() }

    func updateNSView(_ view: SynthBarsNSView, context: Context) {
        view.configure(barCount: barCount, color: color, seed: seed, spacing: spacing, fps: fps, animated: animated)
    }
}

private final class SynthBarsNSView: NSView {
    private var bars: [CALayer] = []
    private var config: [AnyHashable] = []
    private var barCount = 0, seed: UInt64 = 0, fps = 12.0, spacing: CGFloat = 2, animated = false

    override var isFlipped: Bool { false }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) { fatalError() }

    func configure(barCount: Int, color: NSColor, seed: UInt64, spacing: CGFloat, fps: Double, animated: Bool) {
        let key: [AnyHashable] = [barCount, color, seed, spacing, fps, animated]
        guard key != config else { return }
        config = key
        self.barCount = barCount; self.seed = seed; self.spacing = spacing; self.fps = fps; self.animated = animated
        if bars.count != barCount {
            bars.forEach { $0.removeFromSuperlayer() }
            bars = (0..<barCount).map { _ in
                let bar = CALayer()
                bar.anchorPoint = CGPoint(x: 0.5, y: 0)
                layer?.addSublayer(bar)
                return bar
            }
        }
        effectiveAppearance.performAsCurrentDrawingAppearance {
            for bar in bars { bar.backgroundColor = color.cgColor }
        }
        applyLayout()
    }

    override func layout() {
        super.layout()
        applyLayout()
    }

    private func applyLayout() {
        guard barCount > 0, bounds.width > 0, bounds.height > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let count = CGFloat(barCount)
        let width = max(1, (bounds.width - spacing * (count - 1)) / count)
        let full = bounds.height
        for (index, bar) in bars.enumerated() {
            bar.removeAllAnimations()
            bar.cornerRadius = min(width / 2, 2)
            let x = CGFloat(index) * (width + spacing)
            bar.position = CGPoint(x: x + width / 2, y: 0)
            let frozen = SynthVisualizer.frozenLevel(bar: index, seed: seed)
            bar.bounds = CGRect(x: 0, y: 0, width: width, height: full * frozen)
            guard animated else { continue }
            let levels = SynthVisualizer.stepLevels(bar: index, seed: seed, fps: fps)
            let frames = SynthVisualizer.steppedKeyframes(levels)
            let animation = CAKeyframeAnimation(keyPath: "bounds.size.height")
            animation.values = frames.values.map { full * $0 }
            animation.keyTimes = frames.keyTimes.map { NSNumber(value: $0) }
            animation.calculationMode = .linear
            animation.duration = SynthVisualizer.loopSeconds
            animation.repeatCount = .infinity
            animation.isRemovedOnCompletion = false
            bar.add(animation, forKey: "steps")
        }
    }
}
