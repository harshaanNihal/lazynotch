import SwiftUI

extension ThemeCreature {
    /// A Swiss geometric index/crosshair mark. Working is a solid square housing a Swiss cross cutout;
    /// needs-you rotates into a sharp caution diamond; idle is an open drafting reticle; asleep is a datum bar with end-ticks.
    static let swissCross = ThemeCreature(id: "swiss-cross", label: String(localized: "Swiss mark")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let c = CGPoint(x: s / 2, y: s / 2)
            let edge: CGFloat = ctx.outline == nil ? 0 : (s < 20 ? 1 : 1.5)
            let usable = max(2, s - edge * 2)

            switch ctx.mood {
            case .working:
                let side = usable * 0.86
                let outer = CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
                if let outline = ctx.outline {
                    context.fill(Path(outer.insetBy(dx: -edge, dy: -edge)), with: .color(outline))
                }
                context.fill(Path(outer), with: .color(ctx.color))

                // Subtle mechanical tick pulse when phase is advancing (0 when still).
                let pulse = ctx.phase > 0 ? 0.04 * sin(2 * .pi * ctx.phase / 1.8) : 0
                let arm = side * (0.58 + CGFloat(pulse))
                let bar = max(1.2, side * 0.22)
                var cross = Path()
                cross.addRect(CGRect(x: c.x - arm / 2, y: c.y - bar / 2, width: arm, height: bar))
                cross.addRect(CGRect(x: c.x - bar / 2, y: c.y - arm / 2, width: bar, height: arm))
                context.fill(cross, with: .color(ctx.ink))

            case .needsYou:
                let r = usable * 0.48
                func diamond(_ radius: CGFloat) -> Path {
                    var path = Path()
                    path.move(to: CGPoint(x: c.x, y: c.y - radius))
                    path.addLine(to: CGPoint(x: c.x + radius, y: c.y))
                    path.addLine(to: CGPoint(x: c.x, y: c.y + radius))
                    path.addLine(to: CGPoint(x: c.x - radius, y: c.y))
                    path.closeSubpath()
                    return path
                }
                if let outline = ctx.outline {
                    context.fill(diamond(r + edge * 0.8), with: .color(outline))
                }
                context.fill(diamond(r), with: .color(ctx.color))
                let core = max(1.5, r * 0.36)
                context.fill(Path(CGRect(x: c.x - core / 2, y: c.y - core / 2, width: core, height: core)), with: .color(ctx.ink))

            case .idle:
                let strokeW = max(1.1, usable * 0.11)
                let side = usable * 0.84 - strokeW
                let frame = CGRect(x: c.x - side / 2, y: c.y - side / 2, width: side, height: side)
                context.stroke(Path(frame), with: .color(ctx.outline ?? ctx.color), lineWidth: strokeW)
                if ctx.outline != nil {
                    context.stroke(Path(frame), with: .color(ctx.color), lineWidth: max(0.8, strokeW * 0.55))
                }
                // Four short inward registration ticks on the frame midpoints.
                let tickLen = max(1.2, side * 0.24)
                let tickW = max(1.0, strokeW * 0.72)
                var ticks = Path()
                ticks.addRect(CGRect(x: c.x - tickW / 2, y: frame.minY, width: tickW, height: tickLen))
                ticks.addRect(CGRect(x: c.x - tickW / 2, y: frame.maxY - tickLen, width: tickW, height: tickLen))
                ticks.addRect(CGRect(x: frame.minX, y: c.y - tickW / 2, width: tickLen, height: tickW))
                ticks.addRect(CGRect(x: frame.maxX - tickLen, y: c.y - tickW / 2, width: tickLen, height: tickW))
                context.fill(ticks, with: .color(ctx.color))

            case .asleep:
                let w = usable * 0.68
                let bar = max(1.4, usable * 0.15)
                let capH = max(3.0, usable * 0.38)
                let capW = max(1.2, usable * 0.12)
                var datum = Path()
                datum.addRect(CGRect(x: c.x - w / 2, y: c.y - bar / 2, width: w, height: bar))
                datum.addRect(CGRect(x: c.x - w / 2, y: c.y - capH / 2, width: capW, height: capH))
                datum.addRect(CGRect(x: c.x + w / 2 - capW, y: c.y - capH / 2, width: capW, height: capH))
                if let outline = ctx.outline {
                    context.stroke(datum, with: .color(outline), lineWidth: edge * 1.1)
                }
                context.fill(datum, with: .color(ctx.color))
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

extension ThemeEffect {
    /// Static architectural drafting grid below the band: hairline 24pt rules, top seam rule and 72pt registration crosses.
    /// Colours are opaque mixes kept light enough that every text ink holds >= 4.6:1 on every pixel.
    static let swissGrid = ThemeEffect(id: "swiss-grid") { ctx in
        let p = ctx.theme.palette
        let grid = ThemePalette.mix(p.ground, p.inkDim, 0.14)
        let tick = ThemePalette.mix(p.ground, p.inkPrimary, 0.10)
        Canvas { context, size in
            let step: CGFloat = 24
            var minor = Path()
            var x: CGFloat = step
            while x < size.width {
                minor.addRect(CGRect(x: x, y: 0, width: 1, height: size.height))
                x += step
            }
            var y: CGFloat = step
            while y < size.height {
                minor.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                y += step
            }
            context.fill(minor, with: .color(grid))

            // Top datum rule right along the seam beneath the black hardware band.
            var marks = Path()
            marks.addRect(CGRect(x: 0, y: 0, width: size.width, height: 1))

            let major: CGFloat = step * 3
            var mx: CGFloat = major
            while mx < size.width {
                var my: CGFloat = major
                while my < size.height {
                    marks.addRect(CGRect(x: mx - 3, y: my, width: 7, height: 1))
                    marks.addRect(CGRect(x: mx, y: my - 3, width: 1, height: 7))
                    my += major
                }
                mx += major
            }
            context.fill(marks, with: .color(tick))
        }
    }
}
