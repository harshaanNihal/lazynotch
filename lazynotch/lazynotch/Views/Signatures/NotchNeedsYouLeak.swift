import SwiftUI

/// Night only: when an agent starts needing you with the panel closed, amber light leaks
/// along the underside of the notch, strongest under the ear that shows that creature.
enum NotchNeedsYouLeak {
    static let hold = 1.2

    /// Fires on a rise in the needs-you count while the panel is closed.
    static func shouldFire(previous: Int, current: Int, expanded: Bool) -> Bool {
        !expanded && current > previous
    }

    /// Reduce Motion and `still` keep a steady faint edge instead of the swell.
    static func steadyOpacity(count: Int, expanded: Bool) -> Double {
        count > 0 && !expanded ? 0.4 : 0
    }

    /// How much of the leak the ear's own side keeps against the far side. Close enough that the two falloffs read alike
    /// about the notch's centre; the near ear is still the brighter.
    static let farSideWeight = 0.5

    /// The mask's opacity under the left and right ends of the band.
    static func sideWeights(_ side: NotchEarSide) -> (left: Double, right: Double) {
        (side == .right ? farSideWeight : 1, side == .left ? farSideWeight : 1)
    }

    static func isEnabled(_ theme: ResolvedTheme) -> Bool {
        theme.moments.contains(.needsYouLeak) && theme.glow != .off
    }

    static func animates(_ theme: ResolvedTheme, reduceMotion: Bool) -> Bool {
        !reduceMotion && theme.motion != .still
    }
}

enum NotchEarSide: Equatable { case left, right, both }

struct NotchNeedsYouLeakView<S: Shape>: View {
    let shape: S
    let opacity: Double
    let side: NotchEarSide

    var body: some View {
        let weights = NotchNeedsYouLeak.sideWeights(side)
        NotchWakeGlow(shape: shape, opacity: opacity, color: ThemeStore.shared.resolved.palette.bandNeedsYou)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(weights.left), location: 0),
                        .init(color: .black.opacity(weights.left), location: 0.3),
                        .init(color: .black.opacity(weights.right), location: 0.7),
                        .init(color: .black.opacity(weights.right), location: 1),
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                // The glow bleeds past the band; a mask the band's own size would cut it off there.
                .padding(-NotchWakeGlow<S>.bleed)
            }
    }
}
