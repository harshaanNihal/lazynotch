import SwiftUI

extension ThemePack {
    /// Swiss Carbon: dark twin of Swiss Signal — architectural slate-carbon drafting board with crisp mineral ink,
    /// Signal Emerald accents, the Swiss mark creature, and hairline drafting rules.
    static let swissCarbon: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        let palette = ThemePalette.dark(
            ground: hex(17, 21, 30),            // #11151E, slate-carbon drafting board
            well: hex(28, 34, 48),              // #1C2230, recessed graphite card
            inkPrimary: hex(230, 234, 242),     // #E6EAF2, mineral white-blue (sat 0.050)
            inkSecondary: hex(170, 179, 198),   // #AAB3C6
            inkDim: hex(106, 117, 141),         // #6A758D, hairline rules
            inkDimText: hex(134, 145, 169),     // #8691A9, 5.77:1 on ground, 5.02:1 on well
            slateDeep: hex(94, 104, 128),       // #5E6880, >= 3.1:1 on ground and black
            alive: hex(0, 224, 131),            // #00E083, 155.1 deg Signal Emerald
            fault: hex(255, 100, 100)           // #FF6464, 0.0 deg red
        )

        return ThemePack(
            id: "swiss-carbon",
            displayName: "Swiss Carbon",
            accentLabel: String(localized: "Emerald"),
            momentsLabel: String(localized: "Crosshair · drafting grid"),
            palette: palette,
            typography: ThemePack.swissSignal.typography,
            avatar: .dot,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil,
            twinId: "swiss-signal",
            moments: [],
            backdrop: ThemePack.swissSignal.backdrop,
            creature: ThemePack.swissSignal.creature,
            framing: ThemePack.swissSignal.framing,
            material: .rule
        )
    }()
}
