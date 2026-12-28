import SwiftUI

extension ThemePack {
    /// Velvet: a reading room at night. Plum-black field, lilac-white ink, one orchid light.
    static let velvet: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        let ground = hex(28, 17, 31)                 // #1C111F
        let well = hex(43, 29, 48)                   // #2B1D30
        let inkPrimary = hex(242, 232, 243)          // #F2E8F3
        let inkSecondary = hex(191, 174, 195)        // #BFAEC3
        let inkDim = hex(132, 118, 137)              // #847689
        let slateDeep = hex(82, 63, 88)              // #523F58
        let orchid = AccentChoice.orchid.fill        // #F5B0EC
        let amber = Color(red: 1.0, green: 0.706, blue: 0.329)  // #FFB454 reserved amber
        let fault = hex(255, 107, 107)               // #FF6B6B

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: hex(160, 144, 166),          // #A090A6
            slateDeep: slateDeep,
            aliveFill: orchid,
            aliveInk: orchid,
            needsYouFill: amber,
            needsYouInk: amber,
            fault: fault,
            onAccent: ground,
            onBubble: inkPrimary,
            avatarRing: nil,
            panelTop: ground,
            panelMid: ground,
            panelBottom: ground,
            panelTopLocation: nil,
            bandInk: inkPrimary,
            bandInkSecondary: inkSecondary,
            bandWell: well,
            bandAlive: orchid,
            bandNeedsYou: amber,
            bandSlate: inkDim,
            bandSlateDeep: slateDeep,
            bandOnAccent: ground,
            bandFault: fault,
            claudeTone: night.claudeTone,
            claudeToneDeep: night.claudeToneDeep,
            claudeChartShades: night.claudeChartShades,
            codexTone: night.codexTone,
            codexToneDeep: night.codexToneDeep,
            codexChartShades: night.codexChartShades,
            devinTone: night.devinTone,
            devinToneDeep: night.devinToneDeep,
            devinChartShades: night.devinChartShades,
            planMode: night.planMode,
            acceptEdits: night.acceptEdits,
            autoMode: inkSecondary,
            bypassPermissions: night.bypassPermissions,
            gitBranch: night.gitBranch,
            pullRequest: night.pullRequest,
            iMessageBlue: night.iMessageBlue,
            promptBubbleFill: night.promptBubbleFill,
            promptBubbleInk: inkPrimary,
            bubbleLink: night.bubbleLink,
            green: night.green,
            claudeOrange: night.claudeOrange,
            chipWarm: night.chipWarm,
            chipBlue: night.chipBlue,
            chipScript: night.chipScript,
            chipGreen: night.chipGreen,
            chipCyan: night.chipCyan
        ).tunedSecondaryTones(tint: inkPrimary, share: 0.14)

        return ThemePack(
            id: "velvet",
            displayName: "Velvet",
            accentLabel: String(localized: "Orchid"),
            momentsLabel: String(localized: "Relit · slow reveal"),
            palette: palette,
            typography: ThemeTypography(design: .serif, customFamily: nil),
            avatar: .glow,
            corners: .soft,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            twinId: "linen",
            moments: [.glowReveal],
            material: .stitched
        )
    }()
}
