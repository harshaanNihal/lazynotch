import SwiftUI

extension ThemePack {
    static let fern: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        // Matte moss palette inspired by Paperman and Zen Garden: moss ground #131C11, well #1E2A1B, cream ink #F0ECE0, sage alive #85B57E.
        let ground = Color(red: 19.0 / 255.0, green: 28.0 / 255.0, blue: 17.0 / 255.0)
        let well = Color(red: 30.0 / 255.0, green: 42.0 / 255.0, blue: 27.0 / 255.0)
        let inkPrimary = Color(red: 240.0 / 255.0, green: 236.0 / 255.0, blue: 224.0 / 255.0)   // #F0ECE0
        let inkSecondary = Color(red: 180.0 / 255.0, green: 194.0 / 255.0, blue: 171.0 / 255.0) // #B4C2AB
        let inkDim = Color(red: 125.0 / 255.0, green: 139.0 / 255.0, blue: 116.0 / 255.0)       // #7D8B74
        let slateDeep = Color(red: 62.0 / 255.0, green: 76.0 / 255.0, blue: 57.0 / 255.0)       // #3E4C39

        let sage = Color(red: 133.0 / 255.0, green: 181.0 / 255.0, blue: 126.0 / 255.0)         // #85B57E, clear of Minimal Mono lime and Lab sky
        let amber = Color(red: 1.0, green: 0.706, blue: 0.329)                                  // #FFB454 reserved amber
        let fault = Color(red: 1.0, green: 107.0 / 255.0, blue: 107.0 / 255.0)                  // #FF6B6B

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: Color(red: 149.0 / 255.0, green: 164.0 / 255.0, blue: 139.0 / 255.0),  // #95A48B
            slateDeep: slateDeep,
            aliveFill: sage,
            aliveInk: sage,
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
            bandAlive: sage,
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
            id: "fern",
            aliases: ["garden", "paperman"],
            displayName: "Fern",
            accentLabel: String(localized: "Sage"),
            momentsLabel: String(localized: "Leaf light · raked arcs"),
            palette: palette,
            typography: ThemeTypography(design: .serif, customFamily: nil),
            avatar: .orb,
            corners: .soft,
            motion: .calm,
            glow: .off,
            colorScheme: nil,
            moments: [.rakedArcs],
            backdrop: .paperGrain
        )
    }()
}
