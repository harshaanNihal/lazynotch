import SwiftUI

/// The pen the drawn mascots paint with: units are the art's own, 20 across the body.
struct MascotPen {
    var gc: GraphicsContext
    let body: Color
    let eye: Color
    let t: Double

    /// 0...1 and back, easing at both ends, `duration` seconds each way.
    func swing(_ duration: Double, delay: Double = 0) -> Double {
        let phase = ((t + delay) / duration).truncatingRemainder(dividingBy: 2)
        let x = phase < 1 ? phase : 2 - phase
        return x * x * (3 - 2 * x)
    }

    func scoped(_ transform: (inout GraphicsContext) -> Void, _ draw: (MascotPen) -> Void) {
        var inner = self
        transform(&inner.gc)
        draw(inner)
    }

    func rotating(_ origin: CGPoint, _ from: Double, _ to: Double, _ duration: Double, delay: Double = 0, _ draw: (MascotPen) -> Void) {
        let angle = from + (to - from) * swing(duration, delay: delay)
        scoped({ $0.rotateAbout(origin, degrees: angle) }, draw)
    }

    func scaling(_ origin: CGPoint, _ from: Double, _ to: Double, _ duration: Double, _ draw: (MascotPen) -> Void) {
        let s = from + (to - from) * swing(duration)
        scoped({ $0.scaleAbout(origin, x: s, y: s) }, draw)
    }

    /// The eyes' quick blink: a squash to 12% for a moment every 4.3 seconds.
    func blinking(at origin: CGPoint, _ draw: (MascotPen) -> Void) {
        let phase = (t / 4.3).truncatingRemainder(dividingBy: 1)
        let squash = phase < 0.96 ? 0 : 1 - abs(phase - 0.98) / 0.02
        scoped({ $0.scaleAbout(origin, x: 1, y: 1 - 0.88 * max(0, squash)) }, draw)
    }

    func fill(_ path: Path, _ color: Color, opacity: Double = 1) {
        gc.fill(path, with: .color(color.opacity(opacity)))
    }

    func stroke(_ path: Path, _ color: Color, width: Double, opacity: Double = 1) {
        gc.stroke(path, with: .color(color.opacity(opacity)), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}

extension GraphicsContext {
    fileprivate mutating func rotateAbout(_ o: CGPoint, degrees: Double) {
        translateBy(x: o.x, y: o.y)
        rotate(by: .degrees(degrees))
        translateBy(x: -o.x, y: -o.y)
    }

    fileprivate mutating func scaleAbout(_ o: CGPoint, x: Double, y: Double) {
        translateBy(x: o.x, y: o.y)
        scaleBy(x: x, y: y)
        translateBy(x: -o.x, y: -o.y)
    }
}

/// Bot and Owl, drawn as paths in the mood colour. Ported from the Avatar Lab's SVG drawings.
enum MascotArt {
    private static func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    /// The closed-eye arc the lab calls `EC`.
    private static func arc(_ x: Double, _ y: Double, _ r: Double) -> Path {
        var path = Path()
        path.move(to: p(x - r, y - 0.3))
        path.addQuadCurve(to: p(x + r, y - 0.3), control: p(x, y - 0.3 + r * 1.1))
        return path
    }

    private static func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ rx: Double) -> Path {
        Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: rx)
    }

