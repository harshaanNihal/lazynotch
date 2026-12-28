import SwiftUI

extension ThemePack {
    /// Sticker: a sticker sheet on a sky-blue page. Label-white wells, hot pink alive, die-cut flower creature, halftone dots.
    static let sticker: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.light(
            ground: hex(211, 232, 255),         // #D3E8FF, sky
            well: hex(246, 250, 255),           // #F6FAFF, label white: lighter than the ground
            inkPrimary: hex(26, 16, 51),        // #1A1033
            inkSecondary: hex(71, 60, 107),     // #473C6B
            inkDim: hex(111, 122, 174),         // #6F7AAE, shapes: the resting flower
            inkDimText: hex(90, 80, 127),       // #5A507F
            slateDeep: hex(169, 188, 221),      // #A9BCDD, the asleep flower; the ink outline carries its contrast
            alive: hex(255, 61, 174),           // #FF3DAE, fills and the band
            aliveInk: hex(140, 16, 123),        // #8C107B, text
            needsYouInk: hex(110, 68, 0),       // #6E4400
            fault: hex(152, 21, 26),            // #98151A
            band: ThemePack.night.palette
        )
        // Set after the seed. Night's deep slate is under 3:1 on black, and the asleep flower has no ring on the band.
        palette.bandSlateDeep = hex(90, 98, 134)   // #5A6286

        return ThemePack(
            id: "sticker",
            displayName: "Sticker",
            accentLabel: String(localized: "Pink"),
            momentsLabel: String(localized: "Die-cut · halftone"),
            palette: palette,
            typography: ThemeTypography(design: .rounded, customFamily: nil, headlineFollowsPack: true),
            avatar: .dot,
            corners: .round,
            motion: .lively,
            glow: .off,
            colorScheme: .light,
            moments: [],
            backdrop: .stickerHalftone,
            creature: .stickerFlower,
            framing: ThemeFraming(strokeWidth: 1.5, strokeOpacity: 0.9, usesPrimaryStroke: true, shadowOffset: 2.0),
            material: .sticker
        )
    }()
}

private extension ThemeCreature {
    /// A die-cut flower with a face. Working and needs-you are lifted off the sheet on a hard offset shadow;
    /// at rest it lies flat with its eyes shut; asleep it is a small flower with no face.
    static let stickerFlower = ThemeCreature(id: "sticker-flower", label: String(localized: "Flower")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let reach = max(1, (0.09 * s).rounded())                     // the shadow's offset when lifted
            let lifted = ctx.mood == .working || ctx.mood == .needsYou
            let drop: CGFloat = lifted ? reach : 0
            let edge: CGFloat = ctx.outline == nil ? 0 : (s < 20 ? 1 : 1.5)
            let outer = (s - reach) / 2                                   // the sticker's radius, outline included
            let centre = CGPoint(x: (s - drop) / 2, y: (s - drop) / 2)
            /// The flower's silhouette, grown by `grow`, moved by `shift`.
            func shape(grow: CGFloat, shift: CGFloat) -> Path {
                var path = Path()
                let c = CGPoint(x: centre.x + shift, y: centre.y + shift)
                func disc(_ at: CGPoint, _ radius: CGFloat) {
                    path.addEllipse(in: CGRect(x: at.x - radius, y: at.y - radius, width: radius * 2, height: radius * 2))
                }
                // Asleep is the same flower at 0.6, with no face.
                let span = (outer - edge) * (ctx.mood == .asleep ? 0.6 : 1)
                // Petals 0.4 of the body radius, set 0.6 out: scallops a fifth of the radius, so it reads as a flower at 14pt.
                let petal = span * 0.4
                disc(c, petal + grow)
                for k in 0..<6 {
                    let a = (Double(k) * 60 - 90) * .pi / 180
                    disc(CGPoint(x: c.x + span * 0.6 * cos(a), y: c.y + span * 0.6 * sin(a)), petal + grow)
                }
                return path
            }
            if lifted {
                context.fill(shape(grow: edge, shift: drop), with: .color(ctx.outline ?? ctx.color.opacity(0.45)))
            }
            if let outline = ctx.outline {
                context.fill(shape(grow: edge, shift: 0), with: .color(outline))
            }
            context.fill(shape(grow: 0, shift: 0), with: .color(ctx.color))
            if ctx.mood != .asleep {
                let open = lifted
                let w = 0.2 * outer, h = open ? 0.38 * outer : max(1, 0.09 * outer)
                for side in [-1.0, 1.0] {
                    let eye = CGRect(x: centre.x + side * 0.3 * outer - w / 2, y: centre.y - 0.02 * outer - h / 2, width: w, height: h)
                    context.fill(Path(roundedRect: eye, cornerRadius: min(w, h) / 2), with: .color(ctx.ink))
                }
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// Halftone dots in the label white, densest under the right ear and gone by the far corner. Drawn once.
    static let stickerHalftone = ThemeEffect(id: "sticker-halftone") { ctx in
        let p = ctx.theme.palette
        let dot = ThemePalette.mix(p.ground, p.well, 0.7)
        Canvas { context, size in
            let pitch: CGFloat = 14
            var dots = Path()
            var row = 0
            var y = pitch / 2
            while y < size.height + pitch {
                var x = row % 2 == 0 ? pitch / 2 : pitch
                while x < size.width + pitch {
                    let far = hypot(size.width - x, y) / (size.width * 0.85)
                    let radius = 5.2 * pow(max(0, 1 - far), 1.1)
                    if radius >= 0.5 {
                        dots.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    }
                    x += pitch
                }
                y += pitch * 0.866
                row += 1
            }
            context.fill(dots, with: .color(dot))
        }
    }
}
