import SwiftUI

extension ThemePack {
    static let daylight: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        // Concept board CSS tokens for Daylight: field #eef2f9, well #dce3f0, ink #121a30, mist #465070, idle #7f88a6.
        let ground = Color(red: 238.0 / 255.0, green: 242.0 / 255.0, blue: 249.0 / 255.0)
        let well = Color(red: 220.0 / 255.0, green: 227.0 / 255.0, blue: 240.0 / 255.0)
        let inkPrimary = Color(red: 18.0 / 255.0, green: 26.0 / 255.0, blue: 48.0 / 255.0)
        let inkSecondary = Color(red: 70.0 / 255.0, green: 80.0 / 255.0, blue: 112.0 / 255.0)
        let inkDim = Color(red: 95.0 / 255.0, green: 105.0 / 255.0, blue: 136.0 / 255.0)
        let slateDeep = Color(red: 175.0 / 255.0, green: 184.0 / 255.0, blue: 206.0 / 255.0)

        let brightLime = AccentChoice.lime.fill
        let brightAmber = Color(red: 1.0, green: 0.706, blue: 0.329)
        // Darkened in OKLCH keeping hue and chroma (amber stays amber, not brown) to >= 4.6:1 on ground and well.
        let aliveInk = Color(red: 0.3741, green: 0.4125, blue: 0.0404)       // #5F690A
        let needsYouInk = Color(red: 0.5478, green: 0.3479, blue: 0.0078)    // #8C5902
        let faultLight = Color(red: 0.7632, green: 0.1167, blue: 0.1451)      // #C31E25
        

        let night = ThemePack.night.palette
        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: Color(red: 90.0 / 255.0, green: 100.0 / 255.0, blue: 129.0 / 255.0),
            slateDeep: slateDeep,
            aliveFill: brightLime,
            aliveInk: aliveInk,
            needsYouFill: brightAmber,
            needsYouInk: needsYouInk,
            fault: faultLight,
            onAccent: inkPrimary,
            onBubble: Color(red: 1, green: 1, blue: 1),
            avatarRing: inkPrimary,
            panelTop: ground,
            panelMid: ground,
            panelBottom: ground,
            panelTopLocation: nil,
            bandInk: Color(red: 0.902, green: 0.910, blue: 0.949),
            bandInkSecondary: Color(red: 0.62, green: 0.65, blue: 0.78),
            bandWell: Color(red: 0.086, green: 0.110, blue: 0.212),
            bandAlive: brightLime,
            bandNeedsYou: brightAmber,
            bandSlate: Color(red: 0.427, green: 0.455, blue: 0.6),
            bandSlateDeep: Color(red: 0.227, green: 0.259, blue: 0.4),
            bandOnAccent: Color(red: 0.039, green: 0.051, blue: 0.102),
            bandFault: Color(red: 1.0, green: 0.3, blue: 0.3),
            claudeTone: night.claudeTone,
            claudeToneDeep: night.claudeToneDeep,
            claudeChartShades: night.claudeChartShades,
            codexTone: night.codexTone,
            codexToneDeep: night.codexToneDeep,
            codexChartShades: night.codexChartShades,
            devinTone: night.devinTone,
            devinToneDeep: night.devinToneDeep,
            devinChartShades: night.devinChartShades,
            planMode: Color(red: 0.12, green: 0.48, blue: 0.44),
            acceptEdits: Color(red: 0.43, green: 0.26, blue: 0.76),
            autoMode: inkSecondary,
            bypassPermissions: Color(red: 0.72, green: 0.16, blue: 0.28),
            gitBranch: Color(red: 0.12, green: 0.45, blue: 0.56),
            pullRequest: Color(red: 0.10, green: 0.48, blue: 0.33),
            iMessageBlue: Color(red: 0, green: 0.478, blue: 1),
            promptBubbleFill: Color(red: 0, green: 98.0 / 255.0, blue: 204.0 / 255.0), // #0062CC
            promptBubbleInk: Color(red: 1, green: 1, blue: 1),
            bubbleLink: Color(red: 11.0 / 255.0, green: 101.0 / 255.0, blue: 114.0 / 255.0), // #0B6572, dark teal for a light ground
            green: Color(red: 0.15, green: 0.47, blue: 0.22),
            claudeOrange: night.claudeOrange,
            chipWarm: Color(red: 0.72, green: 0.18, blue: 0.28),
            chipBlue: Color(red: 0.18, green: 0.38, blue: 0.78),
            chipScript: Color(red: 0.34, green: 0.46, blue: 0.08),
            chipGreen: Color(red: 0.15, green: 0.47, blue: 0.22),
            chipCyan: Color(red: 0.10, green: 0.45, blue: 0.52)
        ).tunedSecondaryTones()

        return ThemePack(
            id: "daylight",
            displayName: "Daylight",
            accentLabel: String(localized: "Lime"),
            momentsLabel: String(localized: "Lift and shadow"),
            palette: palette,
            typography: ThemeTypography(design: .rounded, customFamily: nil),
            avatar: .orb,
            corners: .soft,
            motion: .calm,
            glow: .off,
            colorScheme: .light,
            twinId: "night",
            moments: [.liftShadow]
        )
    }()
}
