import SwiftUI

extension ThemePack {
    static let night: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        let ground = Color(red: 0.039, green: 0.051, blue: 0.102)
        let groundLift = Color(red: 0.078, green: 0.102, blue: 0.2)
        let well = Color(red: 0.086, green: 0.110, blue: 0.212)
        let glow = Color(red: 0.914, green: 0.969, blue: 0.631)
        let needsYou = Color(red: 1.0, green: 0.706, blue: 0.329)
        let slate = Color(red: 0.427, green: 0.455, blue: 0.6)
        let slateDeep = Color(red: 0.227, green: 0.259, blue: 0.4)
        let ink = Color(red: 0.902, green: 0.910, blue: 0.949)
        let secondaryInk = Color(red: 0.62, green: 0.65, blue: 0.78)
        let fault = Color(red: 1.0, green: 0.3, blue: 0.3)

        let claudeOrange = Color(red: 0.85, green: 0.47, blue: 0.34)
        let claudeOrangeDeep = Color(red: 0.78, green: 0.36, blue: 0.19)
        let codexAccent = Color(red: 0.4, green: 0.435, blue: 0.945)
        let codexAccentDeep = Color(red: 0.25, green: 0.28, blue: 0.72)
        let devinAccent = Color(red: 0.96, green: 0.8, blue: 0.26)
        let devinAccentDeep = Color(red: 0.8, green: 0.62, blue: 0.1)

        let palette = ThemePalette(
            bandBlack: bandBlack,
            ground: ground,
            well: well,
            inkPrimary: ink,
            inkSecondary: secondaryInk,
            inkDim: slate,
            inkDimText: Color(red: 126.0 / 255.0, green: 132.0 / 255.0, blue: 165.0 / 255.0),
            slateDeep: slateDeep,
            aliveFill: glow,
            aliveInk: glow,
            needsYouFill: needsYou,
            needsYouInk: needsYou,
            fault: fault,
            onAccent: ground,
            onBubble: ink,
            avatarRing: nil,
            panelTop: groundLift,
            panelMid: ground,
            panelBottom: Color(red: 0.02, green: 0.024, blue: 0.047),
            panelTopLocation: 0.2,
            bandInk: ink,
            bandInkSecondary: secondaryInk,
            bandWell: well,
            bandAlive: glow,
            bandNeedsYou: needsYou,
            bandSlate: slate,
            bandSlateDeep: slateDeep,
            bandOnAccent: ground,
            bandFault: fault,
            claudeTone: claudeOrange,
            claudeToneDeep: claudeOrangeDeep,
            claudeChartShades: [
                claudeOrangeDeep,
                Color(red: 0.86, green: 0.52, blue: 0.37),
                Color(red: 0.95, green: 0.70, blue: 0.52),
            ],
            codexTone: codexAccent,
            codexToneDeep: codexAccentDeep,
            codexChartShades: [
                codexAccentDeep,
                codexAccent,
                Color(red: 0.62, green: 0.66, blue: 0.98),
            ],
            devinTone: devinAccent,
            devinToneDeep: devinAccentDeep,
            devinChartShades: [
                devinAccentDeep,
                devinAccent,
                Color(red: 0.99, green: 0.9, blue: 0.58),
            ],
            planMode: Color(red: 72.0 / 255.0, green: 150.0 / 255.0, blue: 140.0 / 255.0),
            acceptEdits: Color(red: 175.0 / 255.0, green: 135.0 / 255.0, blue: 255.0 / 255.0),
            autoMode: secondaryInk,
            bypassPermissions: Color(red: 255.0 / 255.0, green: 107.0 / 255.0, blue: 128.0 / 255.0),
            gitBranch: Color(red: 137.0 / 255.0, green: 220.0 / 255.0, blue: 235.0 / 255.0),
            pullRequest: Color(red: 94.0 / 255.0, green: 233.0 / 255.0, blue: 181.0 / 255.0).opacity(0.9),
            iMessageBlue: Color(red: 0, green: 0.478, blue: 1),
            promptBubbleFill: Color(red: 0, green: 98.0 / 255.0, blue: 204.0 / 255.0), // #0062CC
            promptBubbleInk: ink,
            bubbleLink: Color(red: 155.0 / 255.0, green: 240.0 / 255.0, blue: 255.0 / 255.0),
            green: Color(red: 0.4, green: 0.75, blue: 0.45),
            claudeOrange: claudeOrange,
            chipWarm: Color(red: 0.95, green: 0.38, blue: 0.48),
            chipBlue: Color(red: 0.41, green: 0.69, blue: 1.0),
            chipScript: Color(red: 0.78, green: 0.90, blue: 0.38),
            chipGreen: Color(red: 0.37, green: 0.8, blue: 0.44),
            chipCyan: Color(red: 0.34, green: 0.82, blue: 0.84)
        ).tunedSecondaryTones()

        return ThemePack(
            id: "night",
            displayName: "Night",
            accentLabel: String(localized: "Lime"),
            momentsLabel: String(localized: "Relit · light under the door"),
            palette: palette,
            typography: ThemeTypography(design: .rounded, customFamily: nil),
            avatar: .glow,
            corners: .round,
            motion: .lively,
            glow: .soft,
            colorScheme: nil,
            twinId: "daylight",
            moments: [.glowReveal, .needsYouLeak]
        )
    }()
}
