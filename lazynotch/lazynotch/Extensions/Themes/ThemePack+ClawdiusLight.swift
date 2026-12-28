import SwiftUI

extension ThemePack {
    /// Clawdius Light: the same layout on warm paper.
    static let clawdiusLight: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.light(
            ground: hex(250, 247, 242),         // #FAF7F2
            well: hex(239, 233, 224),           // #EFE9E0, the cards
            inkPrimary: hex(38, 31, 25),        // #261F19
            inkSecondary: hex(84, 73, 62),      // #54493E
            inkDim: hex(116, 104, 92),          // #74685C
            inkDimText: hex(98, 87, 76),        // #62574C
            slateDeep: hex(134, 121, 108),      // #86796C
            alive: hex(94, 201, 122),           // #5EC97A, as in Clawdius
            aliveInk: hex(16, 92, 42),          // #105C2A
            needsYouInk: hex(110, 68, 0),       // #6E4400
            fault: hex(158, 24, 30),            // #9E181E
            band: ThemePack.clawdius.palette
        )
        palette.promptBubbleFill = palette.well
        palette.promptBubbleInk = palette.inkPrimary

        return ThemePack(
            id: "clawdius-light",
            displayName: "Clawdius Light",
            accentLabel: String(localized: "Tide green"),
            momentsLabel: String(localized: "Moments · limits · three looks"),
            palette: palette,
            typography: ThemePack.clawdius.typography,
            avatar: .dot,
            corners: .round,
            motion: .lively,
            glow: .off,
            colorScheme: .light,
            twinId: "clawdius",
            moments: [],
            mascot: .crab,
            layout: .moment,
            inspiration: URL(string: "https://github.com/cybercivizen/omarchy-clawdius"),
            material: .outline,
            dropsAlertCards: true
        )
    }()
}
