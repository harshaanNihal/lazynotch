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

        var body: some View {
            let style = ThemeStore.shared.resolved.motion
            let animation = Motion.press(style, reduceMotion: reduceMotion)
            configuration.label
                .scaleEffect(configuration.isPressed && animation != nil ? 0.97 : 1)
                .brightness(configuration.isPressed ? 0.035 : 0)
                .overlay(alignment: .bottom) {
                    if isFocused { Rectangle().fill(TerminalColors.primaryText).frame(height: 2) }
                }
                .animation(animation, value: configuration.isPressed)
        }
    }
}
