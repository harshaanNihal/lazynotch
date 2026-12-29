import SwiftUI

/// What a pack effect is told. `animates` is false under Reduce Motion, the Still motion style, a hidden panel
/// and offscreen previews: draw the resting frame, with no clock.
struct ThemeEffectContext {
    let theme: ResolvedTheme
    let animates: Bool
}

/// A pack's own drawing in a slot a shared view hosts. Two effects are the same effect when their ids match.
struct ThemeEffect: Equatable, Sendable {
    let id: String
    let body: @MainActor @Sendable (ThemeEffectContext) -> AnyView

    init<V: View>(id: String, @ViewBuilder body: @escaping @MainActor @Sendable (ThemeEffectContext) -> V) {
        self.id = id
        self.body = { AnyView(body($0)) }
    }

    func faded(_ strength: Double) -> ThemeEffect {
        guard strength < 1 else { return self }
        return ThemeEffect(id: "\(id)@\(strength)") { body($0).opacity(strength) }
    }

    nonisolated static func == (a: ThemeEffect, b: ThemeEffect) -> Bool { a.id == b.id }
}

/// The expanded panel's ground: the pack's field, then the pack's backdrop below the band.
struct PanelGround: View {
    let theme: ResolvedTheme
    let bandHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    var body: some View {
        ZStack(alignment: .top) {
            GeometryReader { proxy in
                theme.palette.panelBackground(bandHeight: bandHeight, panelHeight: proxy.size.height)
            }
            if let backdrop = theme.backdrop {
                let animates = !Motion.holds(theme.motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused)
                backdrop.body(ThemeEffectContext(theme: theme, animates: animates))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()                      // clip first, then pad: nothing reaches the band
                    .padding(.top, bandHeight)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }
}