    private static func dot(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    private static func line(_ points: [(Double, Double)], closed: Bool = false) -> Path {
        var path = Path()
        for (i, pt) in points.enumerated() { i == 0 ? path.move(to: p(pt.0, pt.1)) : path.addLine(to: p(pt.0, pt.1)) }
        if closed { path.closeSubpath() }
        return path
    }

    // MARK: Owl

    static func owl(_ pen: MascotPen, _ mood: PetMood) {
        func body(_ pen: MascotPen) {
            pen.fill(rect(-7.5, -6.2, 15, 16.2, 6.8), pen.body)
            var fluff = Path()
            fluff.move(to: p(-5.4, 1)); fluff.addQuadCurve(to: p(-4.8, 8.6), control: p(-6.6, 5))
            fluff.move(to: p(5.4, 1)); fluff.addQuadCurve(to: p(4.8, 8.6), control: p(6.6, 5))
            pen.stroke(fluff, pen.eye, width: 1.4, opacity: 0.35)
        }
        func tufts(_ pen: MascotPen, _ h: Double) {
            pen.fill(line([(-7, -3.4), (-7.4, -h), (-2.8, -6)], closed: true), pen.body)
            pen.fill(line([(7, -3.4), (7.4, -h), (2.8, -6)], closed: true), pen.body)
        }
        func eyes(_ pen: MascotPen, _ r: Double) {
            for x in [-3.2, 3.2] {
                pen.blinking(at: p(x, -1.8)) { b in
                    b.fill(dot(x, -1.8, r), b.eye)
                    b.fill(dot(x + 0.5, -2.2, r * 0.36), b.body)
                }
            }
        }
        func beak(_ pen: MascotPen) { pen.fill(line([(-1, 1.4), (1, 1.4), (0, 3.4)], closed: true), pen.eye) }
        func wing(_ pen: MascotPen, _ s: Double) {
            pen.rotating(p(s * 6.5, -1), s * -16, s * 8, 0.28) { w in
                var path = Path()
                path.move(to: p(s * 6.5, -1))
                path.addQuadCurve(to: p(s * 12.4, -9.4), control: p(s * 12, -4))
                path.addQuadCurve(to: p(s * 6.5, 1.6), control: p(s * 9, -6.4))
                path.closeSubpath()
                w.fill(path, w.body)
            }
        }
        switch mood {
        case .working:
            body(pen)
            pen.rotating(p(0, -1), -13, 13, 1.3) { h in tufts(h, 10); eyes(h, 2.7); beak(h) }
        case .needsYou:
            wing(pen, -1); wing(pen, 1)
            body(pen); tufts(pen, 11.6); eyes(pen, 3.1); beak(pen)
        case .idle:
            pen.scaling(p(0, 10), 1, 1.04, 2.4) { i in
                body(i)
                i.fill(line([(-7, -3.6), (-8.6, -6.8), (-3.4, -5.8)], closed: true), i.body)
                i.fill(line([(7, -3.6), (8.6, -6.8), (3.4, -5.8)], closed: true), i.body)
                i.stroke(arc(-3.2, -1.6, 2), i.eye, width: 1.4)
                i.stroke(arc(3.2, -1.6, 2), i.eye, width: 1.4)
                beak(i)
            }
        case .asleep:
            pen.fill(dot(0, 3.4, 6.8), pen.body)
            pen.stroke(arc(-2.6, 2.4, 1.6), pen.eye, width: 1.4)
            pen.stroke(arc(2.6, 2.4, 1.6), pen.eye, width: 1.4)
            pen.fill(line([(-0.7, 4), (0.7, 4), (0, 5.4)], closed: true), pen.eye)
        }
    }

    // MARK: Bot

    static func bot(_ pen: MascotPen, _ mood: PetMood) {
        func head(_ pen: MascotPen, _ face: (MascotPen) -> Void) {
            pen.fill(rect(-7, -5.5, 14, 10.5, 3), pen.body)
            pen.fill(rect(-5.2, -3.8, 10.4, 7, 1.8), pen.eye)
            face(pen)
        }
        func antenna(_ pen: MascotPen, _ r: Double = 1.5) {
            pen.stroke(line([(0, -5.5), (0, -8.4)]), pen.body, width: 1.3)
            pen.fill(dot(0, -9.4, r), pen.body)
        }
        func torsoAndLegs(_ pen: MascotPen) {
            pen.fill(rect(-4.2, 5.6, 8.4, 3.2, 1.2), pen.body)
            pen.fill(rect(-3.4, 8.4, 2.2, 1.6, 0.5), pen.body)
            pen.fill(rect(1.2, 8.4, 2.2, 1.6, 0.5), pen.body)
        }
        func armDown(_ pen: MascotPen, _ s: Double) { pen.stroke(line([(s * 7, 1.5), (s * 9.4, 4.6)]), pen.body, width: 1.7) }
        func armUp(_ pen: MascotPen, _ s: Double) { pen.stroke(line([(s * 7, 0.6), (s * 9.6, -4.4)]), pen.body, width: 1.7) }
        func eyesOn(_ pen: MascotPen, _ r: Double) {
            pen.fill(dot(-2.2, -1, r), pen.body)
            pen.fill(dot(2.2, -1, r), pen.body)
        }
        func sleepyEyes(_ pen: MascotPen, _ y: Double) {
            pen.stroke(arc(-2.2, y, 1.1), pen.body, width: 1.4)
            pen.stroke(arc(2.2, y, 1.1), pen.body, width: 1.4)
        }
        switch mood {
        case .working:
            pen.rotating(p(-7, 1.5), -34, 18, 0.22) { armDown($0, -1) }
            pen.rotating(p(7, 1.5), 34, -18, 0.22, delay: 0.11) { armDown($0, 1) }
            torsoAndLegs(pen)
            head(pen) { h in
                h.blinking(at: p(0, -1)) { eyesOn($0, 1.15) }
                // The terminal cursor.
                if h.t.truncatingRemainder(dividingBy: 1) < 0.5 { h.fill(rect(-1.4, 1.2, 2.8, 0.9, 0.3), h.body) }
            }
            pen.stroke(line([(0, -5.5), (0, -8.4)]), pen.body, width: 1.3)
            pen.scaling(p(0, -9.4), 0.8, 1.3, 0.5) { $0.fill(dot(0, -9.4, 1.5), $0.body) }
        case .needsYou:
            pen.rotating(p(-7, 0.6), -16, 16, 0.3) { armUp($0, -1) }
            pen.rotating(p(7, 0.6), 16, -16, 0.3) { armUp($0, 1) }
            torsoAndLegs(pen)
            head(pen) { eyesOn($0, 1.45) }
            antenna(pen, 1.9)
        case .idle:
            armDown(pen, -1); armDown(pen, 1)
            torsoAndLegs(pen)
            pen.scaling(p(0, 5), 1, 1.03, 2.4) { i in
                head(i) { sleepyEyes($0, -0.8) }
                i.scoped({ $0.rotateAbout(p(0, -5.5), degrees: -70) }) { antenna($0) }
            }
        case .asleep:
            pen.scoped({ $0.translateBy(x: 0, y: 1.6); $0.rotateAbout(p(0, 10), degrees: -12) }) { s in
                armDown(s, -1); armDown(s, 1)
                s.fill(rect(-4.2, 5.6, 8.4, 3.2, 1.2), s.body)
                head(s) { sleepyEyes($0, -0.6) }
                s.scoped({ $0.rotateAbout(p(0, -5.5), degrees: -90) }) { antenna($0) }
            }
        }
    }
}
