import SwiftUI

/// Seeds for new packs. Amber, the black band and the provider tones are not parameters, so a pack built from a
/// seed cannot change them. The eight shipped packs keep their own full palettes; `ThemePaletteSeedsTests` proves
/// the seeds rebuild four of them.
extension ThemePalette {
    /// Needs-you amber, #FFB454. Not a seed: no pack chooses it.
    static let needsYouAmber = Color(red: 1.0, green: 0.706, blue: 0.329)

    /// A dark pack: flat ground, one alive colour for fill, ink and band.
    static func dark(
        ground: Color, well: Color,
        inkPrimary: Color, inkSecondary: Color, inkDim: Color, inkDimText: Color, slateDeep: Color,
        alive: Color, fault: Color
    ) -> ThemePalette {
        let night = ThemePack.night.palette
        let amber = needsYouAmber
        return ThemePalette(
            bandBlack: Color(red: 0, green: 0, blue: 0),
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: inkDimText,
            slateDeep: slateDeep,
            aliveFill: alive,
            aliveInk: alive,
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
            bandAlive: alive,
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
    }

    /// A light pack. `band` is the dark palette whose band roles this pack borrows: its dark twin's, or Night's.
    static func light(
        ground: Color, well: Color,
        inkPrimary: Color, inkSecondary: Color, inkDim: Color, inkDimText: Color, slateDeep: Color,
        alive: Color, aliveInk: Color, needsYouInk: Color, fault: Color,
        band: ThemePalette
    ) -> ThemePalette {
        let night = ThemePack.night.palette
        let amber = needsYouAmber
        return ThemePalette(
            bandBlack: Color(red: 0, green: 0, blue: 0),
            ground: ground,
            well: well,
            inkPrimary: inkPrimary,
            inkSecondary: inkSecondary,
            inkDim: inkDim,
            inkDimText: inkDimText,
            slateDeep: slateDeep,
            aliveFill: alive,
            aliveInk: aliveInk,
            needsYouFill: amber,
            needsYouInk: needsYouInk,
            fault: fault,
            onAccent: inkPrimary,
            onBubble: band.bandInk,
            avatarRing: inkPrimary,
            panelTop: ground,
            panelMid: ground,
            panelBottom: ground,
            panelTopLocation: nil,
            bandInk: band.bandInk,
            bandInkSecondary: band.bandInkSecondary,
            bandWell: band.bandWell,
            bandAlive: alive,
            bandNeedsYou: amber,
            bandSlate: band.bandSlate,
            bandSlateDeep: band.bandSlateDeep,
            bandOnAccent: band.bandOnAccent,
            bandFault: band.bandFault,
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
            promptBubbleInk: band.bandInk,
            bubbleLink: Color(red: 11.0 / 255.0, green: 101.0 / 255.0, blue: 114.0 / 255.0),
            green: Color(red: 0.15, green: 0.47, blue: 0.22),
            claudeOrange: night.claudeOrange,
            chipWarm: Color(red: 0.72, green: 0.18, blue: 0.28),
            chipBlue: Color(red: 0.18, green: 0.38, blue: 0.78),
            chipScript: Color(red: 0.34, green: 0.46, blue: 0.08),
            chipGreen: Color(red: 0.15, green: 0.47, blue: 0.22),
            chipCyan: Color(red: 0.10, green: 0.45, blue: 0.52)
        ).tunedSecondaryTones(tint: inkPrimary, share: 0.14)
    }
}
