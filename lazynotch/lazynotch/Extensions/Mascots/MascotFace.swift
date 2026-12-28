import AppKit
import SwiftUI

/// The four faces (Orb, Cat, Dog, Hamster), adapted from omarchy-agent-notch; see CREDITS.md.
/// Drawn around the body's centre, `s` points across, in the face's own tint. The mood glow is the caller's shadow.
enum MascotFaceArt {
    enum Look: Equatable { case needsYou, working, idle, asleep, done, error, thinking }

    static func look(mood: PetMood, emotion: MascotEmotion.Kind, thinking: Bool) -> Look {
        switch mood {
        case .needsYou: .needsYou
        case .asleep: .asleep
        case .working: thinking ? .thinking : .working
        case .idle:
            if thinking { .thinking } else {
                switch emotion {
                case .happy, .elated: .done
                case .sad, .sob: .error
                case .neutral: .idle
                }
            }
        }
    }

    /// The body's diameter in a `size` square; it stands on the bottom edge.
    static let bodyScale: CGFloat = 0.85

    static func tickInterval(mood: PetMood) -> TimeInterval { mood == .idle ? 1 / 12 : 1 / 24 }

    /// Unit-ish vector from the face toward the pointer, both in screen points (y up), answered in canvas axes (y down).
    static func gaze(pointer: CGPoint, centre: CGPoint) -> CGPoint {
        let dx = pointer.x - centre.x, dy = centre.y - pointer.y
        let d = max(1, hypot(dx, dy))
        let k = min(1, d / 60)
        return CGPoint(x: dx / d * k, y: dy / d * k)
    }

    static func tint(_ kind: MascotKind) -> Color {
        switch kind {
        case .faceCat: rgb(0xA9A4C4)
        case .faceDog: rgb(0xD9BC93)
        case .faceHamster: rgb(0xEAD3B8)
        default: rgb(0x8FA8FF)
        }
    }

