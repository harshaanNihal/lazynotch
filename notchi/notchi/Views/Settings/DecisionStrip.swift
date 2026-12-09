import SwiftUI

/// The last 24 clock hours of permission decisions, bucketed by hour. The window ends at the top of the next hour.
nonisolated struct DecisionStripLayout: Equatable {
    struct Mark: Equatable {
        /// 0 at the window's start, 1 at its end.
        let position: Double
        let isDenied: Bool
    }

    struct Hour: Equatable {
        let start: Date
        var allowed = 0
        var denied = 0
    }

    static let hourCount = 24

    let start: Date
    let marks: [Mark]
    let hours: [Hour]

    var allowedTotal: Int { hours.reduce(0) { $0 + $1.allowed } }
    var deniedTotal: Int { hours.reduce(0) { $0 + $1.denied } }

    init(records: [ApprovalRecord], now: Date, calendar: Calendar = .current) {
        let thisHour = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        let start = thisHour.addingTimeInterval(-Double(Self.hourCount - 1) * 3600)
        let span = Double(Self.hourCount) * 3600
        var hours = (0..<Self.hourCount).map { Hour(start: start.addingTimeInterval(Double($0) * 3600)) }
        var marks: [Mark] = []
        for record in records {
            let offset = record.time.timeIntervalSince(start)
            guard offset >= 0, offset < span else { continue }
            let isDenied = record.decision == .deny
            marks.append(Mark(position: offset / span, isDenied: isDenied))
            let index = Int(offset / 3600)
            if isDenied { hours[index].denied += 1 } else { hours[index].allowed += 1 }
        }
        self.start = start
        self.marks = marks
        self.hours = hours
    }

    static func hourIndex(atPosition position: Double) -> Int {
        min(hourCount - 1, max(0, Int(position * Double(hourCount))))
    }

    static func caption(allowed: Int, denied: Int) -> String {
        String(localized: "\(allowed) allowed · \(denied) denied")
    }
}

struct DecisionStripView: View {
    let records: [ApprovalRecord]

    @State private var hoveredHour: Int?
    @State private var width: CGFloat = 0
    @Environment(\.panelScale) private var panelScale

    private static let hourFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.setLocalizedDateFormatFromTemplate("jj:mm")
        return formatter
    }()

    var body: some View {
        // Static: a minute tick only slides the window, and only while Approvals is open.
        TimelineView(.everyMinute) { context in
            let layout = DecisionStripLayout(records: records, now: context.date)
            // An empty window would show a bare track and "0 allowed · 0 denied", which reads as broken.
            if !layout.marks.isEmpty {
                VStack(alignment: .leading, spacing: 3 * panelScale) {
                    Canvas { canvas, size in draw(layout, in: &canvas, size: size) }
                        .frame(height: 10 * panelScale)
                        .contentShape(Rectangle())
                        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width = $0 }
                        .onContinuousHover { phase in
                            if case .active(let point) = phase, width > 0 {
                                hoveredHour = DecisionStripLayout.hourIndex(atPosition: point.x / width)
                            } else {
                                hoveredHour = nil
                            }
                        }
                    Text(verbatim: caption(layout))
                        .panelFont(size: 10, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(1)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Last 24 hours: \(DecisionStripLayout.caption(allowed: layout.allowedTotal, denied: layout.deniedTotal))"))
            }
        }
    }

    private func caption(_ layout: DecisionStripLayout) -> String {
        if let hoveredHour {
            let hour = layout.hours[hoveredHour]
            return "\(Self.hourFormatter.string(from: hour.start)) · " + DecisionStripLayout.caption(allowed: hour.allowed, denied: hour.denied)
        }
        return String(localized: "Last 24 hours · \(DecisionStripLayout.caption(allowed: layout.allowedTotal, denied: layout.deniedTotal))")
    }

    private func draw(_ layout: DecisionStripLayout, in canvas: inout GraphicsContext, size: CGSize) {
        let midY = size.height / 2
        let track = Path(roundedRect: CGRect(x: 0, y: midY - panelScale, width: size.width, height: 2 * panelScale), cornerRadius: panelScale)
        canvas.fill(track, with: .color(NightPalette.slateDeep.opacity(0.5)))
        if let hoveredHour {
            let width = size.width / CGFloat(DecisionStripLayout.hourCount)
            canvas.fill(Path(CGRect(x: CGFloat(hoveredHour) * width, y: 0, width: width, height: size.height)), with: .color(NightPalette.well))
        }
        let ink = GraphicsContext.Shading.color(NightPalette.slate)
        for mark in layout.marks {
            let x = CGFloat(mark.position) * size.width
            if mark.isDenied {
                let arm = 2 * panelScale
                var cross = Path()
                cross.move(to: CGPoint(x: x - arm, y: midY - arm))
                cross.addLine(to: CGPoint(x: x + arm, y: midY + arm))
                cross.move(to: CGPoint(x: x - arm, y: midY + arm))
                cross.addLine(to: CGPoint(x: x + arm, y: midY - arm))
                canvas.stroke(cross, with: ink, lineWidth: 1)
            } else {
                canvas.fill(Path(CGRect(x: x - 0.5, y: midY - 3 * panelScale, width: 1, height: 6 * panelScale)), with: ink)
            }
        }
    }
}
