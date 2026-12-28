import SwiftUI

struct AgentHoursView: View {
    let claudeProjectsRoots: [URL]
    let calendar: Calendar
    let earliestLedgerDayInWindow: Date?
    /// Changes when the cost stores took in new usage, not on every poll.
    let refreshToken: [Int]
    let fixedReport: AgentHoursReport?

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.cardPage) private var cardPage

    @State private var scannedReport: AgentHoursReport?
    @State private var gridSize: CGSize = .zero
    @State private var hoveredCell: HoveredCell?
    @State private var pinnedCell: HoveredCell?
    @State private var twinkleActive = false
    @FocusState private var gridFocused: Bool

    private struct HoveredCell: Equatable {
        let dayIndex: Int
        let hour: Int
    }

    init(
        claudeProjectsRoots: [URL] = AgentHoursScanner.Sources.defaultClaudeProjectsRoots(),
        calendar: Calendar = .autoupdatingCurrent,
        earliestLedgerDayInWindow: Date? = nil,
        refreshToken: [Int] = [],
        report: AgentHoursReport? = nil
    ) {
        self.claudeProjectsRoots = claudeProjectsRoots
        self.calendar = calendar
        self.earliestLedgerDayInWindow = earliestLedgerDayInWindow
        self.refreshToken = refreshToken
        self.fixedReport = report
        // Reopening the page shows the last scan at once while the refresh runs.
        _scannedReport = State(initialValue: report == nil ? AgentHoursScanCache.shared.lastReport : nil)
    }

    /// Nothing to draw yet: the first scan is still running, which is not the same as no activity.
    private var isLoading: Bool { fixedReport == nil && scannedReport == nil }

    private var activeReport: AgentHoursReport {
        fixedReport ?? scannedReport ?? AgentHoursReport.make(intervals: [], calendar: calendar)
    }

    private var animatesTwinkle: Bool {
        twinkleActive
            && !reduceMotion
            && !isAnimationPaused
            && ThemeStore.shared.resolved.motion != .still
            && !activeReport.isEmpty
    }

    private static let twinklePeriod: TimeInterval = 5.0
    /// The twinkle plays for two cycles when a report lands, then the grid holds still.
    private static let twinkleDuration: Duration = .seconds(10)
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
                .accessibilityHidden(true)

            gridAndLabels(report)

            hourAxisRow
                .frame(height: Self.axisHeight * panelScale)
                .padding(.top, 4 * panelScale)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: refreshTaskKey) {
            guard fixedReport == nil else { return }
            let roots = claudeProjectsRoots
            let cal = calendar
            let earliestLedger = earliestLedgerDayInWindow
            let scan = Task.detached(priority: .utility) {
                AgentHoursScanner.scan(
                    sources: .live(claudeProjectsRoots: roots),
                    calendar: cal,
                    earliestLedgerDayInWindow: earliestLedger,
                    cache: .shared
                )
            }
            // Cancelling this task (page closed, or the data moved on) stops the detached scan between logs.
            let result = await withTaskCancellationHandler { await scan.value } onCancel: { scan.cancel() }
            guard !Task.isCancelled else { return }
            if scannedReport != result { scannedReport = result }
        }
        .task(id: activeReport) {
            guard !isLoading else { return }
            twinkleActive = true
            try? await Task.sleep(for: Self.twinkleDuration)
            guard !Task.isCancelled else { return }
            twinkleActive = false
        }
    }

    private var refreshTaskKey: String {
        let rootsKey = claudeProjectsRoots.map(\.path).joined(separator: "|")
        let scansKey = refreshToken.map(String.init).joined(separator: ",")
        let ledgerKey = earliestLedgerDayInWindow.map { String($0.timeIntervalSince1970) } ?? "nil"
        return "\(rootsKey)#\(scansKey)#\(ledgerKey)#\(calendar.timeZone.identifier)"
    }

    @ViewBuilder
    private func headerRow(_ report: AgentHoursReport) -> some View {
        HStack(spacing: 8) {
            let title = Text(AgentHoursReport.captionTitle(dayCount: report.dayCount))
            // A card's title is in sentence case, not the small capitals of the classic page.
            if cardPage == nil {
                title
                    .panelKicker()
                    .lineLimit(1)
            } else {
                title
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(NightPalette.ink)
                    .lineLimit(1)
                    .layoutPriority(1)
            }

            Spacer(minLength: 4)

            if let rightText = headerRightText(report) {
                Text(rightText)
                    .panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    // A wide face shrinks the line on a Normal card rather than cutting it off.
                    .minimumScaleFactor(0.75)
            }
        }
    }

    private func headerRightText(_ report: AgentHoursReport) -> String? {
        if let hoveredCell = shownCell,
           report.days.indices.contains(hoveredCell.dayIndex),
           report.days[hoveredCell.dayIndex].cells.indices.contains(hoveredCell.hour) {
            let row = report.days[hoveredCell.dayIndex]
            let cell = row.cells[hoveredCell.hour]
            return AgentHoursReport.hoverText(for: cell, dayStart: row.dayStart, calendar: calendar)
        }
        if isLoading { return String(localized: "Scanning usage…") }
        if let peak = report.peak {
            return AgentHoursReport.peakText(peak, calendar: calendar)
        }
        return report.hasMissingTranscriptHistory
            ? String(localized: "No history yet")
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
                        .panelFont(size: 10) { $0.monospacedDigit() }
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(1)
                        .frame(width: labelColWidth, height: rowPitch, alignment: .trailing)
                }
            }
            .accessibilityHidden(true)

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
            .overlay(alignment: .bottom) {
                if gridFocused {
                    Capsule().fill(NightPalette.ink).frame(height: 2).allowsHitTesting(false)
                }
            }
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
            .onTapGesture { location in
                gridFocused = true
                pinnedCell = hoveredCell(at: location, dayCount: report.days.count)
            }
            .focusable()
            .focused($gridFocused)
            .onKeyPress(.leftArrow) { step(by: -1, in: report); return .handled }
            .onKeyPress(.rightArrow) { step(by: 1, in: report); return .handled }
            .onKeyPress(.upArrow) { step(by: -AgentHoursReport.hoursPerDay, in: report); return .handled }
            .onKeyPress(.downArrow) { step(by: AgentHoursReport.hoursPerDay, in: report); return .handled }
            .onKeyPress(.escape) {
                guard pinnedCell != nil else { return .ignored }
                pinnedCell = nil
                return .handled
            }
            // One adjustable element, like the cost chart: VoiceOver steps through the hours with activity.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isLoading ? String(localized: "Scanning usage…") : report.accessibilitySummary(calendar: calendar))
            .accessibilityValue(shownCell.flatMap { cellText($0, in: report) } ?? "")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: stepToLitCell(forward: true, in: report)
                case .decrement: stepToLitCell(forward: false, in: report)
                @unknown default: break
                }
            }
            .accessibilityChartDescriptor(AgentHoursChartDescriptor(
                title: AgentHoursReport.captionTitle(dayCount: report.dayCount),
                points: report.days.flatMap { row in
                    row.cells.filter(\.isLit).map { cell in
                        (
                            label: AgentHoursReport.hoverText(for: cell, dayStart: row.dayStart, calendar: calendar),
                            hours: cell.hours
                        )
                    }
                }
            ))
        }
    }

    private var shownCell: HoveredCell? { pinnedCell ?? hoveredCell }

    private func cellText(_ cell: HoveredCell, in report: AgentHoursReport) -> String? {
        guard report.days.indices.contains(cell.dayIndex), (0..<AgentHoursReport.hoursPerDay).contains(cell.hour) else { return nil }
        let row = report.days[cell.dayIndex]
        return AgentHoursReport.hoverText(for: row.cells[cell.hour], dayStart: row.dayStart, calendar: calendar)
    }

    /// Arrow keys walk the grid hour by hour, and a row at a time with up and down. The first press lands on the latest hour.
    private func step(by delta: Int, in report: AgentHoursReport) {
        let total = report.days.count * AgentHoursReport.hoursPerDay
        guard total > 0 else { return }
        let next = pinnedCell.map { min(max($0.dayIndex * AgentHoursReport.hoursPerDay + $0.hour + delta, 0), total - 1) } ?? total - 1
        pinnedCell = HoveredCell(dayIndex: next / AgentHoursReport.hoursPerDay, hour: next % AgentHoursReport.hoursPerDay)
    }

    private func stepToLitCell(forward: Bool, in report: AgentHoursReport) {
        let perDay = AgentHoursReport.hoursPerDay
        let lit = report.days.enumerated().flatMap { index, row in
            row.cells.filter(\.isLit).map { index * perDay + $0.hour }
        }
        guard !lit.isEmpty else { return }
        let current = pinnedCell.map { $0.dayIndex * perDay + $0.hour }
        let next: Int
        if let current {
            next = (forward ? lit.first { $0 > current } : lit.last { $0 < current }) ?? current
        } else {
            next = forward ? lit[0] : lit[lit.count - 1]
        }
        pinnedCell = HoveredCell(dayIndex: next / perDay, hour: next % perDay)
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
                        .panelAxisLabel()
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
        // The pale lime is a dark-pack fill; on a light ground the dark ink reads, and darker means busier.
        let isLightPack = ChartPalette.isLight(ThemeStore.shared.resolved.palette)
        let aliveColor = isLightPack ? NightPalette.glowInk : NightPalette.glow
        let emptyColor = NightPalette.slateDeep
        let emptyOpacity = isLightPack ? 0.35 : 0.6
        let hoverStrokeColor = TerminalColors.secondaryText.opacity(0.7)
        let t = date.timeIntervalSinceReferenceDate

        for (rowIndex, day) in report.days.enumerated() {
            guard !isLoading else { break }
            let cy = (CGFloat(rowIndex) + 0.5) * rowHeight
            for cell in day.cells {
                let cx = (CGFloat(cell.hour) + 0.5) * colWidth
                let isHovered = shownCell == HoveredCell(dayIndex: rowIndex, hour: cell.hour)

                if cell.isLit {
                    let v = report.intensity(for: cell)
                    let radius = (isLightPack ? 2.4 + 2.1 * v : 1.8 + 2.7 * v) * panelScale
                    let baseOpacity = isLightPack ? 0.4 + 0.6 * v : 0.22 + 0.78 * v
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
                    canvas.fill(Path(ellipseIn: rect), with: .color(emptyColor.opacity(emptyOpacity)))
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

/// Lets VoiceOver read the grid as one series: every hour with activity, and how long it ran.
private struct AgentHoursChartDescriptor: AXChartDescriptorRepresentable {
    let title: String
    let points: [(label: String, hours: Double)]

    func makeChartDescriptor() -> AXChartDescriptor {
        let top = max(points.map(\.hours).max() ?? 0, 1)
        let xAxis = AXCategoricalDataAxisDescriptor(title: String(localized: "Day"), categoryOrder: points.map(\.label))
        let yAxis = AXNumericDataAxisDescriptor(
            title: title,
            range: 0...top,
            gridlinePositions: [],
            valueDescriptionProvider: { AgentHoursReport.formattedHours($0) }
        )
        let series = AXDataSeriesDescriptor(
            name: title,
            isContinuous: false,
            dataPoints: points.map { AXDataPoint(x: $0.label, y: $0.hours) }
        )
        return AXChartDescriptor(title: title, summary: nil, xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: [series])
    }

    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        descriptor.series = makeChartDescriptor().series
    }
}
