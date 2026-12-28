import SwiftUI

extension ThemePack {
    /// Prism: an optical obsidian prism cut by a laser ultraviolet edge. Refracted caustic bands drift under frosted-dark ink.
    static let prism: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.dark(
            ground: hex(9, 7, 20),              // #090714, abyssal indigo-obsidian
            well: hex(22, 17, 43),              // #16112B, smoked amethyst glass
            inkPrimary: hex(235, 230, 250),     // #EBE6FA, ice-lavender (sat 0.080)
            inkSecondary: hex(172, 160, 212),   // #ACA0D4 (sat 0.245)
            inkDim: hex(107, 95, 148),          // #6B5F94, shapes: the idle facet (3.51:1 on ground)
            inkDimText: hex(132, 120, 173),     // #8478AD, small text (5.01:1 on ground, 4.59:1 on well)
            slateDeep: hex(98, 86, 138),        // #62568A, 3.06:1 on ground and 3.22:1 on black: the asleep facet has no ring
            alive: hex(196, 107, 255),          // #C46BFF, laser ultraviolet (276.1 deg)
            fault: hex(255, 107, 107)           // #FF6B6B, pure red hue (0.0 deg), 4.87:1 on Increase Contrast well
        )
        // Prompt bubble stays a smoked amethyst well so the prism keeps one chromatic signal.
        palette.promptBubbleFill = palette.well

        return ThemePack(
            id: "prism",
            displayName: "Prism",
            accentLabel: String(localized: "Ultraviolet"),
            momentsLabel: String(localized: "Caustic facets · reveal"),
            palette: palette,
            typography: ThemeTypography(design: .default, customFamily: "Futura", dataFamily: "Menlo-Regular", headlineFollowsPack: true),
            avatar: .dot,
            corners: .round,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            twinId: "quartz",
            moments: [.glowReveal],
            backdrop: .prismCaustic,
            creature: .prismDiamond,
            framing: ThemeFraming(strokeWidth: 1.0, strokeOpacity: 0.45, usesPrimaryStroke: false, shadowOffset: 0),
            material: .glass
        )
    }()
}

private enum PrismCaustics {
    /// Diagonal prism facet bands spanning across the panel below the band.
    /// Every colour is opaque and mixed near `ground` so overlaps never exceed safe text contrast.
    struct Facet {
        let u0, u1, wTop, wBot, speed, drift: Double
        let usesWell: Bool
        let level: Double
    }

    static let facets: [Facet] = [
        Facet(u0: 0.04, u1: 0.30, wTop: 0.14, wBot: 0.22, speed: 34, drift: 0.035, usesWell: true, level: 0.45),
        Facet(u0: 0.22, u1: 0.48, wTop: 0.09, wBot: 0.16, speed: 48, drift: 0.045, usesWell: false, level: 0.032),
        Facet(u0: 0.56, u1: 0.84, wTop: 0.16, wBot: 0.24, speed: 41, drift: 0.040, usesWell: true, level: 0.52),
        Facet(u0: 0.72, u1: 0.98, wTop: 0.08, wBot: 0.15, speed: 56, drift: 0.030, usesWell: false, level: 0.042),
    ]

    /// Subtle specular hairline edges slicing diagonally like refracted glass planes.
    struct Edge {
        let xTop, xBot, drift, period, level: Double
    }

    static let edges: [Edge] = [
        Edge(xTop: 0.18, xBot: 0.02, drift: 0.025, period: 38, level: 0.050),
        Edge(xTop: 0.42, xBot: 0.20, drift: 0.030, period: 46, level: 0.042),
        Edge(xTop: 0.78, xBot: 0.52, drift: 0.028, period: 42, level: 0.052),
        Edge(xTop: 0.94, xBot: 0.72, drift: 0.022, period: 51, level: 0.038),
    ]
}

