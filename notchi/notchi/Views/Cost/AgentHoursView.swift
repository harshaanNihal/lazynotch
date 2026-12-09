import SwiftUI

struct AgentHoursView: View {
    let claudeProjectsRoots: [URL]
    let calendar: Calendar
    let earliestLedgerDayInWindow: Date?
    let refreshToken: [Date?]
    let fixedReport: AgentHoursReport?

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    @State private var scannedReport: AgentHoursReport?
    @State private var gridSize: CGSize = .zero
    @State private var hoveredCell: HoveredCell?

    private struct HoveredCell: Equatable {
        let dayIndex: Int
        let hour: Int
    }

    init(
        claudeProjectsRoots: [URL] = AgentHoursScanner.Sources.defaultClaudeProjectsRoots(),
        calendar: Calendar = .autoupdatingCurrent,
        earliestLedgerDayInWindow: Date? = nil,
        refreshToken: [Date?] = [],
        report: AgentHoursReport? = nil
    ) {
        self.claudeProjectsRoots = claudeProjectsRoots
        self.calendar = calendar
        self.earliestLedgerDayInWindow = earliestLedgerDayInWindow
        self.refreshToken = refreshToken
        self.fixedReport = report
    }

    private var activeReport: AgentHoursReport {
        fixedReport ?? scannedReport ?? AgentHoursReport.make(intervals: [], calendar: calendar)
    }

    private var animatesTwinkle: Bool {
        !reduceMotion
            && !isAnimationPaused
            && ThemeStore.shared.resolved.motion != .still
            && !activeReport.isEmpty
    }

    private static let twinklePeriod: TimeInterval = 5.0
    private static let axisHours = [0, 6, 12, 18, 23]
    private static let labelColumnWidth: CGFloat = 26
    private static let labelGap: CGFloat = 6
    private static let rowHeight: CGFloat = 12
    private static let headerHeight: CGFloat = 14
    private static let axisHeight: CGFloat = 12

