import SwiftUI

extension ThemePack {
    /// Volt Brutal: an acid-chartreuse industrial chassis on oiled olive-black. Hard corners, monospace type,
    /// a notched signal block creature, and an architectural hairline grid with corner registration ticks.
    static let voltBrutal: ThemePack = {
        func hex(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r / 255.0, green: g / 255.0, blue: b / 255.0) }
        let palette = ThemePalette.dark(
            ground: hex(11, 14, 6),             // #0B0E06
            well: hex(23, 29, 13),              // #171D0D
            inkPrimary: hex(237, 245, 220),     // #EDF5DC
            inkSecondary: hex(179, 194, 155),   // #B3C29B
            inkDim: hex(115, 128, 94),          // #73805E, shapes and rules
            inkDimText: hex(138, 152, 116),     // #8A9874, 4.5:1 on ground and well
            slateDeep: hex(88, 102, 66),        // #586642, 3:1 on ground and black: asleep block has no ring
            alive: hex(157, 255, 26),           // #9DFF1A, 85.7 deg acid chartreuse
            fault: hex(255, 100, 100)           // #FF6464, 0.0 deg red: holds 4.5:1 on the Increase Contrast well
        )

        return ThemePack(
            id: "volt-brutal",
            displayName: "Volt Brutal",
            accentLabel: String(localized: "Chartreuse"),
            momentsLabel: String(localized: "Signal block · grid"),
            palette: palette,
            typography: ThemeTypography(design: .monospaced, customFamily: nil, headlineFollowsPack: true),
            avatar: .dot,
            corners: .square,
            motion: .lively,
            glow: .bright,
            colorScheme: nil,
            twinId: "volt-paper",
            moments: [.glowReveal],
            backdrop: .voltGrid,
            creature: .voltBlock,
            framing: ThemeFraming(strokeWidth: 1.5, strokeOpacity: 0.72, usesPrimaryStroke: false, shadowOffset: 2.0),
            material: .block
        )
    }()
}

private enum VoltBlockShape {
    /// Four discrete equaliser bar-height frames for the working signal block (values 0.25 ... 1.0).
    static let stepFrames: [[CGFloat]] = [
        [0.95, 0.55, 0.78],
        [0.45, 1.00, 0.60],
        [0.72, 0.40, 0.95],
        [1.00, 0.72, 0.42],
    ]

    static func bars(for phase: Double) -> [CGFloat] {
        let step = abs(Int((phase / 0.25).rounded(.down))) % stepFrames.count
        return stepFrames[step]
    }

