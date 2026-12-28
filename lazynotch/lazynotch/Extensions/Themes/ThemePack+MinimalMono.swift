import SwiftUI

extension ThemePack {
    static let minimalMono: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        // Concept board CSS tokens for Minimal Mono: field #0f1011, well #202123, ink #f1f1f1, mist #a9a9a9, idle #6e6e6e.
        let ground = Color(red: 15.0 / 255.0, green: 16.0 / 255.0, blue: 17.0 / 255.0)
        let well = Color(red: 32.0 / 255.0, green: 33.0 / 255.0, blue: 35.0 / 255.0)
        let inkPrimary = Color(red: 241.0 / 255.0, green: 241.0 / 255.0, blue: 241.0 / 255.0)
        let inkSecondary = Color(red: 169.0 / 255.0, green: 169.0 / 255.0, blue: 169.0 / 255.0)
        let inkDim = Color(red: 110.0 / 255.0, green: 110.0 / 255.0, blue: 110.0 / 255.0)
        let slateDeep = Color(red: 55.0 / 255.0, green: 56.0 / 255.0, blue: 59.0 / 255.0)

        let lime = AccentChoice.lime.fill
        let amber = Color(red: 1.0, green: 0.706, blue: 0.329)
        let fault = Color(red: 1.0, green: 0.3, blue: 0.3)

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: Color(red: 136.0 / 255.0, green: 136.0 / 255.0, blue: 136.0 / 255.0),
            slateDeep: slateDeep,
            aliveFill: lime,
            aliveInk: lime,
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
            bandAlive: lime,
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
            planMode: inkSecondary,
            acceptEdits: night.acceptEdits,
            autoMode: inkSecondary,
            bypassPermissions: night.bypassPermissions,
            gitBranch: inkSecondary,
            pullRequest: inkSecondary,
            iMessageBlue: night.iMessageBlue,
            promptBubbleFill: well,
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
            id: "minimal-mono",
            aliases: ["minimalmono", "mono"],
            displayName: "Minimal Mono",
            accentLabel: String(localized: "Lime"),
            momentsLabel: String(localized: "Morphing dot"),
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: nil),
            avatar: .dot,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil,
            material: .line
        )
    }()
}