    var body: some View {
        let report = activeReport
        VStack(alignment: .leading, spacing: 0) {
            headerRow(report)
                .frame(height: Self.headerHeight * panelScale)
                .padding(.bottom, 6 * panelScale)

            gridAndLabels(report)

            hourAxisRow
                .frame(height: Self.axisHeight * panelScale)
                .padding(.top, 4 * panelScale)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(report.accessibilitySummary(calendar: calendar))
        .task(id: refreshTaskKey) {
            guard fixedReport == nil else { return }
            let roots = claudeProjectsRoots
            let cal = calendar
            let earliestLedger = earliestLedgerDayInWindow
            let result = await Task.detached(priority: .utility) {
                AgentHoursScanner.scan(
                    sources: .live(claudeProjectsRoots: roots),
                    calendar: cal,
                    earliestLedgerDayInWindow: earliestLedger
                )
            }.value
            guard !Task.isCancelled else { return }
            scannedReport = result
        }
    }

    private var refreshTaskKey: String {
        let rootsKey = claudeProjectsRoots.map(\.path).joined(separator: "|")
        let scansKey = refreshToken.map { $0.map { String($0.timeIntervalSince1970) } ?? "nil" }.joined(separator: ",")
        let ledgerKey = earliestLedgerDayInWindow.map { String($0.timeIntervalSince1970) } ?? "nil"
        return "\(rootsKey)#\(scansKey)#\(ledgerKey)#\(calendar.timeZone.identifier)"
    }

    @ViewBuilder
    private func headerRow(_ report: AgentHoursReport) -> some View {
        HStack(spacing: 8) {
            Text(AgentHoursReport.captionTitle(dayCount: report.dayCount))
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let rightText = headerRightText(report) {
                Text(rightText)
                    .panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
            }
        }
    }

    private func headerRightText(_ report: AgentHoursReport) -> String? {
        if let hoveredCell,
           report.days.indices.contains(hoveredCell.dayIndex),
           report.days[hoveredCell.dayIndex].cells.indices.contains(hoveredCell.hour) {
            let row = report.days[hoveredCell.dayIndex]
            let cell = row.cells[hoveredCell.hour]
            return AgentHoursReport.hoverText(for: cell, dayStart: row.dayStart, calendar: calendar)
        }
        if let peak = report.peak {
            return AgentHoursReport.peakText(peak, calendar: calendar)
        }
        return report.hasMissingTranscriptHistory
            ? String(localized: "No turn logs")
            : String(localized: "No activity")
    }

    private func gridAndLabels(_ report: AgentHoursReport) -> some View {
        let rowPitch = Self.rowHeight * panelScale
        let totalGridHeight = CGFloat(report.days.count) * rowPitch
        let labelColWidth = Self.labelColumnWidth * panelScale
        let gap = Self.labelGap * panelScale

        return HStack(alignment: .top, spacing: gap) {
            VStack(alignment: .trailing, spacing: 0) {
                ForEach(report.days) { day in
                    Text(AgentHoursReport.weekdayLabel(for: day.dayStart, calendar: calendar))
                        .panelFont(size: 9)
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(1)
                        .frame(width: labelColWidth, height: rowPitch, alignment: .trailing)
                }
            }

            TimelineView(.animation(minimumInterval: 1 / 24, paused: !animatesTwinkle)) { context in
                Canvas { canvas, size in
                    drawGrid(
                        report: report,
                        date: context.date,
                        in: &canvas,
                        size: size
                    )
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: totalGridHeight)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { gridSize = $0 }
            .onContinuousHover { phase in
                switch phase {
                case .active(let point):
                    hoveredCell = hoveredCell(at: point, dayCount: report.days.count)
                case .ended:
                    hoveredCell = nil
                }
            }
        }
    }

    private var hourAxisRow: some View {
        let leadingOffset = (Self.labelColumnWidth + Self.labelGap) * panelScale
        return GeometryReader { geo in
            let available = max(0, geo.size.width - leadingOffset)
            let colWidth = available / CGFloat(AgentHoursReport.hoursPerDay)
            ZStack(alignment: .topLeading) {
                ForEach(Self.axisHours, id: \.self) { hour in
                    let x = leadingOffset + (CGFloat(hour) + 0.5) * colWidth
                    Text(String(format: "%02d", hour))
                        .panelFont(size: 8.5) { $0.monospacedDigit() }
                        .foregroundColor(TerminalColors.dimmedText)
                        .fixedSize()
                        .position(x: x, y: geo.size.height / 2)
                }
            }
        }
    }

    private func hoveredCell(at point: CGPoint, dayCount: Int) -> HoveredCell? {
        guard gridSize.width > 0, gridSize.height > 0, dayCount > 0 else { return nil }
        let colWidth = gridSize.width / CGFloat(AgentHoursReport.hoursPerDay)
        let rowHeight = gridSize.height / CGFloat(dayCount)
        let hour = min(AgentHoursReport.hoursPerDay - 1, max(0, Int(point.x / colWidth)))
        let dayIndex = min(dayCount - 1, max(0, Int(point.y / rowHeight)))
        return HoveredCell(dayIndex: dayIndex, hour: hour)
    }

    private func drawGrid(
        report: AgentHoursReport,
        date: Date,
        in canvas: inout GraphicsContext,
        size: CGSize
    ) {
        let rowCount = report.days.count
        guard rowCount > 0, size.width > 0, size.height > 0 else { return }

        let colWidth = size.width / CGFloat(AgentHoursReport.hoursPerDay)
        let rowHeight = size.height / CGFloat(rowCount)
        let aliveColor = NightPalette.glow
        let emptyColor = NightPalette.slateDeep
        let hoverStrokeColor = TerminalColors.secondaryText.opacity(0.7)
        let t = date.timeIntervalSinceReferenceDate

        for (rowIndex, day) in report.days.enumerated() {
            let cy = (CGFloat(rowIndex) + 0.5) * rowHeight
            for cell in day.cells {
                let cx = (CGFloat(cell.hour) + 0.5) * colWidth
                let isHovered = hoveredCell == HoveredCell(dayIndex: rowIndex, hour: cell.hour)

                if cell.isLit {
                    let v = report.intensity(for: cell)
                    let radius = (1.8 + 2.7 * v) * panelScale
                    let baseOpacity = 0.22 + 0.78 * v
                    let twinkle: Double
                    if animatesTwinkle {
                        let phase = Double(rowIndex * AgentHoursReport.hoursPerDay + cell.hour) * 0.7
                        twinkle = 0.88 + 0.12 * sin(t * 2.0 * .pi / Self.twinklePeriod + phase)
                    } else {
                        twinkle = 1.0
                    }
                    let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                    canvas.fill(Path(ellipseIn: rect), with: .color(aliveColor.opacity(baseOpacity * twinkle)))
                } else {
                    let radius = 1.8 * panelScale
                    let rect = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
                    canvas.fill(Path(ellipseIn: rect), with: .color(emptyColor.opacity(0.6)))
                }

                if isHovered {
                    let ringRadius = 5.2 * panelScale
                    let ringRect = CGRect(
                        x: cx - ringRadius,
                        y: cy - ringRadius,
                        width: ringRadius * 2,
                        height: ringRadius * 2
                    )
                    canvas.stroke(Path(ellipseIn: ringRect), with: .color(hoverStrokeColor), lineWidth: 1)
                }
            }
        }
    }
}
