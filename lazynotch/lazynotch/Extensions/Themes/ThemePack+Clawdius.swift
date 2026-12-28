import SwiftUI

extension ThemePack {
    /// Clawdius: the moment layout, inspired by omarchy-clawdius (MIT, cybercivizen). Not affiliated with it or with Anthropic.
    static let clawdius: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.dark(
            ground: hex(14, 12, 11),            // #0E0C0B, warm near-black
            well: hex(29, 26, 24),              // #1D1A18, the cards
            inkPrimary: hex(245, 238, 230),     // #F5EEE6
            inkSecondary: hex(190, 178, 166),   // #BEB2A6
            inkDim: hex(122, 111, 101),         // #7A6F65
            inkDimText: hex(161, 149, 137),     // #A19589
            slateDeep: hex(106, 96, 87),        // #6A6057
            alive: hex(94, 201, 122),           // #5EC97A: its orange sits on our needs-you amber, so working takes its green
            fault: hex(255, 107, 107)           // #FF6B6B
        )
        palette.promptBubbleFill = palette.well

        return ThemePack(
            id: "clawdius",
            displayName: "Clawdius",
            accentLabel: String(localized: "Tide green"),
            momentsLabel: String(localized: "Moments · limits · three looks"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil),
            avatar: .dot,
            corners: .round,
            motion: .lively,
            glow: .soft,
            colorScheme: nil,
            twinId: "clawdius-light",
            moments: [],
            mascot: .crab,
            layout: .moment,
            inspiration: URL(string: "https://github.com/cybercivizen/omarchy-clawdius"),
            material: .outline,
            dropsAlertCards: true
        )
    }()
}
