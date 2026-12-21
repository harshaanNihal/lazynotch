import SwiftUI

/// Launch only: one lime firefly light blooms from under the closed notch and fades.
/// Lime means alive; the glow pools below the notch and fades out toward the menu bar,
/// so the screen edge never cuts it into bars.
struct NotchWakeGlow<S: Shape>: View {
    let shape: S
    let opacity: Double
    var color: Color = NightPalette.glow

    static var bleed: CGFloat { 26 }

    var body: some View {
        let outline = InsetShape(base: shape, inset: Self.bleed)
        ZStack {
            outline.stroke(color, lineWidth: 16).blur(radius: 13).opacity(0.5)
            outline.stroke(color, lineWidth: 3).blur(radius: 2.5).opacity(0.75)
        }
        .mask {
            ZStack {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .clear, location: 0.3),
                        .init(color: .black, location: 0.72),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                outline.fill(.black).blendMode(.destinationOut)
            }
            .compositingGroup()
        }
        // The frame is only `bleed` larger than the band on every side, and the window ends at its bottom edge:
        // fade to nothing across that margin so the glow never reaches a cut.
        .mask { Self.edgeFade }
        .opacity(opacity)
        .padding(-Self.bleed)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension NotchWakeGlow {
    /// Fully opaque from the band's edge inward, clear at the frame's edge on all four sides.
    static var edgeFade: some View {
        GeometryReader { geo in
            let stops = fadeStops(width: geo.size.width, bleed: bleed)
            let vertical = fadeStops(width: geo.size.height, bleed: bleed)
            LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
                .mask { LinearGradient(stops: vertical, startPoint: .top, endPoint: .bottom) }
        }
    }

    /// Clear at 0 and 1, black from `bleed` in. Locations are fractions of `width`.
    static func fadeStops(width: CGFloat, bleed: CGFloat) -> [Gradient.Stop] {
        let edge = min(bleed / max(width, 1), 0.5)
        return [
            .init(color: .clear, location: 0),
            .init(color: .black, location: edge),
            .init(color: .black, location: 1 - edge),
            .init(color: .clear, location: 1),
        ]
    }
}

/// Draws `base` inset, so a glow can bleed past the notch inside a larger frame.
private struct InsetShape<Base: Shape>: Shape {
    let base: Base
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        base.path(in: rect.insetBy(dx: inset, dy: inset))
    }
}
