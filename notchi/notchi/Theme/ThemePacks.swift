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
