import SwiftUI

extension ThemePack {
    /// Quartz: light twin of Prism — pale frosted lilac-quartz cut by laser ultraviolet, deep obsidian-indigo ink,
    /// the faceted diamond creature, and low-contrast caustic refraction bands.
    static let quartz: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.light(
            ground: hex(241, 238, 250),         // #F1EEFA, frosted lilac-quartz
            well: hex(226, 220, 242),           // #E2DCF2, recessed quartz glass
            inkPrimary: hex(24, 17, 46),        // #18112E, obsidian-indigo ink
            inkSecondary: hex(68, 57, 103),     // #443967
            inkDim: hex(86, 90, 138),           // #565A8A, idle facet & rim (cool slate, clear of ultraviolet)
            inkDimText: hex(87, 75, 128),       // #574B80, 6.74:1 on ground, 5.78:1 on well
            slateDeep: hex(117, 105, 158),      // #75699E, 4.30:1 on ground
            alive: hex(196, 107, 255),          // #C46BFF, 276.1 deg laser ultraviolet fill (same as Prism)
            aliveInk: hex(106, 18, 176),        // #6A12B0, 7.89:1 on ground, 6.77:1 on well
            needsYouInk: hex(110, 68, 0),       // #6E4400
            fault: hex(158, 24, 30),            // #9E181E, 2.7 deg from pure red
            band: ThemePack.prism.palette
        )
        palette.bandAlive = ThemePack.prism.palette.bandAlive
        palette.bandSlateDeep = ThemePack.prism.palette.bandSlateDeep
        palette.promptBubbleFill = palette.well
        palette.promptBubbleInk = palette.inkPrimary

        return ThemePack(
            id: "quartz",
            displayName: "Quartz",
            accentLabel: String(localized: "Ultraviolet"),
            momentsLabel: String(localized: "Caustic facets · reveal"),
            palette: palette,
            typography: ThemePack.prism.typography,
            avatar: .dot,
            corners: .round,
            motion: .calm,
            glow: .off,
            colorScheme: .light,
            twinId: "prism",
            moments: [],
            backdrop: ThemePack.prism.backdrop,
            creature: ThemePack.prism.creature,
            framing: ThemePack.prism.framing,
            material: .glass
        )
    }()
}
