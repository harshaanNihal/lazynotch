import SwiftUI

struct ThemePack: Identifiable, Equatable, Sendable {
    let id: String
    /// Other ids `pack(id:)` accepts: old stored ids and `NOTCHDECK_THEME` shorthands. Lowercase.
    var aliases: [String] = []
    let displayName: String
    /// What the pack's own alive colour is called, for the Accent row's "Default (...)".
    let accentLabel: String
    /// The moments the pack's world plays, in one line for its gallery card.
    let momentsLabel: String
    let palette: ThemePalette
    let typography: ThemeTypography
    let avatar: AvatarStyle
    let corners: CornerStyle
    let motion: MotionStyle
    let glow: GlowStyle
    let colorScheme: ColorScheme?
    /// The pack "Match system appearance" swaps this one with. Both halves name each other.
    var twinId: String? = nil
    var moments: ThemeMoments = []
    var backdrop: ThemeEffect? = nil
    /// Drawn in place of `avatar`; a pack with a creature names `avatar: .dot`, which has no drift, beat or eyes of its own.
    var creature: ThemeCreature? = nil
    /// Optional card/well framing rules (hard outline or flat offset shadow). Legacy packs leave this `.none`.
    var framing: ThemeFraming = .none
    /// One of the app's own mascots as this pack's creature, for every agent while the Mascots extension is off.
    var mascot: MascotKind? = nil
    /// What Default draws, for Customize.
    var creatureLabel: String? { creature?.label ?? mascot?.displayName }
    /// How the open panel is arranged.
    var layout: PanelLayout = .focusCard
    /// The project whose look the pack follows, named and linked under the gallery; lazyNotch is not affiliated with it.
    var inspiration: URL? = nil
    /// What the pack's cards are made of.
    var material: CardMaterial = .soft
    /// Alert cards drop with this pack until the user chooses.
    var dropsAlertCards = false
    /// The closed notch's right side shows the other agents, not the ring, until the user chooses.
    var showsOthersInEar = false

    /// The Accent option that is this pack's own alive colour, if the pack's alive colour is one of them.
    var accentChoice: AccentChoice? {
        AccentChoice.allCases.first { $0.fill.hexString == palette.aliveFill.hexString }
    }
}

extension ThemePack {
    /// The registry, in gallery order, one pack per line. Night stays first: it is the fallback pack.
    static var allPacks: [ThemePack] { builtIn }

    static let builtIn: [ThemePack] = [
        .night,
        .daylight,
        .minimalMono,
        .neoMirai,
        .lab,
        .fern,
        .velvet,
        .linen,
        .phosphor,
        .constellation,
        .sticker,
        .voltBrutal,
        .voltPaper,
        .swissSignal,
        .swissCarbon,
        .prism,
        .quartz,
        .omarchy,
        .clawdius,
        .clawdiusLight,
    ]

    static func pack(id: String) -> ThemePack? {
        let key = id.lowercased()
        return allPacks.first { $0.id == key || $0.aliases.contains(key) }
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
    var moments: ThemeMoments = []
    var backdrop: ThemeEffect? = nil
    var creature: ThemeCreature? = nil
    /// As in `ThemePack`; an Avatar pick replaces it.
    var mascot: MascotKind? = nil
    var framing: ThemeFraming = .none
    var layout: PanelLayout = .focusCard
    var look: PanelLook = .soft
    var size: PanelSize = .expanded
    var material: CardMaterial = .soft
    var dropsAlertCards = false
    var showsOthersInEar = false

    func withAvatar(_ style: AvatarStyle) -> ResolvedTheme {
        var theme = self
        theme.avatar = style
        theme.creature = nil
        theme.mascot = nil
        return theme
    }

    /// `size` is the user's own pick; nil is the layout's.
    static func resolve(pack: ThemePack, overrides: ThemeOverrides, increaseContrast: Bool = false, size: PanelSize? = nil) -> ResolvedTheme {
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
        let layout = overrides.layout ?? pack.layout
        let material = overrides.material ?? pack.material
        if layout.usesCards { palette = material.legible(palette, isLight: scheme == .light) }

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
            colorScheme: scheme,
            moments: pack.moments,
            backdrop: increaseContrast ? nil : overrides.backdrop.map { $0.effect(on: pack) } ?? pack.backdrop,
            creature: overrides.avatar == nil ? pack.creature : nil,
            mascot: overrides.avatar == nil ? pack.mascot : nil,
            framing: pack.framing,
            layout: layout,
            look: overrides.look ?? .soft,
            size: size ?? layout.ownSize,
            material: material,
            dropsAlertCards: pack.dropsAlertCards,
            showsOthersInEar: pack.showsOthersInEar
        )
    }
}
