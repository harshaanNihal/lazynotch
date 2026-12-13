import SwiftUI

enum Motion {
    static func press(_ style: MotionStyle, reduceMotion: Bool) -> Animation? {
        guard let damping = damping(style, reduceMotion, lively: 0.72) else { return nil }
        return .interactiveSpring(response: 0.16, dampingFraction: damping, blendDuration: 0.04)
    }

    static func select(_ style: MotionStyle, reduceMotion: Bool) -> Animation? {
        damping(style, reduceMotion, lively: 0.82).map { .spring(response: 0.32, dampingFraction: $0) }
    }

    static func pop(_ style: MotionStyle, reduceMotion: Bool) -> Animation? {
        damping(style, reduceMotion, lively: 0.68).map { .spring(response: 0.42, dampingFraction: $0) }
    }

    /// The one rule for "hold still": Reduce Motion, the Still theme, or a panel nobody can see.
    static func holds(_ style: MotionStyle, reduceMotion: Bool, isAnimationPaused: Bool) -> Bool {
        reduceMotion || style == .still || isAnimationPaused
    }

    static func damping(_ style: MotionStyle, reduceMotion: Bool) -> Double? {
        damping(style, reduceMotion, lively: 0.82)
    }

    private static func damping(_ style: MotionStyle, _ reduceMotion: Bool, lively: Double) -> Double? {
        if reduceMotion { return nil }
        switch style {
        case .lively: return lively
        case .calm: return 1.0
        case .still: return nil
        }
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        PressedLabel(configuration: configuration)
    }

    struct PressedLabel: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        /// True while Full Keyboard Access (or Tab) has this button focused.
        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.onBand) private var onBand
        @Environment(\.buttonFocusRing) private var showsFocusRing
        @Environment(\.focusRingIsCircular) private var circularRing
        @State private var isHovered = false

        var body: some View {
            let style = ThemeStore.shared.resolved.motion
            let animation = Motion.press(style, reduceMotion: reduceMotion)
            configuration.label
                .scaleEffect(configuration.isPressed && animation != nil ? 0.97 : 1)
                .brightness(configuration.isPressed ? 0.035 : (isHovered && isEnabled ? 0.05 : 0))
                .onHover { isHovered = $0 }
                .overlay {
                    // A ring, not a bar, so circular buttons and cards read as focused too.
                    if isFocused && showsFocusRing {
                        let ink = onBand ? ThemeStore.shared.resolved.palette.bandInk : TerminalColors.primaryText
                        if circularRing {
                            Circle().strokeBorder(ink, lineWidth: 2)
                        } else {
                            RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(ink, lineWidth: 2)
                        }
                    }
                }
                .animation(animation, value: configuration.isPressed)
        }
    }
}

extension EnvironmentValues {
    /// True for controls drawn on the black band, where the panel's ink can be dark (Daylight).
    @Entry var onBand = false
    /// Off inside a focusable group (the page tabs): `isFocused` is the group's focus, so every button would ring at once.
    @Entry var buttonFocusRing = true
    /// Round buttons (the panel header) draw their focus ring as a circle, not a rounded square.
    @Entry var focusRingIsCircular = false
}
