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
        .opacity(opacity)
        .padding(-Self.bleed)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
