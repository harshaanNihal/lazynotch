import SwiftUI

extension ThemePack {
    /// Constellation: a star chart in a violet void. Drawn in line; the one filled shape is the agent that needs you.
    static let constellation: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.dark(
            ground: hex(7, 6, 14),              // #07060E
            well: hex(25, 21, 54),              // #191536
            inkPrimary: hex(236, 232, 250),     // #ECE8FA
            inkSecondary: hex(180, 173, 208),   // #B4ADD0
            inkDim: hex(128, 126, 147),         // #807E93, shapes: the idle triangle
            inkDimText: hex(156, 148, 196),     // #9C94C4
            slateDeep: hex(93, 89, 121),        // #5D5979, 3:1 on ground and black: the asleep triangle has no ring
            alive: hex(196, 138, 255),          // #C48AFF
            fault: hex(255, 107, 107)           // #FF6B6B
        )
        // Set after the seed, so not re-tuned: the prompt bubble is a well, so the void keeps one accent.
        palette.promptBubbleFill = palette.well

        return ThemePack(
            id: "constellation",
            displayName: "Constellation",
            accentLabel: String(localized: "Violet"),
            momentsLabel: String(localized: "Slow drift · starlight"),
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: "Avenir Next", headlineFollowsPack: true),
            avatar: .dot,
            corners: .square,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            moments: [.glowReveal],
            backdrop: .constellationDrift,
            creature: .constellationTriangle,
            material: .glass
        )
    }()
}

private enum ConstellationField {
    /// u, v: resting place as a share of the backdrop. r: circumradius in points. level: share of the alive colour.
    /// turn: resting rotation in degrees. period: seconds per drift loop. spin: seconds per full turn.
    struct Star {
        let u, v, r, level, turn, period, spin: Double
    }

    static let stars: [Star] = [
        Star(u: 0.08, v: 0.14, r: 9, level: 0.12, turn: 12, period: 52, spin: 140),
        Star(u: 0.24, v: 0.34, r: 5, level: 0.16, turn: 40, period: 61, spin: -110),
        Star(u: 0.40, v: 0.10, r: 4, level: 0.16, turn: 75, period: 47, spin: 95),
        Star(u: 0.56, v: 0.30, r: 13, level: 0.10, turn: 8, period: 73, spin: -180),
        Star(u: 0.74, v: 0.12, r: 6, level: 0.145, turn: 55, period: 58, spin: 120),
        Star(u: 0.92, v: 0.28, r: 4, level: 0.16, turn: 20, period: 44, spin: -90),
        Star(u: 0.14, v: 0.62, r: 6, level: 0.145, turn: 33, period: 66, spin: 130),
        Star(u: 0.34, v: 0.80, r: 11, level: 0.10, turn: 64, period: 70, spin: -160),
        Star(u: 0.52, v: 0.62, r: 4, level: 0.16, turn: 5, period: 49, spin: 100),
        Star(u: 0.70, v: 0.78, r: 5, level: 0.16, turn: 48, period: 55, spin: -120),
        Star(u: 0.86, v: 0.58, r: 9, level: 0.12, turn: 27, period: 63, spin: 150),
        Star(u: 0.95, v: 0.90, r: 4, level: 0.145, turn: 70, period: 46, spin: -100),
        Star(u: 0.05, v: 0.90, r: 4, level: 0.145, turn: 15, period: 51, spin: 115),
        Star(u: 0.64, v: 0.50, r: 3, level: 0.16, turn: 58, period: 43, spin: -85),
    ]

    /// Hairlines between neighbours: two short chains, as on a star chart.
    static let links: [(Int, Int)] = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (6, 7), (7, 8), (8, 9), (9, 10)]

    static func place(_ star: Star, at t: Double, in size: CGSize) -> CGPoint {
        let a = 2 * Double.pi * (t / star.period + star.turn / 360)
        return CGPoint(x: star.u * size.width + 6 * sin(a), y: star.v * size.height + 4 * cos(a / 1.3))
    }

    static func triangle(_ star: Star, at centre: CGPoint, t: Double) -> Path {
        var path = Path()
        for corner in 0..<3 {
            let a = (star.turn + 360 * t / star.spin + Double(corner) * 120 - 90) * .pi / 180
            let point = CGPoint(x: centre.x + star.r * cos(a), y: centre.y + star.r * sin(a))
            if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

private extension ThemeCreature {
    /// A triangle drawn in line: a lit core while working, line only at rest, smaller asleep.
    /// The one filled shape in the pack is the agent that needs you, and it points down: an upright amber triangle
    /// beside the host's "!" badge reads as a hazard sign, a pointer reads as "look here".
    static let constellationTriangle = ThemeCreature(id: "constellation-triangle", label: String(localized: "Triangle")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let scale: CGFloat = ctx.mood == .asleep ? 0.6 : 1
            let r = 0.46 * s * scale
            let down = ctx.mood == .needsYou
            // Same baseline for both: an upright triangle's centre sits r/2 above it, an inverted one's r above.
            let centre = CGPoint(x: s / 2, y: 0.86 * s - (down ? r : r / 2))
            let line = max(1.25, 0.085 * s) * (ctx.outline == nil ? 1 : 1.25)
            func triangle(_ radius: CGFloat) -> Path {
                var path = Path()
                for corner in 0..<3 {
                    let a = (Double(corner) * 120 + (down ? 90 : -90)) * .pi / 180
                    let point = CGPoint(x: centre.x + radius * cos(a), y: centre.y + radius * sin(a))
                    if corner == 0 { path.move(to: point) } else { path.addLine(to: point) }
                }
                path.closeSubpath()
                return path
            }
            if ctx.mood == .needsYou {
                context.fill(triangle(r), with: .color(ctx.color))
            } else {
                context.stroke(triangle(r - line), with: .color(ctx.color), style: StrokeStyle(lineWidth: line, lineJoin: .round))
            }
            if ctx.mood == .working {
                let core = (0.085 + 0.025 * sin(2 * .pi * ctx.phase / 2.4)) * s
                context.fill(Path(ellipseIn: CGRect(x: centre.x - core, y: centre.y - core, width: core * 2, height: core * 2)), with: .color(ctx.color))
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// Line triangles adrift, joined by hairlines. Every colour is opaque, so a crossing is never brighter than its brightest line.
    static let constellationDrift = ThemeEffect(id: "constellation-drift") { ctx in
        let p = ctx.theme.palette
        TimelineView(.animation(minimumInterval: 1.0 / 8, paused: !ctx.animates)) { timeline in
            Canvas { context, size in
                let t = ctx.animates ? timeline.date.timeIntervalSinceReferenceDate : 0
                let stars = ConstellationField.stars
                let places = stars.map { ConstellationField.place($0, at: t, in: size) }
                var chain = Path()
                for (a, b) in ConstellationField.links {
                    chain.move(to: places[a])
                    chain.addLine(to: places[b])
                }
                context.stroke(chain, with: .color(ThemePalette.mix(p.ground, p.aliveFill, 0.07)), lineWidth: 1)
                for (star, place) in zip(stars, places) {
                    context.stroke(
                        ConstellationField.triangle(star, at: place, t: t),
                        with: .color(ThemePalette.mix(p.ground, p.aliveFill, star.level)),
                        style: StrokeStyle(lineWidth: 1, lineJoin: .round)
                    )
                }
            }
        }
    }
}
