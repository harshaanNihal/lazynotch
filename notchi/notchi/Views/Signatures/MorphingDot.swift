import SwiftUI

/// A disc with a centred hole; `hole` is the hole's radius as a fraction of the disc's (0 solid, about 0.7 a ring).
struct MorphDotShape: Shape {
    var hole: CGFloat

    var animatableData: CGFloat {
        get { hole }
        set { hole = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(ellipseIn: rect)
        // A lively spring overshoots past solid or past the ring; clamp so it never inverts.
        let k = min(max(hole, 0), 0.95)
        if k > 0.001 {
            path.addEllipse(in: rect.insetBy(dx: rect.width * (1 - k) / 2, dy: rect.height * (1 - k) / 2))
        }
        return path
    }
}

/// Minimal Mono's dot: a mood change thickens or hollows the ring on `select`, while the colour cuts at frame 0.
struct MorphingDot: View {
    let color: Color
    let hole: CGFloat
    let motion: MotionStyle
    let reduceMotion: Bool

    var body: some View {
        // The colour is its own layer with animation stripped, so it never passes through near-amber.
        color
            .transaction { $0.animation = nil }
            .mask {
                MorphDotShape(hole: hole)
                    .fill(style: FillStyle(eoFill: true))
                    .animation(Motion.select(motion, reduceMotion: reduceMotion), value: hole)
            }
    }
}
