import SwiftUI

extension ThemePack {
    static let neoMirai: ThemePack = {
        let bandBlack = Color(red: 0, green: 0, blue: 0)
        // Brand swatches from theme-decisions.md: Ink #1D1F21, Gold #D4AF37 (shifted to #CCCC38 for hue), Sand #F2E6C9, Ivory #FFF6E6. Persimmon #E25A2A
        // is no longer needs-you: the One Amber Rule keeps it amber here too, matching the mascots' baked "!".
        let ground = Color(red: 29.0 / 255.0, green: 31.0 / 255.0, blue: 33.0 / 255.0)
        let well = Color(red: 35.0 / 255.0, green: 44.0 / 255.0, blue: 43.0 / 255.0) // night teal-black surface
        let inkPrimary = Color(red: 1.0, green: 246.0 / 255.0, blue: 230.0 / 255.0)   // Ivory #FFF6E6
        let inkSecondary = Color(red: 170.0 / 255.0, green: 158.0 / 255.0, blue: 138.0 / 255.0) // warm ash >= 4.5:1 on well
        let inkDim = Color(red: 122.0 / 255.0, green: 116.0 / 255.0, blue: 103.0 / 255.0)
        let slateDeep = Color(red: 69.0 / 255.0, green: 66.0 / 255.0, blue: 59.0 / 255.0)

        let gold = Color(red: 204.0 / 255.0, green: 204.0 / 255.0, blue: 56.0 / 255.0)       // Citron gold #CCCC38, hue 60.0°: 26° clear of amber (brand gold #D4AF37 was 12°)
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
            moments: [.feedRail],
            backdrop: .neoHorizon,
            material: .cut
        )
    }()
}

private extension ThemeEffect {
    /// The pack's sun, half risen at the foot of the panel and cut by three bands that widen as they sink.
    /// Static, so `ctx.animates` is not read.
    static let neoHorizon = ThemeEffect(id: "neo-horizon") { ctx in
        let p = ctx.theme.palette
        // 0.05 keeps dim text at 4.83:1 over the sun with the pack's gold and 4.64:1 with the Lime accent; 0.06 leaves Lime 4.51.
        let sun = ThemePalette.mix(p.ground, p.aliveFill, 0.05)
        Canvas { context, size in
            let r = min(size.width * 0.30, size.height * 0.34)
            let top = size.height - r
            // Each cut's top edge and height as shares of the radius, measured down from the crown.
            let cuts: [(CGFloat, CGFloat)] = [(0.50, 0.035), (0.64, 0.055), (0.80, 0.08)]
            var lit = Path()
            var y: CGFloat = 0
            for (cut, height) in cuts {
                lit.addRect(CGRect(x: 0, y: top + y * r, width: size.width, height: (cut - y) * r))
                y = cut + height
            }
            lit.addRect(CGRect(x: 0, y: top + y * r, width: size.width, height: (1 - y) * r))
            context.clip(to: lit)
            context.fill(Path(ellipseIn: CGRect(x: size.width / 2 - r, y: top, width: r * 2, height: r * 2)), with: .color(sun))
        }
    }
}
