import SwiftUI

struct ThemePack: Identifiable, Equatable, Sendable {
    let id: String
    let displayName: String
    let palette: ThemePalette
    let typography: ThemeTypography
    let avatar: AvatarStyle
    let corners: CornerStyle
    let motion: MotionStyle
    let glow: GlowStyle
    let colorScheme: ColorScheme?

    static let allPacks: [ThemePack] = [.night, .daylight, .minimalMono, .neoMirai, .lab, .fern, .velvet, .linen]

    /// The Accent option that is this pack's own alive colour, if the pack's alive colour is one of them.
    var accentChoice: AccentChoice? {
        AccentChoice.allCases.first { $0.fill.hexString == palette.aliveFill.hexString }
    }

    static func pack(id: String) -> ThemePack? {
        switch id.lowercased() {
        case "night": .night
        case "daylight": .daylight
        case "minimal-mono", "minimalmono", "mono": .minimalMono
        case "neo-mirai", "neomirai": .neoMirai
        case "lab", "research-lab": .lab
        case "fern", "garden", "paperman": .fern
        case "velvet": .velvet
        case "linen": .linen
        default: nil
        }
    }
}

struct ResolvedTheme: Equatable, Sendable {
    var packId: String
    var palette: ThemePalette
    var typography: ThemeTypography
    var avatar: AvatarStyle
    var corners: CornerStyle
    var motion: MotionStyle
    var glow: GlowStyle
    var colorScheme: ColorScheme?

    func withAvatar(_ style: AvatarStyle) -> ResolvedTheme {
        var theme = self
        theme.avatar = style
        return theme
    }

    static func resolve(pack: ThemePack, overrides: ThemeOverrides, increaseContrast: Bool = false) -> ResolvedTheme {
        var palette = pack.palette
        // Grounds first, so the Accent is darkened against the ground the user actually sees.
        let scheme = palette.applyGroundOverrides(overrides.colours, colorScheme: pack.colorScheme)
        if let accent = overrides.accent {
            let (fill, ink) = accent.resolved(for: scheme, on: [palette.ground, palette.well])
            palette.aliveFill = fill
            palette.aliveInk = ink
            palette.bandAlive = fill
        }
        palette.applyColourOverrides(overrides.colours, colorScheme: pack.colorScheme)
        if increaseContrast { palette = palette.increasedContrast() }

        let typography: ThemeTypography = if let fontDesign = overrides.fontDesign {
            ThemeTypography(design: fontDesign.fontDesign, customFamily: nil, headlineFollowsPack: true)
        } else {
            pack.typography
        }

        return ResolvedTheme(
            packId: pack.id,
            palette: palette,
            typography: typography,
            avatar: overrides.avatar ?? pack.avatar,
            corners: overrides.corners ?? pack.corners,
            motion: overrides.motion ?? pack.motion,
            glow: overrides.glow ?? pack.glow,
            colorScheme: scheme
        )
    }
}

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
            palette: palette,
            typography: ThemeTypography(design: .rounded, customFamily: nil),
            avatar: .glow,
            corners: .round,
            motion: .lively,
            glow: .soft,
            colorScheme: nil
        )
    }()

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
            palette: palette,
            typography: ThemeTypography(design: .rounded, customFamily: nil),
            avatar: .orb,
            corners: .soft,
            motion: .calm,
            glow: .off,
            colorScheme: .light
        )
    }()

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
            displayName: "Minimal Mono",
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: nil),
            avatar: .dot,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil
        )
    }()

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
            displayName: "Neo Mirai",
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: "Chakra Petch", dataFamily: "Azeret Mono", headlineFollowsPack: true),
            avatar: .sunDisc,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil
        )
    }()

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
            displayName: "Lab",
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .monogram,
            corners: .square,
            motion: .calm,
            glow: .off,
            colorScheme: nil
        )
    }()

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
            displayName: "Fern",
            palette: palette,
            typography: ThemeTypography(design: .serif, customFamily: nil),
            avatar: .orb,
            corners: .soft,
            motion: .calm,
            glow: .off,
            colorScheme: nil
        )
    }()
}