    static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }

    static let ink = rgb(0x141418)
    private static let pink = rgb(0xF4A6B8)
    private static let brown = rgb(0x6B3F22)

    static func oval(_ cx: Double, _ cy: Double, _ w: Double, _ h: Double, rot: Double = 0) -> Path {
        Path(ellipseIn: CGRect(x: cx - w / 2, y: cy - h / 2, width: w, height: h))
            .applying(CGAffineTransform(translationX: -cx, y: -cy).concatenating(CGAffineTransform(rotationAngle: rot))
                .concatenating(CGAffineTransform(translationX: cx, y: cy)))
    }

    private static func triangle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Path {
        var p = Path()
        p.move(to: a); p.addLine(to: b); p.addLine(to: c); p.closeSubpath()
        return p
    }

    static func round(_ width: Double) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }

    /// Draws into a canvas centred on the mascot's `size` square.
    static func draw(
        _ gc: GraphicsContext, canvas: CGSize, size: CGFloat, kind: MascotKind, look: Look, t: Double,
        gaze: CGPoint = .zero, accessory: MascotAccessory? = nil
    ) {
        let s = Double(size * bodyScale)
        var bobY = 0.0, lookX = 0.0, lookY = 0.0, tilt = 0.0, open = 1.0
        switch look {
        case .idle:
            let phase = t.truncatingRemainder(dividingBy: 4.3)
            // t = 0 is the still frame, which keeps its eyes open.
            if t > 0, phase < 0.16 { open = 0.1 + 0.9 * abs(phase - 0.08) / 0.08 }
            lookX = sin(t * 0.5) * 0.04 * s
        case .thinking:
            lookX = sin(t * 1.8) * 0.07 * s; lookY = -0.05 * s; tilt = sin(t * 1.2) * 4
        case .working:
            lookX = sin(t * 6) * 0.08 * s; bobY = sin(t * 9) * 0.02 * s; open = 0.85
        case .needsYou:
            lookY = -0.07 * s; bobY = -abs(sin(t * 3.2)) * 0.07 * s; tilt = sin(t * 6.4) * 3
        case .done:
            bobY = -abs(sin(t * 2.5)) * 0.05 * s
        case .asleep:
            bobY = sin(t * 1.1) * 0.01 * s
        case .error: break
        }
        // Follow the pointer when nothing more dramatic is going on.
        if [.idle, .thinking, .needsYou, .done].contains(look), gaze != .zero {
            lookX = gaze.x * 0.09 * s; lookY = gaze.y * 0.07 * s
        }

        var faded = gc
        if look == .asleep { faded.opacity = 0.72 }
        // One layer, so a resting face fades as a whole and its parts don't show through each other.
        faded.drawLayer { layer in
            var ctx = layer
            ctx.translateBy(x: canvas.width / 2, y: (canvas.height + size) / 2 - s / 2 + bobY)
            ctx.rotate(by: .degrees(tilt))
            paint(ctx, kind: kind, look: look, s: s, t: t, eyes: CGPoint(x: lookX, y: lookY), open: open, accessory: accessory)
        }
    }

    private static func paint(_ ctx: GraphicsContext, kind: MascotKind, look: Look, s: Double, t: Double, eyes: CGPoint, open: Double, accessory: MascotAccessory?) {
        let base = tint(kind)
        let happy = look == .done || look == .working
        drawBehind(ctx, kind: kind, s: s, t: t, base: base, happy: happy)

        ctx.fill(Path(ellipseIn: CGRect(x: -s / 2, y: -s / 2, width: s, height: s)), with: .linearGradient(
            Gradient(colors: [base.mix(with: .white, by: 0.2), base, base.mix(with: .black, by: 0.3)]),
            startPoint: CGPoint(x: 0, y: -s / 2), endPoint: CGPoint(x: 0, y: s / 2)))

        var shine = ctx
        shine.translateBy(x: -s * 0.15, y: -s * 0.27)
        shine.rotate(by: .degrees(-28))
        shine.opacity *= 0.45
        shine.fill(oval(0, 0, s * 0.34, s * 0.21), with: .color(.white))

        drawFace(ctx, kind: kind, s: s, t: t, base: base, happy: happy)

        let cy = eyes.y + (look == .asleep ? s * 0.08 : s * 0.02)
        let worn = CGPoint(x: eyes.x, y: cy)
        if let accessory, accessory.sitsUnderEyes { accessory.draw(ctx, s: s, eyes: worn) }
        for side in [-1.0, 1.0] {
            drawEye(ctx, s: s, at: CGPoint(x: eyes.x + side * s * 0.17, y: cy), look: look, open: open)
        }
        if let accessory, !accessory.sitsUnderEyes { accessory.draw(ctx, s: s, eyes: worn) }
    }

    private static func drawEye(_ ctx: GraphicsContext, s: Double, at c: CGPoint, look: Look, open: Double) {
        var p = Path()
        switch look {
        case .done:
            p.move(to: CGPoint(x: c.x - s * 0.065, y: c.y + s * 0.04))
            p.addQuadCurve(to: CGPoint(x: c.x + s * 0.065, y: c.y + s * 0.04), control: CGPoint(x: c.x, y: c.y - s * 0.1))
            ctx.stroke(p, with: .color(ink), style: round(s * 0.065))
        case .error:
            let d = s * 0.055
            p.move(to: CGPoint(x: c.x - d, y: c.y - d)); p.addLine(to: CGPoint(x: c.x + d, y: c.y + d))
            p.move(to: CGPoint(x: c.x + d, y: c.y - d)); p.addLine(to: CGPoint(x: c.x - d, y: c.y + d))
            ctx.stroke(p, with: .color(ink), style: round(s * 0.055))
        case .asleep:
            p.move(to: CGPoint(x: c.x - s * 0.06, y: c.y)); p.addLine(to: CGPoint(x: c.x + s * 0.06, y: c.y))
            ctx.stroke(p, with: .color(ink), style: round(s * 0.045))
        case .needsYou, .working, .idle, .thinking:
            let w = s * (look == .needsYou ? 0.14 : 0.12)
            let h = max(s * 0.02, s * (look == .needsYou ? 0.23 : 0.2) * open)
            ctx.fill(Path(roundedRect: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h), cornerRadius: w / 2), with: .color(ink))
        }
    }

    /// Ears and tails, behind the body.
    private static func drawBehind(_ ctx: GraphicsContext, kind: MascotKind, s: Double, t: Double, base: Color, happy: Bool) {
        switch kind {
        case .faceCat:
            for side in [-1.0, 1.0] {
                let outer = triangle(CGPoint(x: side * s * 0.45, y: -s * 0.1), CGPoint(x: side * s * 0.39, y: -s * 0.62),
                                     CGPoint(x: side * s * 0.1, y: -s * 0.43))
                ctx.fill(outer, with: .color(base))
                ctx.stroke(outer, with: .color(base), style: round(s * 0.06))
                let inner = triangle(CGPoint(x: side * s * 0.39, y: -s * 0.2), CGPoint(x: side * s * 0.36, y: -s * 0.52),
                                     CGPoint(x: side * s * 0.19, y: -s * 0.4))
                ctx.fill(inner, with: .color(pink))
            }
            var tail = Path()
            tail.move(to: CGPoint(x: s * 0.36, y: s * 0.3))
            tail.addQuadCurve(to: CGPoint(x: s * 0.68 + sin(t * (happy ? 6 : 2)) * s * 0.08, y: -s * 0.1), control: CGPoint(x: s * 0.7, y: s * 0.46))
            ctx.stroke(tail, with: .color(base.mix(with: .black, by: 0.3)), style: round(s * 0.11))
        case .faceDog:
            // Long floppy ears in a warm brown, so they don't read as monkey ears.
            let ear = base.mix(with: brown, by: 0.62)
            for side in [-1.0, 1.0] {
                ctx.fill(oval(side * s * 0.5, s * 0.1, s * 0.3, s * 0.66, rot: side * (0.16 + sin(t * 3 + side) * 0.05)), with: .color(ear))
            }
            var tail = Path()
            tail.move(to: CGPoint(x: s * 0.36, y: s * 0.3))
            tail.addQuadCurve(to: CGPoint(x: s * 0.66 + sin(t * (happy ? 14 : 3)) * s * 0.08, y: s * 0.02), control: CGPoint(x: s * 0.6, y: s * 0.3))
            ctx.stroke(tail, with: .color(ear), style: round(s * 0.1))
        case .faceHamster:
            for side in [-1.0, 1.0] {
                ctx.fill(oval(side * s * 0.34, -s * 0.42, s * 0.3, s * 0.3), with: .color(base))
                ctx.fill(oval(side * s * 0.34, -s * 0.42, s * 0.18, s * 0.18), with: .color(pink))
            }
        default: break
        }
    }

    /// Muzzle, cheeks and whiskers, on the body and under the eyes.
    private static func drawFace(_ ctx: GraphicsContext, kind: MascotKind, s: Double, t: Double, base: Color, happy: Bool) {
        switch kind {
        case .faceCat:
            var stripes = Path()
            for (dx, length) in [(-0.09, 0.1), (0.0, 0.13), (0.09, 0.1)] {
                stripes.move(to: CGPoint(x: s * dx, y: -s * 0.47)); stripes.addLine(to: CGPoint(x: s * dx, y: -s * (0.47 - length)))
            }
            ctx.stroke(stripes, with: .color(base.mix(with: .black, by: 0.28).opacity(0.7)), style: round(s * 0.035))
            for side in [-1.0, 1.0] { ctx.fill(oval(side * s * 0.29, s * 0.2, s * 0.16, s * 0.1), with: .color(pink.opacity(0.4))) }
            ctx.fill(triangle(CGPoint(x: -s * 0.05, y: s * 0.1), CGPoint(x: s * 0.05, y: s * 0.1), CGPoint(x: 0, y: s * 0.16)), with: .color(pink))
            var mouth = Path()
            mouth.move(to: CGPoint(x: 0, y: s * 0.15)); mouth.addLine(to: CGPoint(x: 0, y: s * 0.19))
            mouth.move(to: CGPoint(x: -s * 0.07, y: s * 0.2))
            mouth.addQuadCurve(to: CGPoint(x: 0, y: s * 0.19), control: CGPoint(x: -s * 0.035, y: s * 0.24))
            mouth.addQuadCurve(to: CGPoint(x: s * 0.07, y: s * 0.2), control: CGPoint(x: s * 0.035, y: s * 0.24))
            ctx.stroke(mouth, with: .color(ink.opacity(0.55)), style: round(s * 0.018))
            var whiskers = Path()
            for side in [-1.0, 1.0] {
                for k in [-1.0, 0.0, 1.0] {
                    whiskers.move(to: CGPoint(x: side * s * 0.14, y: s * 0.16 + k * s * 0.02))
                    whiskers.addQuadCurve(to: CGPoint(x: side * s * 0.42, y: s * 0.15 + k * s * 0.08),
                                          control: CGPoint(x: side * s * 0.28, y: s * 0.13 + k * s * 0.04))
                }
            }
            ctx.stroke(whiskers, with: .color(.white.opacity(0.7)), style: round(s * 0.016))
        case .faceDog:
            ctx.fill(oval(s * 0.17, 0, s * 0.3, s * 0.34, rot: 0.2), with: .color(base.mix(with: brown, by: 0.62).opacity(0.9)))
            ctx.fill(oval(0, s * 0.22, s * 0.5, s * 0.34), with: .color(base.mix(with: .white, by: 0.6)))
            ctx.fill(oval(0, s * 0.13, s * 0.16, s * 0.1), with: .color(ink))
            var mouth = Path()
            mouth.move(to: CGPoint(x: 0, y: s * 0.18)); mouth.addLine(to: CGPoint(x: 0, y: s * 0.25))
            mouth.move(to: CGPoint(x: -s * 0.09, y: s * 0.27))
            mouth.addQuadCurve(to: CGPoint(x: 0, y: s * 0.25), control: CGPoint(x: -s * 0.05, y: s * 0.31))
            mouth.addQuadCurve(to: CGPoint(x: s * 0.09, y: s * 0.27), control: CGPoint(x: s * 0.05, y: s * 0.31))
            ctx.stroke(mouth, with: .color(ink.opacity(0.7)), style: round(s * 0.02))
            if happy {
                let length = s * (0.1 + 0.025 * sin(t * 8))
                ctx.fill(Path(roundedRect: CGRect(x: -s * 0.05, y: s * 0.27, width: s * 0.1, height: length), cornerRadius: s * 0.05), with: .color(pink))
            }
        case .faceHamster:
            // A nut-brown cap: the original gold sat too close to needs-you amber.
            ctx.fill(oval(0, -s * 0.28, s * 0.66, s * 0.36), with: .color(base.mix(with: rgb(0x8A5A44), by: 0.7).opacity(0.92)))
            ctx.fill(oval(-s * 0.08, -s * 0.36, s * 0.2, s * 0.08, rot: -0.3), with: .color(.white.opacity(0.28)))
            for side in [-1.0, 1.0] {
                ctx.fill(oval(side * s * 0.31, s * 0.17, s * 0.27, s * 0.22), with: .color(pink.opacity(0.6)))
                ctx.fill(oval(side * s * 0.27, s * 0.13, s * 0.09, s * 0.05, rot: -0.4 * side), with: .color(.white.opacity(0.3)))
            }
            ctx.fill(oval(0, s * 0.1, s * 0.07, s * 0.045), with: .color(pink))
            var whiskers = Path()
            for side in [-1.0, 1.0] {
                for k in [-1.0, 1.0] {
                    whiskers.move(to: CGPoint(x: side * s * 0.2, y: s * 0.17 + k * s * 0.01))
                    whiskers.addLine(to: CGPoint(x: side * s * 0.42, y: s * 0.17 + k * s * 0.06))
                }
                ctx.fill(Path(roundedRect: CGRect(x: side > 0 ? 0 : -s * 0.04, y: s * 0.14, width: s * 0.04, height: s * 0.07),
                              cornerRadius: s * 0.012), with: .color(.white))
            }
            ctx.stroke(whiskers, with: .color(.white.opacity(0.6)), style: round(s * 0.014))
        default: break
        }
    }

    /// The farthest a face's art reaches from the body centre, up and to either side, in body diameters,
    /// across every look and frame: it includes the bob, the tilt and the swinging tail.
    static func extent(_ kind: MascotKind, wearing accessory: MascotAccessory? = nil) -> (up: CGFloat, side: CGFloat) {
        let body: (up: CGFloat, side: CGFloat) = switch kind {
        case .faceCat: (0.74, 0.87)
        case .faceDog: (0.58, 0.80)
        case .faceHamster: (0.67, 0.56)
        default: (0.58, 0.51)
        }
        guard let accessory else { return body }
        return (max(body.up, accessory.extent.up), max(body.side, accessory.extent.side))
    }
}

