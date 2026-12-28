import SwiftUI

/// What every face can wear, one choice for all of them; absent means none.
/// Adapted from omarchy-agent-notch; see CREDITS.md.
enum MascotAccessory: String, CaseIterable, Identifiable, Sendable {
    case hat, cowboy, crown, party, bow, headphones, helmet, mask, glasses, shades

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .hat: String(localized: "Top hat")
        case .cowboy: String(localized: "Cowboy hat")
        case .crown: String(localized: "Crown")
        case .party: String(localized: "Party hat")
        case .bow: String(localized: "Bow")
        case .headphones: String(localized: "Headphones")
        case .helmet: String(localized: "Helmet")
        case .mask: String(localized: "Mask")
        case .glasses: String(localized: "Glasses")
        case .shades: String(localized: "Sunglasses")
        }
    }

    /// Like `MascotFaceArt.extent`, in body diameters from the body centre, bob and tilt included.
    /// Zero for what stays on the face.
    var extent: (up: CGFloat, side: CGFloat) {
        switch self {
        case .hat: (1.02, 0.47)
        case .cowboy: (0.94, 0.63)
        case .crown: (0.96, 0.43)
        case .party: (1.12, 0.29)
        case .bow: (0.66, 0.60)
        case .headphones: (0.68, 0.66)
        case .helmet: (0.71, 0.62)
        case .mask, .glasses, .shades: (0, 0)
        }
    }

    private static func rgb(_ hex: UInt32) -> Color { MascotFaceArt.rgb(hex) }

    /// The mask lies under the eyes, which keep their mood; everything else is worn over them.
    var sitsUnderEyes: Bool { self == .mask }

    /// Draws around the body centre, `s` body diameters. `eyes` is where the face's eyes are, for the mask's holes.
    func draw(_ ctx: GraphicsContext, s: Double, eyes: CGPoint) {
        let ink = MascotFaceArt.ink
        func stroke(_ p: Path, _ c: Color, _ w: Double) { ctx.stroke(p, with: .color(c), style: MascotFaceArt.round(w)) }
        func fill(_ p: Path, _ c: Color) { ctx.fill(p, with: .color(c)) }
        func grad(_ a: UInt32, _ b: UInt32, _ y0: Double, _ y1: Double) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: [Self.rgb(a), Self.rgb(b)]), startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1))
        }
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double = 0) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
        }
        func oval(_ cx: Double, _ cy: Double, _ w: Double, _ h: Double, rot: Double = 0) -> Path { MascotFaceArt.oval(cx, cy, w, h, rot: rot) }
        func gleam(_ x: Double, _ y: Double, _ w: Double, _ h: Double, rot: Double = -0.5, _ a: Double = 0.5) {
            fill(oval(x, y, w, h, rot: rot), .white.opacity(a))
        }
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: s * x, y: s * y) }
        func line(_ a: CGPoint, _ b: CGPoint) -> Path {
            var p = Path()
            p.move(to: a); p.addLine(to: b)
            return p
        }

        switch self {
        case .hat:
            // Lighter than the original: a near-black hat vanishes on the black band.
            ctx.fill(box(-s * 0.25, -s * 0.92, s * 0.5, s * 0.44, s * 0.04), with: .linearGradient(
                Gradient(colors: [Self.rgb(0x565666), Self.rgb(0x363642), Self.rgb(0x565666)]),
                startPoint: CGPoint(x: -s * 0.25, y: 0), endPoint: CGPoint(x: s * 0.25, y: 0)))
            ctx.fill(box(-s * 0.4, -s * 0.53, s * 0.8, s * 0.08, s * 0.04), with: grad(0x5A5A6A, 0x34343F, -s * 0.53, -s * 0.45))
            fill(box(-s * 0.25, -s * 0.62, s * 0.5, s * 0.085), Self.rgb(0xC0392B))
            fill(box(-s * 0.045, -s * 0.635, s * 0.09, s * 0.115, s * 0.015), Self.rgb(0xF2C94C))
            fill(box(-s * 0.19, -s * 0.86, s * 0.035, s * 0.2, s * 0.015), .white.opacity(0.18))
        case .cowboy:
            var brim = Path()
            brim.move(to: point(-0.56, -0.58))
            brim.addQuadCurve(to: point(0.56, -0.58), control: point(0, -0.36))
            brim.addQuadCurve(to: point(-0.56, -0.58), control: point(0, -0.5))
            ctx.fill(brim, with: grad(0xB07A40, 0x7A4F24, -s * 0.58, -s * 0.4))
            var top = Path()
            top.move(to: point(-0.24, -0.5))
            top.addQuadCurve(to: point(-0.18, -0.84), control: point(-0.27, -0.8))
            top.addQuadCurve(to: point(0, -0.76), control: point(-0.08, -0.82))
            top.addQuadCurve(to: point(0.18, -0.84), control: point(0.08, -0.82))
            top.addQuadCurve(to: point(0.24, -0.5), control: point(0.27, -0.8))
            top.closeSubpath()
            ctx.fill(top, with: grad(0xA8733A, 0x835629, -s * 0.84, -s * 0.5))
            fill(box(-s * 0.235, -s * 0.59, s * 0.47, s * 0.07), Self.rgb(0x54381C))
            fill(oval(0, -s * 0.555, s * 0.07, s * 0.05), Self.rgb(0xE8C468))
        case .crown:
            var p = Path()
            p.move(to: point(-0.27, -0.46))
            p.addLines([point(-0.27, -0.46), point(-0.3, -0.8), point(-0.14, -0.66), point(0, -0.84),
                        point(0.14, -0.66), point(0.3, -0.8), point(0.27, -0.46)])
            p.closeSubpath()
            ctx.fill(p, with: grad(0xFFE680, 0xD99A00, -s * 0.8, -s * 0.46))
            ctx.fill(box(-s * 0.275, -s * 0.52, s * 0.55, s * 0.06, s * 0.02), with: grad(0xF2B81C, 0xB8860B, -s * 0.52, -s * 0.46))
            for (x, y, c) in [(-0.3, -0.8, UInt32(0xFF5A6E)), (0, -0.84, 0x4CC9F0), (0.3, -0.8, 0xFF5A6E)] {
                fill(oval(s * x, s * y, s * 0.075, s * 0.075), Self.rgb(c))
            }
        case .party:
            var cone = Path()
            cone.addLines([point(-0.2, -0.45), point(0.2, -0.45), point(0, -0.95)])
            cone.closeSubpath()
            ctx.fill(cone, with: grad(0xFF5FA2, 0x7C5CFF, -s * 0.95, -s * 0.45))
            for (x, y, c) in [(-0.07, -0.55, UInt32(0xFFE066)), (0.08, -0.62, 0x7FE5C3), (-0.02, -0.74, 0xFFE066)] {
                fill(oval(s * x, s * y, s * 0.06, s * 0.06), Self.rgb(c))
            }
            fill(oval(0, -s * 0.95, s * 0.13, s * 0.13), .white)
            fill(oval(0, -s * 0.45, s * 0.42, s * 0.05), Self.rgb(0xFFE066))
        case .bow:
            for side in [-1.0, 1.0] {
                var loop = Path()
                loop.addLines([point(0.28, -0.4), point(0.28 + side * 0.23, -0.54), point(0.28 + side * 0.23, -0.26)])
                loop.closeSubpath()
                fill(loop, Self.rgb(0xFF5FA2))
                stroke(loop, Self.rgb(0xFF5FA2), s * 0.03)
            }
            fill(oval(s * 0.28, -s * 0.4, s * 0.11, s * 0.11), Self.rgb(0xC74A7E))
            gleam(s * 0.255, -s * 0.425, s * 0.04, s * 0.025)
        case .headphones:
            var band = Path()
            band.addArc(center: point(0, -0.02), radius: s * 0.52, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            stroke(band, Self.rgb(0x6A6A7A), s * 0.075)
            for side in [-1.0, 1.0] {
                let cup = CGRect(x: side * s * 0.53 - s * 0.085, y: -s * 0.16, width: s * 0.17, height: s * 0.32)
                ctx.fill(Path(roundedRect: cup, cornerRadius: s * 0.07), with: grad(0x77778A, 0x4A4A57, -s * 0.16, s * 0.16))
                fill(Path(roundedRect: cup.insetBy(dx: s * 0.035, dy: s * 0.05), cornerRadius: s * 0.04), Self.rgb(0x2A2A33))
                fill(oval(side * s * 0.53, 0, s * 0.05, s * 0.05), Self.rgb(0x5AD1E6))
            }
        case .helmet:
            var dome = Path()
            dome.addArc(center: point(0, -0.06), radius: s * 0.54, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            dome.closeSubpath()
            ctx.fill(dome, with: grad(0xE3E7EE, 0x7C8492, -s * 0.6, -s * 0.06))
            stroke(line(point(0, -0.57), point(0, -0.1)), Self.rgb(0x5B6270).opacity(0.55), s * 0.03)
            fill(box(-s * 0.56, -s * 0.1, s * 1.12, s * 0.06, s * 0.02), Self.rgb(0x555C69))
            gleam(-s * 0.26, -s * 0.42, s * 0.2, s * 0.08, rot: -0.7, 0.55)
        case .mask:
            var m = Path()
            m.move(to: point(-0.46, -0.06))
            m.addQuadCurve(to: point(0, -0.1), control: point(-0.22, -0.14))
            m.addQuadCurve(to: point(0.46, -0.06), control: point(0.22, -0.14))
            m.addQuadCurve(to: point(0.34, 0.17), control: point(0.5, 0.1))
            m.addQuadCurve(to: point(0, 0.13), control: point(0.16, 0.2))
            m.addQuadCurve(to: point(-0.34, 0.17), control: point(-0.16, 0.2))
            m.addQuadCurve(to: point(-0.46, -0.06), control: point(-0.5, 0.1))
            ctx.fill(m, with: grad(0x454556, 0x24242E, -s * 0.14, s * 0.18))
            for side in [-1.0, 1.0] { fill(oval(eyes.x + side * s * 0.17, eyes.y, s * 0.2, s * 0.25), .white) }
        case .glasses:
            for side in [-1.0, 1.0] {
                let lens = CGRect(x: side * s * 0.17 - s * 0.125, y: -s * 0.1, width: s * 0.25, height: s * 0.25)
                fill(Path(ellipseIn: lens), Self.rgb(0x9FD8FF).opacity(0.16))
                stroke(Path(ellipseIn: lens), ink, s * 0.035)
                gleam(lens.minX + s * 0.07, lens.minY + s * 0.06, s * 0.07, s * 0.025, rot: -0.7, 0.6)
                stroke(line(point(side * 0.295, 0), point(side * 0.47, -0.02)), ink, s * 0.03)
            }
            stroke(line(point(-0.045, 0.01), point(0.045, 0.01)), ink, s * 0.035)
        case .shades:
            for side in [-1.0, 1.0] {
                let lens = CGRect(x: side * s * 0.17 - s * 0.14, y: -s * 0.09, width: s * 0.28, height: s * 0.21)
                ctx.fill(Path(roundedRect: lens, cornerRadius: s * 0.08), with: grad(0x2C2C36, 0x0A0A0E, lens.minY, lens.maxY))
                gleam(lens.minX + s * 0.08, lens.minY + s * 0.05, s * 0.1, s * 0.03, rot: -0.55, 0.55)
                stroke(line(point(side * 0.31, -0.03), point(side * 0.48, -0.05)), ink, s * 0.03)
            }
            stroke(line(point(-0.04, -0.04), point(0.04, -0.04)), ink, s * 0.04)
        }
    }
}
