import SwiftUI

extension ThemePack {
    /// Phosphor: a green-phosphor terminal tube. Green-black ground, every ink a tint of the one green, a pixel sprite, raster lines.
    static let phosphor: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        var palette = ThemePalette.dark(
            ground: hex(4, 16, 10),             // #04100A
            well: hex(12, 33, 22),              // #0C2116
            inkPrimary: hex(196, 255, 218),     // #C4FFDA
            inkSecondary: hex(134, 214, 167),   // #86D6A7
            inkDim: hex(76, 143, 107),          // #4C8F6B, shapes: the idle sprite
            inkDimText: hex(104, 184, 138),     // #68B88A
            slateDeep: hex(55, 105, 77),        // #37694D, 3:1 on ground and black: the asleep sprite has no ring
            alive: hex(51, 255, 126),           // #33FF7E
            fault: hex(255, 100, 100)           // #FF6464, not #FF6B6B: holds 4.5:1 on the Increase Contrast well
        )
        // Set after the seed, so not re-tuned. The tube shows one hue: plan, branch and pull request take the secondary ink,
        // and the prompt bubble is a well. Accept-edits and bypass keep their tones because they mark risk.
        palette.planMode = palette.inkSecondary
        palette.gitBranch = palette.inkSecondary
        palette.pullRequest = palette.inkSecondary
        palette.promptBubbleFill = palette.well

        return ThemePack(
            id: "phosphor",
            displayName: "Phosphor",
            accentLabel: String(localized: "Green"),
            momentsLabel: String(localized: "Raster · warm-up"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .dot,
            corners: .round,
            motion: .calm,
            glow: .bright,
            colorScheme: nil,
            moments: [.glowReveal],
            backdrop: .phosphorRaster,
            creature: .phosphorSprite,
            material: .screen
        )
    }()
}

private enum PhosphorSprite {
    static let walkA = [".#...#.", ".#####.", "#######", "##.#.##", "#######", ".#####.", ".#...#."]
    static let walkB = [".#...#.", ".#####.", "#######", "##.#.##", "#######", ".#####.", "#.....#"]
    static let armsUp = ["#.....#", "#.###.#", "#######", "##.#.##", "#######", ".#####.", ".#...#."]
    static let hollow = [".......", ".......", ".#####.", "#.....#", "#.....#", "#.....#", ".#####."]
    static let cursor = [".......", ".......", ".......", ".......", ".......", ".......", ".#####."]

    static func rows(mood: PetMood, phase: Double) -> [String] {
        switch mood {
        case .working: Int(phase / 0.5) % 2 == 0 ? walkA : walkB
        case .needsYou: armsUp
        case .idle: hollow
        case .asleep: cursor
        }
    }
}

private extension ThemeCreature {
    /// A 7 x 7 pixel sprite on half-point cells: it walks while working, raises its arms when it needs you,
    /// is a hollow block at rest and an underscore cursor asleep.
    static let phosphorSprite = ThemeCreature(id: "phosphor-sprite", label: String(localized: "Sprite")) { ctx in
        Canvas { context, _ in
            // Half-point cells land on whole pixels at 2x. Below 10.5pt (the 6pt Planner dot) the grid just scales.
            let cell = ctx.size >= 10.5 ? (ctx.size / 7 * 2).rounded(.down) / 2 : ctx.size / 7
            let origin = ((ctx.size - cell * 7) / 2 * 2).rounded(.down) / 2
            var lit = Path()
            for (y, row) in PhosphorSprite.rows(mood: ctx.mood, phase: ctx.phase).enumerated() {
                for (x, mark) in row.enumerated() where mark == "#" {
                    lit.addRect(CGRect(x: origin + CGFloat(x) * cell, y: origin + CGFloat(y) * cell, width: cell, height: cell))
                }
            }
            context.fill(lit, with: .color(ctx.color))
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

extension ThemePack {
    /// How far the raster lines mix from the ground toward the alive colour. Every ink holds 4.5:1 over a line at this level.
    static let phosphorRasterLevel = 0.10
}

private extension ThemeEffect {
    /// A tube: raster lines of the alive colour, corners falling off to the band's black, and one slow refresh bar.
    static let phosphorRaster = ThemeEffect(id: "phosphor-raster") { ctx in
        let p = ctx.theme.palette
        let line = ThemePalette.mix(p.ground, p.aliveFill, ThemePack.phosphorRasterLevel)
        ZStack(alignment: .top) {
            Canvas { context, size in
                var lines = Path()
                for y in stride(from: 0, to: size.height, by: 3) {
                    lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                }
                context.fill(lines, with: .color(line))
            }
            GeometryReader { geo in
                let reach = max(geo.size.width, geo.size.height)
                RadialGradient(colors: [.clear, p.bandBlack.opacity(0.5)], center: .center, startRadius: reach * 0.3, endRadius: reach * 0.72)
            }
            TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates)) { timeline in
                GeometryReader { geo in
                    let bar: CGFloat = 64
                    let t = ctx.animates ? timeline.date.timeIntervalSinceReferenceDate : 0
                    let y = ctx.animates
                        ? CGFloat(t.truncatingRemainder(dividingBy: 9) / 9) * (geo.size.height + bar) - bar
                        : geo.size.height * 0.3 - bar / 2
                    LinearGradient(colors: [.clear, p.aliveFill.opacity(0.03), .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: bar)
                        .offset(y: y)
                }
            }
        }
    }
}
