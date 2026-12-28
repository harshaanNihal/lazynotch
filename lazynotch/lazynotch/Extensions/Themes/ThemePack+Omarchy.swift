import SwiftUI

extension ThemePack {
    /// Omarchy: the focus-card layout, inspired by omarchy-agent-notch (MIT, myzk). Not affiliated with Omarchy.
    static let omarchy: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.dark(
            ground: hex(10, 10, 13),            // #0A0A0D
            well: hex(24, 25, 30),              // #18191E, one step up: the cards
            inkPrimary: hex(238, 242, 250),     // #EEF2FA
            inkSecondary: hex(168, 175, 190),   // #A8AFBE
            inkDim: hex(104, 111, 128),         // #686F80
            inkDimText: hex(143, 150, 168),     // #8F96A8
            slateDeep: hex(92, 98, 114),        // #5C6272
            alive: hex(61, 214, 160),           // #3DD6A0: its blue sits between Codex's and Antigravity's, so working takes its mint
            fault: hex(255, 107, 107)           // #FF6B6B
        )
        palette.promptBubbleFill = palette.well

        return ThemePack(
            id: "omarchy",
            displayName: "Omarchy",
            accentLabel: String(localized: "Mint"),
            momentsLabel: String(localized: "Focus card · alert cards"),
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: nil),
            avatar: .dot,
            corners: .round,
            motion: .lively,
            glow: .soft,
            colorScheme: nil,
            twinId: nil,
            moments: [],
            mascot: .faceOrb,
            inspiration: URL(string: "https://github.com/GNSB/omarchy-agent-notch"),
            material: .outline,
            dropsAlertCards: true,
            showsOthersInEar: true
        )
    }()
}
