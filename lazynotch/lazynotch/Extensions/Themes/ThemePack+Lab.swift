import SwiftUI

extension ThemePack {
    static let lab: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        // Warm matte carbon after the "Research lab" reference: ground #16140F, well #2A261E, bone ink, pale sky alive.
        let ground = Color(red: 22.0 / 255.0, green: 20.0 / 255.0, blue: 15.0 / 255.0)
        let well = Color(red: 42.0 / 255.0, green: 38.0 / 255.0, blue: 30.0 / 255.0)
        let inkPrimary = Color(red: 229.0 / 255.0, green: 221.0 / 255.0, blue: 210.0 / 255.0)   // bone #E5DDD2
        let inkSecondary = Color(red: 167.0 / 255.0, green: 158.0 / 255.0, blue: 144.0 / 255.0) // #A79E90
        let inkDim = Color(red: 122.0 / 255.0, green: 114.0 / 255.0, blue: 102.0 / 255.0)
        let slateDeep = Color(red: 74.0 / 255.0, green: 68.0 / 255.0, blue: 58.0 / 255.0)

        let sky = Color(red: 156.0 / 255.0, green: 196.0 / 255.0, blue: 228.0 / 255.0)            // alive #9CC4E4: paler than Codex indigo, but 17.8° from Antigravity teal and gitBranch, under the 25° rule (kept by choice)
        let amber = Color(red: 1.0, green: 0.706, blue: 0.329)
        let fault = Color(red: 239.0 / 255.0, green: 92.0 / 255.0, blue: 88.0 / 255.0)          // coral red #EF5C58, 1 step lighter than #EE5B57 to clear 4.5:1 on the well

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: Color(red: 154.0 / 255.0, green: 145.0 / 255.0, blue: 131.0 / 255.0),
            slateDeep: slateDeep,
            aliveFill: sky,
            aliveInk: sky,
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
            bandAlive: sky,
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
            gitBranch: inkSecondary,
            pullRequest: night.pullRequest,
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
            id: "lab",
            aliases: ["research-lab"],
            displayName: "Lab",
            accentLabel: String(localized: "Sky"),
            momentsLabel: String(localized: "Split-flap · scan line"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .monogram,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil,
            material: .split
        )
    }()
}