/// One animated face. While still it draws a single frame and never reads the pointer.
struct MascotFaceView: View {
    let kind: MascotKind
    let mood: PetMood
    let look: MascotFaceArt.Look
    let size: CGFloat
    let still: Bool
    let accessory: MascotAccessory?

    @State private var probe = ScreenProbe.Box()

    var body: some View {
        TimelineView(.animation(minimumInterval: MascotFaceArt.tickInterval(mood: mood), paused: still)) { context in
            // Read on the tick the timeline already makes: no event monitor, no timer of its own.
            let gaze = still ? .zero : probe.centre.map { MascotFaceArt.gaze(pointer: NSEvent.mouseLocation, centre: $0) } ?? .zero
            let t = still ? 0 : context.date.timeIntervalSinceReferenceDate
            Canvas { gc, canvas in
                MascotFaceArt.draw(gc, canvas: canvas, size: size, kind: kind, look: look, t: t, gaze: gaze, accessory: accessory)
            }
            .frame(width: size * 3, height: size * 3)
        }
        .frame(width: size, height: size)
        .background { if !still { ScreenProbe(box: probe).allowsHitTesting(false) } }
    }
}

/// An empty AppKit view behind the face, the cheapest way to learn where it is on screen.
private struct ScreenProbe: NSViewRepresentable {
    final class Box {
        weak var view: NSView?

        @MainActor var centre: CGPoint? {
            guard let view, let window = view.window else { return nil }
            let middle = view.convert(CGPoint(x: view.bounds.midX, y: view.bounds.midY), to: nil)
            return window.convertPoint(toScreen: middle)
        }
    }

    private final class Ghost: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    let box: Box

    func makeNSView(context: Context) -> NSView {
        let view = Ghost()
        box.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { box.view = view }
}
