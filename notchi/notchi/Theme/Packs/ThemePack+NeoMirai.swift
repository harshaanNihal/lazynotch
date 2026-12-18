import SwiftUI

extension ThemePack {
    static let neoMirai: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        // Brand swatches from theme-decisions.md: Ink #1D1F21, Gold #D4AF37, Sand #F2E6C9, Ivory #FFF6E6. Persimmon #E25A2A
        // is no longer needs-you: the One Amber Rule keeps it amber here too, matching the mascots' baked "!".
        let ground = Color(red: 29.0 / 255.0, green: 31.0 / 255.0, blue: 33.0 / 255.0)
        let well = Color(red: 35.0 / 255.0, green: 44.0 / 255.0, blue: 43.0 / 255.0) // night teal-black surface
        let inkPrimary = Color(red: 1.0, green: 246.0 / 255.0, blue: 230.0 / 255.0)   // Ivory #FFF6E6
        let inkSecondary = Color(red: 170.0 / 255.0, green: 158.0 / 255.0, blue: 138.0 / 255.0) // warm ash >= 4.5:1 on well
        let inkDim = Color(red: 122.0 / 255.0, green: 116.0 / 255.0, blue: 103.0 / 255.0)
        let slateDeep = Color(red: 69.0 / 255.0, green: 66.0 / 255.0, blue: 59.0 / 255.0)

        let gold = Color(red: 212.0 / 255.0, green: 175.0 / 255.0, blue: 55.0 / 255.0)       // Gold #D4AF37
        let amber = Color(red: 1.0, green: 0.706, blue: 0.329)                               // #FFB454 reserved amber
        // Rose, >= 30° of hue from amber so an error never reads as needs-you.
        let fault = Color(red: 1.0, green: 92.0 / 255.0, blue: 138.0 / 255.0)                 // #FF5C8A

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: Color(red: 151.0 / 255.0, green: 145.0 / 255.0, blue: 132.0 / 255.0),
            slateDeep: slateDeep,
            aliveFill: gold,
            aliveInk: gold,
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
            bandAlive: gold,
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
            id: "neo-mirai",
            aliases: ["neomirai"],
            displayName: "Neo Mirai",
            accentLabel: String(localized: "Gold"),
            momentsLabel: String(localized: "Horizon · sunrise · agenda rail"),
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: "Chakra Petch", dataFamily: "Azeret Mono", headlineFollowsPack: true),
            avatar: .sunDisc,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil,
            moments: [.feedRail]
        )
    }()
}
