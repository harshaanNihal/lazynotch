import SwiftUI

/// NotchDeck's night palette: a black band continuing the hardware notch into a night field,
/// lime glow for live agents, and amber kept strictly for an agent that needs you.
enum NightPalette {
    static var ground: Color { ThemeStore.shared.resolved.palette.ground }
    static var well: Color { ThemeStore.shared.resolved.palette.well }
    static var glow: Color { ThemeStore.shared.resolved.palette.aliveFill }
    static var glowInk: Color { ThemeStore.shared.resolved.palette.aliveInk }
    static var needsYou: Color { ThemeStore.shared.resolved.palette.needsYouFill }
    static var slate: Color { ThemeStore.shared.resolved.palette.inkDim }
    static var slateDeep: Color { ThemeStore.shared.resolved.palette.slateDeep }
    static var ink: Color { ThemeStore.shared.resolved.palette.inkPrimary }

    static func panelBackground(bandHeight: CGFloat, panelHeight: CGFloat) -> LinearGradient {
        ThemeStore.shared.resolved.palette.panelBackground(bandHeight: bandHeight, panelHeight: panelHeight)
    }
}
