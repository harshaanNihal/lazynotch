import SwiftUI

/// Column-level moments of the flock strip that play when an agent starts needing you.
enum FlockMoment {
    static let rakeCount = 3
    static let rakeStagger = 0.12
    static let rakeDuration = 0.9

    /// Fern: thin amber arcs spread along the ground line, once per transition into needs-you.
    static func rakes(from old: PetMood, to new: PetMood, packId: String) -> Bool {
        packId == ThemePack.fern.id && old != .needsYou && new == .needsYou
    }

    /// Daylight: the needs-you orb casts a soft shadow that stays on the baseline while the orb lifts.
    static func liftsShadow(packId: String) -> Bool {
        packId == ThemePack.daylight.id
    }

    static var rakeTotal: Double { rakeStagger * Double(rakeCount - 1) + rakeDuration }
}

/// A flattened ellipse centred on the baseline, trimmed to its upper half; `k` is its scale from the 10 x 2.6pt start.
private struct RakeArc: Shape {
    var k: Double

    var animatableData: Double {
        get { k }
        set { k = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: rect.midX - 10 * k, y: rect.midY - 2.6 * k, width: 20 * k, height: 5.2 * k))
            .trimmedPath(from: 0.5, to: 1)
    }
}

private struct RakeFrame {
    var k = 0.7
    var opacity = 0.0
}

/// Fern's raked arcs: each spreads 0.7x to 2.5x and fades, staggered, with the stroke held at 1.4pt.
struct RakedArcs: View {
    let color: Color

    var body: some View {
        ZStack {
            ForEach(0..<FlockMoment.rakeCount, id: \.self) { index in
                let delay = FlockMoment.rakeStagger * Double(index)
                KeyframeAnimator(initialValue: RakeFrame()) { frame in
                    RakeArc(k: frame.k)
                        .stroke(color, lineWidth: 1.4)
                        .opacity(frame.opacity)
                } keyframes: { _ in
                    KeyframeTrack(\.k) {
                        LinearKeyframe(0.7, duration: delay)
                        LinearKeyframe(2.5, duration: FlockMoment.rakeDuration, timingCurve: .easeOut)
                    }
                    KeyframeTrack(\.opacity) {
                        LinearKeyframe(0, duration: delay)
                        MoveKeyframe(0.9)
                        LinearKeyframe(0, duration: FlockMoment.rakeDuration, timingCurve: .easeOut)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
