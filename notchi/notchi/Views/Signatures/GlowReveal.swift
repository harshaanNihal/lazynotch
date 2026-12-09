import SwiftUI

private struct GlowRevealKey: EnvironmentKey {
    static let defaultValue = 1.0
}

extension EnvironmentValues {
    /// Night's panel-open reveal progress: 0 while the glows are still covered, 1 once every glow is up.
    var glowReveal: Double {
        get { self[GlowRevealKey.self] }
        set { self[GlowRevealKey.self] = newValue }
    }
}

/// Hands each interpolated frame of the reveal to the creatures; an environment value alone would jump to its end.
struct GlowRevealModifier: ViewModifier, Animatable {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.glowReveal, progress)
    }
}
