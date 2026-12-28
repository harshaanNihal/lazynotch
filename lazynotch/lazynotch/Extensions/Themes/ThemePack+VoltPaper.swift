import SwiftUI

extension ThemePack {
    /// Volt Paper: light twin of Volt Brutal — acid chartreuse on warm industrial bone paper with sharp corners,
    /// the notched signal block creature, hairline chassis grid, and hard-shadow framing.
    static let voltPaper: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.light(
            ground: hex(240, 243, 230),         // #F0F3E6, warm industrial bone paper
            well: hex(225, 230, 212),           // #E1E6D4, recessed olive card
            inkPrimary: hex(20, 25, 10),        // #14190A, olive-black ink
            inkSecondary: hex(60, 69, 39),      // #3C4527
            inkDim: hex(90, 102, 64),           // #5A6640, rules & shapes
            inkDimText: hex(78, 88, 53),        // #4E5835, 6.74:1 on ground, 5.94:1 on well
            slateDeep: hex(104, 115, 79),       // #68734F, 4.49:1 on ground
            alive: hex(140, 230, 18),           // #8CE612, 85.5 deg acid chartreuse fill
            aliveInk: hex(53, 92, 0),           // #355C00, 6.96:1 on ground, 6.14:1 on well
            needsYouInk: hex(110, 68, 0),       // #6E4400
            fault: hex(163, 25, 31),            // #A3191F, 2.6 deg from pure red
            band: ThemePack.voltBrutal.palette
        )
        palette.bandAlive = ThemePack.voltBrutal.palette.bandAlive
        palette.bandSlateDeep = ThemePack.voltBrutal.palette.bandSlateDeep

        return ThemePack(
            id: "volt-paper",
            displayName: "Volt Paper",
            accentLabel: String(localized: "Chartreuse"),
            momentsLabel: String(localized: "Signal block · grid"),
            palette: palette,
            typography: ThemePack.voltBrutal.typography,
            avatar: .dot,
            corners: .square,
            motion: .lively,
            glow: .off,
            colorScheme: .light,
            twinId: "volt-brutal",
            moments: [],
            backdrop: ThemePack.voltBrutal.backdrop,
            creature: ThemePack.voltBrutal.creature,
            framing: ThemePack.voltBrutal.framing,
            material: .block
        )
    }()
}
