import SwiftUI

extension ThemePack {
    /// Linen: warm linen paper, plum-black ink, orchid beads ringed in ink. Light twin of Velvet.
    /// Status inks are the Increase Contrast fallbacks (needsYouInk #784B00, fault #A7191F) so the pack holds 4.5 on its lifted well.
    static let linen: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        let bandBlack = hex(0, 0, 0)
        let ground = hex(244, 239, 230)                // #F4EFE6
        let well = hex(232, 224, 211)                  // #E8E0D3
        let inkPrimary = hex(36, 26, 40)               // #241A28
        let inkSecondary = hex(89, 76, 94)             // #594C5E
        let inkDim = hex(113, 99, 118)                 // #716376
        let slateDeep = hex(183, 171, 185)             // #B7ABB9
        let orchid = hex(245, 176, 236)                // #F5B0EC, AccentChoice.orchid.fill
        let amber = hex(255, 180, 84)                  // #FFB454 reserved amber (fill only)

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: hex(108, 94, 112),             // #6C5E70
            slateDeep: slateDeep,
            aliveFill: orchid,
            aliveInk: hex(143, 36, 128),               // #8F2480
            needsYouFill: amber,
            needsYouInk: hex(120, 75, 0),              // #784B00
            fault: hex(167, 25, 31),                   // #A7191F
            onAccent: inkPrimary,
            onBubble: hex(242, 232, 243),              // #F2E8F3
            avatarRing: inkPrimary,
            panelTop: ground,
            panelMid: ground,
            panelBottom: ground,
            panelTopLocation: nil,
            bandInk: hex(242, 232, 243),               // #F2E8F3
            bandInkSecondary: hex(191, 174, 195),      // #BFAEC3
            bandWell: hex(43, 29, 48),                 // #2B1D30
            bandAlive: orchid,
            bandNeedsYou: amber,
            bandSlate: hex(132, 118, 137),             // #847689
            bandSlateDeep: hex(82, 63, 88),            // #523F58
            bandOnAccent: hex(28, 17, 31),             // #1C111F
            bandFault: hex(255, 107, 107),             // #FF6B6B
            claudeTone: night.claudeTone,
            claudeToneDeep: night.claudeToneDeep,
            claudeChartShades: night.claudeChartShades,
            codexTone: night.codexTone,
            codexToneDeep: night.codexToneDeep,
            codexChartShades: night.codexChartShades,
            devinTone: night.devinTone,
            devinToneDeep: night.devinToneDeep,
            devinChartShades: night.devinChartShades,
            // Daylight's raw secondary tones; tunedSecondaryTones re-tunes them for this ground.
            planMode: Color(red: 0.12, green: 0.48, blue: 0.44),
            acceptEdits: Color(red: 0.43, green: 0.26, blue: 0.76),
            autoMode: inkSecondary,
            bypassPermissions: Color(red: 0.72, green: 0.16, blue: 0.28),
            gitBranch: Color(red: 0.12, green: 0.45, blue: 0.56),
            pullRequest: Color(red: 0.10, green: 0.48, blue: 0.33),
            iMessageBlue: night.iMessageBlue,
            promptBubbleFill: night.promptBubbleFill,
            promptBubbleInk: hex(242, 232, 243),
            bubbleLink: Color(red: 11.0 / 255.0, green: 101.0 / 255.0, blue: 114.0 / 255.0),
            green: Color(red: 0.15, green: 0.47, blue: 0.22),
            claudeOrange: night.claudeOrange,
            chipWarm: Color(red: 0.72, green: 0.18, blue: 0.28),
            chipBlue: Color(red: 0.18, green: 0.38, blue: 0.78),
            chipScript: Color(red: 0.34, green: 0.46, blue: 0.08),
            chipGreen: Color(red: 0.15, green: 0.47, blue: 0.22),
            chipCyan: Color(red: 0.10, green: 0.45, blue: 0.52)
        ).tunedSecondaryTones(tint: inkPrimary, share: 0.14)

        return ThemePack(
            id: "linen",
            displayName: "Linen",
            accentLabel: String(localized: "Orchid"),
            momentsLabel: String(localized: "Leaf light · linen grain"),
            palette: palette,
            typography: ThemeTypography(design: .serif, customFamily: nil),
            avatar: .orb,
            corners: .soft,
            motion: .calm,
            glow: .off,
            colorScheme: .light,
            twinId: "velvet",
            backdrop: .paperGrain,
            material: .stitched
        )
    }()
}
