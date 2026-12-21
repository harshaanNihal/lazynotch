import SwiftUI

/// The usage line: a stroke along the closed band's outline (down the left side, across the bottom, up the right side),
/// a faint track under a coloured fill whose length is the percent used.
///
/// Place it over the band, after the band's clip. The stroke is centred on the edge at twice the visible width and
/// `EdgeSide` keeps one half: outside the edge on a notched screen (the cutout hides everything inside it), inside a pill.
struct UsageLineView: View {
    let content: NotchContentView.CollapsedRingContent
    let shape: AnyShape
    var isStale: Bool = false
    var windowLabel: String?
    var outside = true

    static let lineWidth: CGFloat = 2

    @State private var drawProgress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var percentage: Int {
        switch content {
        case .percentage(let value): min(max(value, 0), 100)
        case .unlimited: 0
        }
    }

    private var lineColor: Color {
        let base = ThemeStore.shared.resolved.palette.bandUsageColor(forPercentUsed: percentage)
        return isStale ? base.opacity(0.5) : base
    }

    var body: some View {
        let outline = UsageLineOutline(shape: shape)
        let width = Self.lineWidth * 2
        ZStack {
            outline.trim(from: 0, to: drawProgress)
                .stroke(ThemeStore.shared.resolved.palette.bandInkSecondary.opacity(0.3), style: StrokeStyle(lineWidth: width, lineCap: .round))
            if content != .unlimited {
                outline.trim(from: 0, to: Double(percentage) / 100 * drawProgress)
                    .stroke(lineColor, style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
        }
        .modifier(EdgeSide(shape: shape, outside: outside))
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { drawProgress = 1 }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: percentage)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let base = windowLabel
            ?? (content == .unlimited ? String(localized: "No spending cap") : String(localized: "\(percentage)% of usage limit used"))
        return isStale && content != .unlimited ? String(localized: "\(base) (out of date)") : base
    }
}

/// Keeps one half of a stroke centred on `shape`'s edge: the half outside it, or the half inside.
struct EdgeSide: ViewModifier {
    let shape: AnyShape
    let outside: Bool

    func body(content: Content) -> some View {
        if outside {
            content.mask { OutsideOf(shape: shape).fill(style: FillStyle(eoFill: true)) }
        } else {
            content.clipShape(shape)
        }
    }
}

/// Everything around `shape` (out to `margin` past the rect) minus the shape itself; fill it even-odd.
struct OutsideOf: Shape {
    let shape: AnyShape
    var margin: CGFloat = 8

    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -margin, dy: -margin))
        path.addPath(shape.path(in: rect))
        return path
    }
}

/// The band outline as an open polyline from the top of the left side, down, across the bottom and up to the top of the right side.
/// The top edge (anything within `topCut` of the rect's top) is dropped.
struct UsageLineOutline: Shape {
    let shape: AnyShape
    var topCut: CGFloat = 1.5

    func path(in rect: CGRect) -> Path {
        var points: [CGPoint] = []
        var current = CGPoint.zero
        shape.path(in: rect).forEach { element in
            switch element {
            case .move(let p), .line(let p):
                points.append(p); current = p
            case .quadCurve(let end, let c):
                let start = current
                for i in 1...12 {
                    let t = CGFloat(i) / 12, u = 1 - t
                    points.append(CGPoint(x: u * u * start.x + 2 * u * t * c.x + t * t * end.x,
                                          y: u * u * start.y + 2 * u * t * c.y + t * t * end.y))
                }
                current = end
            case .curve(let end, let c1, let c2):
                let start = current
                for i in 1...12 {
                    let t = CGFloat(i) / 12, u = 1 - t
                    points.append(CGPoint(
                        x: u * u * u * start.x + 3 * u * u * t * c1.x + 3 * u * t * t * c2.x + t * t * t * end.x,
                        y: u * u * u * start.y + 3 * u * u * t * c1.y + 3 * u * t * t * c2.y + t * t * t * end.y))
                }
                current = end
            case .closeSubpath: break
            }
        }
        let top = rect.minY + topCut
        // Rotate so the walk starts on the top edge, then keep the one run that stays below it.
        if let start = points.firstIndex(where: { $0.y < top }) {
            points = Array(points[start...] + points[..<start])
        }
        var run = Array(points.drop { $0.y < top })
        while let last = run.last, last.y < top { run.removeLast() }
        if let first = run.first, let last = run.last, first.x > last.x { run.reverse() }
        var path = Path()
        guard let first = run.first else { return path }
        path.move(to: first)
        run.dropFirst().forEach { path.addLine(to: $0) }
        return path
    }
}