private extension ThemeCreature {
    /// A faceted optical diamond/rhombus prism: filled with animated refraction cuts while working,
    /// full faceted crystal with a bright cross-cut when it needs you, a hollow outlined diamond with
    /// a girdle line at rest, and a low flattened resting shard asleep.
    static let prismDiamond = ThemeCreature(id: "prism-diamond", label: String(localized: "Facet")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let c = CGPoint(x: s / 2, y: s / 2)
            let line = max(1.15, 0.085 * s) * (ctx.outline == nil ? 1 : 1.2)

            func rhombus(rx: CGFloat, ry: CGFloat, cy: CGFloat? = nil) -> Path {
                let y = cy ?? c.y
                var path = Path()
                path.move(to: CGPoint(x: c.x, y: y - ry))
                path.addLine(to: CGPoint(x: c.x + rx, y: y))
                path.addLine(to: CGPoint(x: c.x, y: y + ry))
                path.addLine(to: CGPoint(x: c.x - rx, y: y))
                path.closeSubpath()
                return path
            }

            switch ctx.mood {
            case .working:
                let outer = rhombus(rx: 0.42 * s, ry: 0.44 * s)
                if let outline = ctx.outline {
                    context.stroke(outer, with: .color(outline), style: StrokeStyle(lineWidth: line * 1.5, lineJoin: .round))
                }
                context.fill(outer, with: .color(ctx.color))

                // Internal refractive diamond facet cuts; shimmer gently with ctx.phase (0 when held still).
                let shift = CGFloat(sin(2 * .pi * ctx.phase / 2.6)) * 0.045 * s
                let cut = max(0.75, 0.055 * s)
                var table = Path()
                table.move(to: CGPoint(x: c.x + shift * 0.5, y: c.y - 0.21 * s))
                table.addLine(to: CGPoint(x: c.x + 0.19 * s + shift * 0.5, y: c.y))
                table.addLine(to: CGPoint(x: c.x + shift * 0.5, y: c.y + 0.21 * s))
                table.addLine(to: CGPoint(x: c.x - 0.19 * s + shift * 0.5, y: c.y))
                table.closeSubpath()
                context.stroke(table, with: .color(ctx.ink), style: StrokeStyle(lineWidth: cut, lineJoin: .round))

                // Subtle vertical refraction axis bridging top crown to bottom pavilion.
                var axis = Path()
                axis.move(to: CGPoint(x: c.x + shift * 0.5, y: c.y - 0.21 * s))
                axis.addLine(to: CGPoint(x: c.x + shift * 0.5, y: c.y + 0.21 * s))
                context.stroke(axis, with: .color(ctx.ink.opacity(0.55)), style: StrokeStyle(lineWidth: max(0.6, cut * 0.8), lineCap: .round))

            case .needsYou:
                let outer = rhombus(rx: 0.44 * s, ry: 0.44 * s)
                if let outline = ctx.outline {
                    context.stroke(outer, with: .color(outline), style: StrokeStyle(lineWidth: line * 1.5, lineJoin: .round))
                }
                context.fill(outer, with: .color(ctx.color))

                // Distinct crisp optical cross-cut so needs-you reads by shape even in one colour.
                let cut = max(0.95, 0.075 * s)
                var cross = Path()
                cross.move(to: CGPoint(x: c.x, y: c.y - 0.28 * s))
                cross.addLine(to: CGPoint(x: c.x, y: c.y + 0.28 * s))
                cross.move(to: CGPoint(x: c.x - 0.28 * s, y: c.y))
                cross.addLine(to: CGPoint(x: c.x + 0.28 * s, y: c.y))
                context.stroke(cross, with: .color(ctx.ink), style: StrokeStyle(lineWidth: cut, lineCap: .round))

            case .idle:
                let inset = line * 0.8
                let outer = rhombus(rx: 0.40 * s - inset, ry: 0.42 * s - inset)
                context.stroke(outer, with: .color(ctx.color), style: StrokeStyle(lineWidth: line, lineJoin: .round))
                var girdle = Path()
                girdle.move(to: CGPoint(x: c.x - (0.36 * s - inset), y: c.y))
                girdle.addLine(to: CGPoint(x: c.x + (0.36 * s - inset), y: c.y))
                context.stroke(girdle, with: .color(ctx.color.opacity(0.75)), lineWidth: max(0.8, line * 0.65))

            case .asleep:
                let shard = rhombus(rx: 0.30 * s, ry: 0.17 * s, cy: 0.68 * s)
                if let outline = ctx.outline {
                    context.stroke(shard, with: .color(outline), style: StrokeStyle(lineWidth: line * 1.4, lineJoin: .round))
                }
                context.fill(shard, with: .color(ctx.color))
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// Diagonal refractive prism bands and optical caustic arcs using opaque palette mixes near `ground`.
    /// Every colour stays strictly under the 4.5:1 text-ink contrast ceiling even under the brightest Accent.
    static let prismCaustic = ThemeEffect(id: "prism-caustic") { ctx in
        let p = ctx.theme.palette
        let causticStroke = ThemePalette.mix(p.ground, p.aliveFill, 0.052)
        let rimStroke = ThemePalette.mix(p.ground, p.inkPrimary, 0.044)
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates)) { timeline in
            Canvas { context, size in
                let t = ctx.animates ? timeline.date.timeIntervalSinceReferenceDate : 0
                let w = size.width
                let h = size.height

                // Diagonal refractive glass facets.
                for facet in PrismCaustics.facets {
                    let phase = sin(2 * .pi * t / facet.speed) * facet.drift
                    let topX = (facet.u0 + phase) * w
                    let botX = (facet.u1 - phase * 0.6) * w
                    var path = Path()
                    path.move(to: CGPoint(x: topX, y: 0))
                    path.addLine(to: CGPoint(x: topX + facet.wTop * w, y: 0))
                    path.addLine(to: CGPoint(x: botX + facet.wBot * w, y: h))
                    path.addLine(to: CGPoint(x: botX, y: h))
                    path.closeSubpath()
                    let fill = facet.usesWell
                        ? ThemePalette.mix(p.ground, p.well, facet.level)
                        : ThemePalette.mix(p.ground, p.aliveFill, facet.level)
                    context.fill(path, with: .color(fill))
                }

                // Broad, quiet optical caustic arcs near the upper-right and lower-left corners.
                let arcShift = sin(2 * .pi * t / 44) * 0.03 * w
                let upperArc = Path { path in
                    path.addArc(
                        center: CGPoint(x: 0.86 * w + arcShift, y: -0.18 * h),
                        radius: max(w, h) * 0.56,
                        startAngle: .degrees(95),
                        endAngle: .degrees(195),
                        clockwise: false
                    )
                }
                context.stroke(upperArc, with: .color(causticStroke), lineWidth: 1.2)

                let lowerArc = Path { path in
                    path.addArc(
                        center: CGPoint(x: 0.14 * w - arcShift * 0.8, y: 1.18 * h),
                        radius: max(w, h) * 0.48,
                        startAngle: .degrees(265),
                        endAngle: .degrees(355),
                        clockwise: false
                    )
                }
                context.stroke(lowerArc, with: .color(rimStroke), lineWidth: 1.0)

                // Crisp diagonal prism cut hairlines.
                for (index, edge) in PrismCaustics.edges.enumerated() {
                    let shift = sin(2 * .pi * t / edge.period + Double(index) * 1.1) * edge.drift * w
                    var line = Path()
                    line.move(to: CGPoint(x: edge.xTop * w + shift, y: 0))
                    line.addLine(to: CGPoint(x: edge.xBot * w + shift * 0.4, y: h))
                    let strokeColor = ThemePalette.mix(p.ground, index.isMultiple(of: 2) ? p.aliveFill : p.inkPrimary, edge.level)
                    context.stroke(line, with: .color(strokeColor), lineWidth: 0.9)
                }
            }
        }
    }
}
