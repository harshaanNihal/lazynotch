import SwiftUI

enum ToolStatusGlyph: Equatable {
    case dot, tick, cross

    init(_ status: ToolStatus) {
        switch status {
        case .running: self = .dot
        case .success: self = .tick
        case .error: self = .cross
        }
    }
}

private struct TickShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.12, y: r.minY + r.height * 0.55))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.4, y: r.minY + r.height * 0.82))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.9, y: r.minY + r.height * 0.2))
        return p
    }
}

struct CrossShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.2, y: r.minY + r.height * 0.2))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.8, y: r.minY + r.height * 0.8))
        p.move(to: CGPoint(x: r.minX + r.width * 0.8, y: r.minY + r.height * 0.2))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.2, y: r.minY + r.height * 0.8))
        return p
    }
}

/// Status mark in a fixed 5pt slot; the tick/cross overflow it so the text column never moves.
struct ToolStatusMark: View {
    static let drawInDuration: TimeInterval = 0.25
    static let strokeStyle = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)

    nonisolated static func drawInAnimation(reduceMotion: Bool, still: Bool = false) -> Animation? {
        reduceMotion || still ? nil : .easeOut(duration: drawInDuration)
    }

    let status: ToolStatus
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: CGFloat

    init(status: ToolStatus, color: Color) {
        self.status = status
        self.color = color
        _progress = State(initialValue: status == .running ? 0 : 1)
    }

    var body: some View {
        Group {
            switch ToolStatusGlyph(status) {
            case .dot:
                Circle().fill(color)
            case .tick:
                TickShape().trim(from: 0, to: progress).stroke(color, style: Self.strokeStyle).frame(width: 8, height: 8)
            case .cross:
                CrossShape().trim(from: 0, to: progress).stroke(color, style: Self.strokeStyle).frame(width: 7, height: 7)
            }
        }
        .frame(width: 5, height: 5)
        .onChange(of: status) { _, new in
            guard new != .running else { progress = 0; return }
            progress = 0
            withAnimation(Self.drawInAnimation(reduceMotion: reduceMotion, still: ThemeStore.shared.resolved.motion == .still)) { progress = 1 }
        }
    }
}
