import SwiftUI

extension ThemeCreature {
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

extension ThemeEffect {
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