    /// Chamfered industrial block with a sharp 45-degree top-right corner notch.
    static func notchedChassis(in rect: CGRect, cut: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private extension ThemeCreature {
    /// A brutalist notched signal block: solid chassis with a 4-step quantized equaliser window while working,
    /// full notched warning slab with an exclamation slot when it needs you, hollow frame with a resting dash
    /// when idle, and a low datum bar flanked by ticks asleep.
    static let voltBlock = ThemeCreature(id: "volt-block", label: String(localized: "Signal block")) { ctx in
        Canvas { context, _ in
            let s = ctx.size
            let inset = s >= 12 ? 0.5 : 0
            let box = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
            let cut = max(1.5, box.width * 0.26)
            let lineWidth = max(1.0, (s * 0.11).rounded(.down))

            switch ctx.mood {
            case .working:
                let chassis = VoltBlockShape.notchedChassis(in: box, cut: cut)
                context.fill(chassis, with: .color(ctx.color))
                if let outline = ctx.outline {
                    context.stroke(chassis, with: .color(outline), lineWidth: max(0.75, s * 0.06))
                }
                guard s >= 10 else { return }
                let pad = max(1.5, (box.width * 0.16).rounded(.down))
                let windowRect = CGRect(
                    x: box.minX + pad,
                    y: box.minY + max(pad, box.height * 0.28),
                    width: box.width - pad * 2,
                    height: box.height - pad - max(pad, box.height * 0.28)
                )
                context.fill(Path(windowRect), with: .color(ctx.ink))
                let barHeights = VoltBlockShape.bars(for: ctx.phase)
                let gap = max(1.0, (windowRect.width * 0.10).rounded(.down))
                let barWidth = max(1.0, (windowRect.width - gap * 2 - 2) / 3)
                let barAreaW = barWidth * 3 + gap * 2
                let startX = windowRect.minX + (windowRect.width - barAreaW) / 2
                let innerH = max(1.0, windowRect.height - 2)
                for (i, level) in barHeights.enumerated() {
                    let h = max(1.0, (innerH * level).rounded(.up))
                    let bar = CGRect(
                        x: startX + CGFloat(i) * (barWidth + gap),
                        y: windowRect.maxY - 1 - h,
                        width: barWidth,
                        height: h
                    )
                    context.fill(Path(bar), with: .color(ctx.color))
                }

            case .needsYou:
                let chassis = VoltBlockShape.notchedChassis(in: box, cut: cut)
                context.fill(chassis, with: .color(ctx.color))
                if let outline = ctx.outline {
                    context.stroke(chassis, with: .color(outline), lineWidth: max(0.75, s * 0.06))
                }
                guard s >= 10 else { return }
                let stemW = max(1.5, (box.width * 0.20).rounded())
                let stemH = max(2.0, (box.height * 0.36).rounded())
                let dotH = max(1.5, (box.height * 0.14).rounded())
                let cx = box.midX - stemW / 2
                let totalH = stemH + max(1.5, box.height * 0.10) + dotH
                let topY = box.midY - totalH / 2 + box.height * 0.04
                context.fill(Path(CGRect(x: cx, y: topY, width: stemW, height: stemH)), with: .color(ctx.ink))
                context.fill(Path(CGRect(x: cx, y: topY + totalH - dotH, width: stemW, height: dotH)), with: .color(ctx.ink))

            case .idle:
                let frame = box.insetBy(dx: lineWidth / 2, dy: lineWidth / 2)
                let path = VoltBlockShape.notchedChassis(in: frame, cut: cut * 0.85)
                if let outline = ctx.outline {
                    context.stroke(path, with: .color(outline), lineWidth: lineWidth + max(0.75, s * 0.07))
                }
                context.stroke(path, with: .color(ctx.color), lineWidth: lineWidth)
                if s >= 10 {
                    let dashW = max(2.0, box.width * 0.44)
                    let dashH = max(1.0, (s * 0.10).rounded(.down))
                    let dash = CGRect(x: box.midX - dashW / 2, y: box.midY - dashH / 2, width: dashW, height: dashH)
                    context.fill(Path(dash), with: .color(ctx.color))
                }

            case .asleep:
                let barH = max(1.5, (box.height * 0.20).rounded(.down))
                let barY = box.maxY - barH - max(0.5, box.height * 0.08)
                let datum = CGRect(x: box.minX, y: barY, width: box.width, height: barH)
                if let outline = ctx.outline {
                    context.fill(Path(datum.insetBy(dx: -0.5, dy: -0.5)), with: .color(outline))
                }
                context.fill(Path(datum), with: .color(ctx.color))
                if s >= 12 {
                    let tickW = max(1.0, (box.width * 0.12).rounded(.down))
                    let tickH = max(1.0, (box.height * 0.14).rounded(.down))
                    context.fill(Path(CGRect(x: box.minX, y: barY - tickH, width: tickW, height: tickH)), with: .color(ctx.color))
                    context.fill(Path(CGRect(x: box.maxX - tickW, y: barY - tickH, width: tickW, height: tickH)), with: .color(ctx.color))
                }
            }
        }
        .frame(width: ctx.size, height: ctx.size)
    }
}

private extension ThemeEffect {
    /// An industrial hairline chassis grid with `+` registration crosshairs, corner L-brackets, a top structural
    /// seam rule, and a stepped telemetry tick along the seam when animation is active.
    static let voltGrid = ThemeEffect(id: "volt-grid") { ctx in
        let p = ctx.theme.palette
        // Capped at <= 0.12 mix so every text ink holds >= 4.79:1 over every pixel under every Accent choice.
        let gridLine = ThemePalette.mix(p.ground, p.aliveFill, 0.06)
        let crosshair = ThemePalette.mix(p.ground, p.aliveFill, 0.10)
        let structural = ThemePalette.mix(p.ground, p.aliveFill, 0.12)

        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                let step: CGFloat = 28
                var lines = Path()
                for x in stride(from: step, to: size.width, by: step) {
                    lines.addRect(CGRect(x: x, y: 0, width: 1, height: size.height))
                }
                for y in stride(from: step, to: size.height, by: step) {
                    lines.addRect(CGRect(x: 0, y: y, width: size.width, height: 1))
                }
                context.fill(lines, with: .color(gridLine))

                var ticks = Path()
                let arm: CGFloat = 3
                for x in stride(from: step * 2, to: size.width, by: step * 2) {
                    for y in stride(from: step * 2, to: size.height, by: step * 2) {
                        ticks.addRect(CGRect(x: x - arm, y: y, width: arm * 2 + 1, height: 1))
                        ticks.addRect(CGRect(x: x, y: y - arm, width: 1, height: arm * 2 + 1))
                    }
                }
                context.fill(ticks, with: .color(crosshair))

                // Top structural seam rule and inset L-brackets framing the chassis below the band.
                var frame = Path()
                frame.addRect(CGRect(x: 0, y: 0, width: size.width, height: 1))
                let margin: CGFloat = 8
                let leg: CGFloat = min(12, min(size.width, size.height) * 0.25)
                let stroke: CGFloat = 1.5
                if size.width > margin * 2 + leg, size.height > margin * 2 + leg {
                    // Top-left
                    frame.addRect(CGRect(x: margin, y: margin, width: leg, height: stroke))
                    frame.addRect(CGRect(x: margin, y: margin, width: stroke, height: leg))
                    // Top-right
                    frame.addRect(CGRect(x: size.width - margin - leg, y: margin, width: leg, height: stroke))
                    frame.addRect(CGRect(x: size.width - margin - stroke, y: margin, width: stroke, height: leg))
                    // Bottom-left
                    frame.addRect(CGRect(x: margin, y: size.height - margin - stroke, width: leg, height: stroke))
                    frame.addRect(CGRect(x: margin, y: size.height - margin - leg, width: stroke, height: leg))
                    // Bottom-right
                    frame.addRect(CGRect(x: size.width - margin - leg, y: size.height - margin - stroke, width: leg, height: stroke))
                    frame.addRect(CGRect(x: size.width - margin - stroke, y: size.height - margin - leg, width: stroke, height: leg))
                }
                context.fill(frame, with: .color(structural))
            }

            TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !ctx.animates)) { timeline in
                Canvas { context, size in
                    let t = ctx.animates ? timeline.date.timeIntervalSinceReferenceDate : 0
                    let slots = 8
                    let activeSlot = ctx.animates ? abs(Int((t / 0.5).rounded(.down))) % slots : 0
                    let segW: CGFloat = max(12, size.width / CGFloat(slots))
                    let blipW = min(22, segW * 0.45)
                    let x = CGFloat(activeSlot) * segW + (segW - blipW) / 2
                    context.fill(Path(CGRect(x: x, y: 0, width: blipW, height: 2)), with: .color(structural))
                }
                .frame(height: 2)
            }
        }
    }
}
