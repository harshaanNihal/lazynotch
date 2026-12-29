import Accessibility
import Charts
import SwiftUI

@MainActor
struct CostDashboardView: View {
    let report: DailyCostReport?
    var sizingPeerReports: [DailyCostReport] = []
    /// When set, each bar segment is one of these series (a provider, a Claude account, …) instead of a model.
    var series: [CostSeries] = []
    var chartHeight: CGFloat = Self.defaultChartHeight
    var range: CostRange = .last30
    var calendar: Calendar = .autoupdatingCurrent
    var now: Date = Date()
    var onRangeChange: ((CostRange) -> Void)? = nil
    /// When the cost history was last scanned; shown as "Costs updated X ago" under the chart.
    var lastScan: Date? = nil
    /// On a small card: the month's arrows sit beside the ranges, and the page draws `CostNotes` further down.
    var isCompact = false
    /// The hovered or pinned day, for a page that draws the figures itself.
    var onDayChange: ((DailyCostReport.DayEntry?) -> Void)? = nil

    @Environment(\.panelScale) private var panelScale
    /// On cards the figures stand beside the chart, so the row above it goes.
    @Environment(\.cardPage) private var cardPage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var selected: DailyCostReport.DayEntry?
    /// A clicked or arrow-stepped day stays selected until Esc, another click or a range change.
    @State private var isPinned = false
    @FocusState private var chartFocused: Bool
    @State private var settledRange: CostRange?
    @State private var activeSweep: CostChartSweep?
    @State private var statRowWidth: CGFloat = NotchConstants.expandedPanelContentWidth - 2 * PanelMetrics.contentInset

    private var isSweeping: Bool {
        CostChartSweep.supportsSweep(style: ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
            && activeSweep?.range == range
    }

    private var scaledChartHeight: CGFloat { chartHeight * panelScale }
    private var scaledStatRowHeight: CGFloat {
        (range.showsToday ? Self.pairedStatRowHeight : Self.statRowHeight) * panelScale
    }

    private func currentEntry(_ r: DailyCostReport) -> DailyCostReport.DayEntry? {
        selected.flatMap { s in r.entries.first { $0.id == s.id } }
    }

    private static let sectionSpacing: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: Self.sectionSpacing * panelScale) {
            if let onRangeChange {
                rangeHeader(onRangeChange: onRangeChange)
            }
            if let report {
                if cardPage == nil {
                    statsRow(report)
                }
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    if Self.isEmpty(report) {
                        Text(Self.emptyRangeMessage(range: range, now: now, calendar: calendar))
                            .panelFont(size: 11)
                            .foregroundStyle(TerminalColors.secondaryText)
                            .frame(maxWidth: .infinity)
                            .frame(height: scaledChartHeight)
                    } else {
                        chart(report)
                        if let first = report.entries.first, let last = report.entries.last {
                            HStack {
                                PanelDataText(text: tooltipTitle(for: first, granularity: report.granularity), size: 10, weight: .medium)
                                Spacer()
                                PanelDataText(text: axisEndLabel(for: last, report: report), size: 10, weight: .medium)
                            }
                            .foregroundColor(TerminalColors.dimmedText)
                            .accessibilityHidden(true)
                        }
                        legend(report)
                    }
                    if !isCompact {
                        CostNotes(report: report, lastScan: lastScan)
                    }
                }
            } else {
                Text("Scanning usage…")
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundStyle(TerminalColors.secondaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: (cardPage == nil ? scaledStatRowHeight + Self.sectionSpacing * panelScale : 0) + scaledChartHeight)
            }
        }
        .onChange(of: selected) { _, day in onDayChange?(day) }
        .onAppear {
            // A tab that brings a new chart starts with no day picked, and the page's figures must agree.
            onDayChange?(selected)
            if settledRange == nil {
                settledRange = range
            }
        }
        .onChange(of: range) { _, newRange in
            selected = nil
            isPinned = false
            settledRange = newRange
            let style = ThemeStore.shared.resolved.motion
            if CostChartSweep.supportsSweep(style: style, reduceMotion: reduceMotion),
               let report, !Self.isEmpty(report) {
                activeSweep = CostChartSweep(range: newRange, startDate: Date())
            } else {
                activeSweep = nil
            }
        }
        .task(id: activeSweep?.id) {
            guard let sweep = activeSweep else { return }
            let barCount = report?.entries.count ?? 0
            let duration = CostChartSweep.totalDuration(barCount: barCount)
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, activeSweep?.id == sweep.id else { return }
            activeSweep = nil
        }
    }

    @ViewBuilder
    private func rangeHeader(onRangeChange: @escaping (CostRange) -> Void) -> some View {
        let choice = SegmentedChoice(
            options: Self.shownRangeKinds,
            selection: Binding(
                get: { range.kind },
                set: { kind in
                    if range.kind != kind { onRangeChange(CostRange.fromKind(kind)) }
                }
            ),
            name: Self.rangeKindTitle,
            compact: true
        )
        if isCompact {
            HStack(spacing: 0) {
                choice
                Spacer(minLength: 0)
                if range.showsStepper {
                    // The page's own headline names the month.
                    stepButton(by: -1, onRangeChange: onRangeChange)
                    stepButton(by: 1, onRangeChange: onRangeChange)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 6 * panelScale) {
                choice
                if range.showsStepper {
                    stepperRow(onRangeChange: onRangeChange)
                }
            }
        }
    }

    /// 90d and Year stay valid ranges but have no tab: Month steps back, All time covers the long view.
    private static let shownRangeKinds: [CostRange.Kind] = [.last7, .last30, .month, .allTime]

    private static let stepperLabelWidth: CGFloat = 116

    private func stepperRow(onRangeChange: @escaping (CostRange) -> Void) -> some View {
        HStack(spacing: 6) {
            stepButton(by: -1, onRangeChange: onRangeChange)

            let periodText = Self.periodLabel(range: range, now: now, calendar: calendar)
            Text(periodText)
                .panelFont(size: 11, weight: .semibold) { $0.monospacedDigit() }
                .foregroundStyle(TerminalColors.primaryText)
                .lineLimit(1)
                .frame(width: Self.stepperLabelWidth * panelScale)
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: periodText)

            stepButton(by: 1, onRangeChange: onRangeChange)

            Spacer(minLength: 0)
        }
        .frame(height: 24 * panelScale)
    }

    private func stepButton(by step: Int, onRangeChange: @escaping (CostRange) -> Void) -> some View {
        let isMonth = range.kind == .month
        let isBack = step < 0
        let isEnabled = isBack || range.canStepForward
        let label = switch (isMonth, isBack) {
        case (true, true): String(localized: "Previous month")
        case (true, false): String(localized: "Next month")
        case (false, true): String(localized: "Previous year")
        case (false, false): String(localized: "Next year")
        }
        return Button {
            onRangeChange(range.stepped(by: step))
        } label: {
            Image(systemName: isBack ? "chevron.left" : "chevron.right")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundStyle(isEnabled ? TerminalColors.secondaryText : TerminalColors.dimmedText.opacity(0.4))
                .frame(width: 24 * panelScale, height: 24 * panelScale)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }

    private static func rangeKindTitle(_ kind: CostRange.Kind) -> String {
        switch kind {
        case .last7: String(localized: "7d")
        case .last30: String(localized: "30d")
        case .last90: String(localized: "90d")
        case .month: String(localized: "Month")
        case .year: String(localized: "Year")
        case .allTime: String(localized: "All time")
        }
    }

    private static func isEmpty(_ r: DailyCostReport) -> Bool {
        r.entries.allSatisfy { $0.requestCount == 0 && $0.costUSD == 0 && $0.totalTokens == 0 }
    }

    /// Equal thirds, so the three columns sit on an even grid.
    private static let pairedColumnWeights: [CGFloat] = [1.0 / 3, 1.0 / 3, 1.0 / 3]
    private static let singleColumnWeights: [CGFloat] = [0.42, 0.24, 0.34]
    private static let statSpacing: CGFloat = 12
    private static let statValueBaseSize = PanelTypeRole.figureStat.size

    @ViewBuilder private func statsRow(_ r: DailyCostReport) -> some View {
        let items = Self.statItems(r, selected: currentEntry(r), range: range, now: now, calendar: calendar)
        let peerValues = sizingPeerReports.flatMap { Self.cachedSizingValueSets($0, range: range, now: now, calendar: calendar) }
        let weights = range.showsToday ? Self.pairedColumnWeights : Self.singleColumnWeights
        let available = max(0, statRowWidth - Self.statSpacing * CGFloat(items.count - 1))
        let widths = Array(weights.prefix(items.count)).map { $0 * available }
        let valueSize = Self.fittedValueFontSize(
            valueSets: Self.cachedSizingValueSets(r, range: range, now: now, calendar: calendar) + peerValues,
            widths: widths,
            scale: panelScale
        )
        HStack(alignment: .top, spacing: Self.statSpacing) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                stat(item.title, item.value, subtitle: item.subtitle, valueSize: valueSize)
                    .frame(width: widths[index], alignment: .leading)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: scaledStatRowHeight, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { statRowWidth = $0 }
    }

    private static let statRowHeight: CGFloat = 40
    private static let pairedStatRowHeight: CGFloat = 52

    private static let statLayoutSafetyMargin: CGFloat = 2

    private struct FitKey: Hashable {
        let valueSets: [[String]]
        let widths: [CGFloat]
        let scale: CGFloat
        let packId: String
    }

    private struct ValueSetsKey: Hashable {
        let provider: AgentProvider
        let range: CostRange
        let todayStart: Date
        let calendarID: Calendar.Identifier
        let timeZoneID: String
        let entryCount: Int
        let windowCost: Double
        let windowTokens: Int
        let lastEntryRequests: Int
    }

    @MainActor private static var valueSetsCache: [ValueSetsKey: [[String]]] = [:]

    /// The value sets don't depend on the hovered day, but formatting every day's strings on each hover step
    /// is main-thread work in the gesture path, so build them once per report.
    @MainActor
    private static func cachedSizingValueSets(_ r: DailyCostReport, range: CostRange, now: Date, calendar: Calendar) -> [[String]] {
        let todayStart = calendar.startOfDay(for: now)
        let key = ValueSetsKey(
            provider: r.provider, range: range, todayStart: todayStart, calendarID: calendar.identifier,
            timeZoneID: calendar.timeZone.identifier, entryCount: r.entries.count, windowCost: r.windowCostUSD,
            windowTokens: r.windowTokens, lastEntryRequests: r.entries.last?.requestCount ?? 0)
        if let cached = valueSetsCache[key] { return cached }
        let sets = sizingValueSets(r, range: range, now: now, calendar: calendar)
        if valueSetsCache.count >= 24 { valueSetsCache.removeAll() }
        valueSetsCache[key] = sets
        return sets
    }

    /// Measuring walks every value at every size, and `body` reruns on each hover, so remember the last few fits.
    @MainActor private static var fitCache: [FitKey: CGFloat] = [:]

    @MainActor
    private static func fittedValueFontSize(valueSets: [[String]], widths: [CGFloat], scale: CGFloat) -> CGFloat {
        let key = FitKey(valueSets: valueSets, widths: widths, scale: scale, packId: ThemeStore.shared.resolved.packId)
        if let cached = fitCache[key] { return cached }
        let size = measuredValueFontSize(valueSets: valueSets, widths: widths, scale: scale)
        if fitCache.count >= 16 { fitCache.removeAll() }
        fitCache[key] = size
        return size
    }

    private static func measuredValueFontSize(valueSets: [[String]], widths: [CGFloat], scale: CGFloat) -> CGFloat {
        let pairs = valueSets.flatMap { Array(zip($0, widths)) }
        var size = statValueBaseSize
        while size > 8 {
            let base = NSFont.systemFont(ofSize: size * scale, weight: .semibold)
            let font = base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size * scale) } ?? base
            let fits = pairs.allSatisfy { value, width in
                (value as NSString).size(withAttributes: [.font: font]).width <= width - statLayoutSafetyMargin
            }
            if fits { return size }
            size -= 1
        }
        return size
    }

    private func stat(_ title: String, _ value: String, subtitle: String? = nil, valueSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            if title.hasPrefix(Self.lastPrefix) {
                PanelKickerLine(head: Self.lastPrefix, detail: String(title.dropFirst(Self.lastPrefix.count)))
            } else {
                Text(title).panelKicker()
                    .lineLimit(1)
            }
            Text(value).panelFigure(.figureStat, size: valueSize)
                .foregroundStyle(NightPalette.ink)
                .lineLimit(1)
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: value)
            if let subtitle {
                Text(subtitle).panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundStyle(TerminalColors.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: subtitle)
            }
        }
    }

    /// The models (or accounts, or providers) in the chart, biggest share first.
    private func legendItems(_ r: DailyCostReport) -> [(color: Color, name: String, share: Double)] {
        var order: [String] = []
        var totals: [String: (color: Color, value: Double)] = [:]
        for entry in r.entries {
            for s in entry.segments {
                let name = segmentName(s)
                if totals[name] == nil {
                    order.append(name)
                    totals[name] = (segmentColor(s, in: r), 0)
                }
                totals[name]?.value += r.chartValue(s)
            }
        }
        let sum = totals.values.reduce(0) { $0 + $1.value }
        guard sum > 0 else { return [] }
        return order.compactMap { name in totals[name].map { (color: $0.color, name: name, share: $0.value / sum) } }
            .sorted { $0.share > $1.share }
    }

    private func legendRow(_ shown: [(color: Color, name: String, share: Double)], more: Int, fixed: Bool) -> some View {
        HStack(spacing: 8 * panelScale) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, item in
                HStack(spacing: 4 * panelScale) {
                    RoundedRectangle(cornerRadius: themedRadius(1.5 * panelScale), style: .continuous)
                        .fill(item.color)
                        .frame(width: 6 * panelScale, height: 6 * panelScale)
                    Text("\(item.name) \(item.share.formatted(.percent.precision(.fractionLength(0))))")
                        .lineLimit(1)
                        .fixedSize(horizontal: fixed, vertical: false)
                }
            }
            if more > 0 {
                Text("+\(more)").fixedSize()
            }
        }
    }

    @ViewBuilder private func legend(_ r: DailyCostReport) -> some View {
        let items = legendItems(r)
        if !items.isEmpty {
            // Fewer whole items plus "+N" before any text truncates; only the last variant (one item) may.
            ViewThatFits(in: .horizontal) {
                ForEach(Array((1...min(items.count, 4)).reversed()), id: \.self) { count in
                    legendRow(Array(items.prefix(count)), more: items.count - count, fixed: count > 1)
                }
            }
            .panelFont(size: 10) { $0.monospacedDigit() }
            .foregroundStyle(TerminalColors.secondaryText)
            .accessibilityHidden(true)
        }
    }

    private func shade(rank: Int, in r: DailyCostReport) -> Color {
        let series = ChartSeries(rawValue: r.provider.rawValue) ?? .claude
        return ChartPalette.shade(rank: rank, of: r.shadedModels.count, in: ChartPalette.current.shades(for: series))
    }

    private func segmentSeries(_ s: DailyCostReport.Segment) -> CostSeries? {
        guard let key = s.models.first else { return nil }
        return series.first { $0.key == key }
    }

    private func segmentName(_ s: DailyCostReport.Segment) -> String {
        segmentSeries(s)?.name ?? s.models.first.map { CostStatFormatter.modelName($0) } ?? "—"
    }

    private func segmentColor(_ s: DailyCostReport.Segment, in r: DailyCostReport) -> Color {
        segmentSeries(s)?.color ?? shade(rank: s.rank, in: r)
    }

    nonisolated static func dayTokensTitle(dayLabel: String, bundle: Bundle = .main) -> String {
        String(
            localized: "cost.dayTokensTitle",
            defaultValue: "\(dayLabel) tokens",
            bundle: bundle,
            comment: "Token column title for a hovered day. Translations may omit the date: the column beside it already shows it."
        )
    }

    private static let unselectedDayOpacity = 0.55

    /// The day an arrow key lands on: the first press starts from the latest day.
    static func steppedIndex(from index: Int?, by delta: Int, count: Int) -> Int? {
        guard count > 0 else { return nil }
        guard let index else { return count - 1 }
        return min(max(index + delta, 0), count - 1)
    }

    private func step(by delta: Int, in r: DailyCostReport) {
        let index = currentEntry(r).flatMap { s in r.entries.firstIndex { $0.id == s.id } }
        guard let next = Self.steppedIndex(from: index, by: delta, count: r.entries.count) else { return }
        isPinned = true
        select(r.entries[next])
    }

    private func unpin() {
        isPinned = false
        select(nil)
    }

    private func hover(_ entry: DailyCostReport.DayEntry?) {
        guard !isPinned else { return }
        select(entry)
    }

    private func select(_ entry: DailyCostReport.DayEntry?) {
        if let entry, entry.id != selected?.id, !entry.segments.isEmpty {
            HapticService.shared.playChartSelection()
        }
        selected = entry
    }

    private func entry(at date: Date, in report: DailyCostReport) -> DailyCostReport.DayEntry? {
        let unit: Calendar.Component = report.granularity == .month ? .month : .day
        if let containing = report.entries.first(where: { entry in
            let next = calendar.date(byAdding: unit, value: 1, to: entry.date) ?? entry.date
            return date >= entry.date && date < next
        }) {
            return containing
        }
        return report.entries.min(by: {
            abs(midpoint(for: $0, granularity: report.granularity).timeIntervalSince(date))
                < abs(midpoint(for: $1, granularity: report.granularity).timeIntervalSince(date))
        })
    }

    private func midpoint(for entry: DailyCostReport.DayEntry, granularity: CostGranularity) -> Date {
        let unit: Calendar.Component = granularity == .month ? .month : .day
        let next = calendar.date(byAdding: unit, value: 1, to: entry.date) ?? entry.date.addingTimeInterval(Self.halfDay * 2)
        return entry.date.addingTimeInterval(next.timeIntervalSince(entry.date) / 2)
    }

    private struct StackedSegment: Identifiable {
        let segment: DailyCostReport.Segment
        let yStart: Double
        let yEnd: Double
        var id: Int { segment.rank }
    }

    static let defaultChartHeight: CGFloat = 105
    private static let segmentGapPixels = 1.0
    private static let hoverGracePixels: CGFloat = 12
    private static let halfDay: TimeInterval = 43_200
    private static func xDomain(_ r: DailyCostReport, calendar: Calendar) -> ClosedRange<Date> {
        let start = r.entries.first?.date ?? calendar.startOfDay(for: Date())
        let last = r.entries.last?.date ?? start
        let unit: Calendar.Component = r.granularity == .month ? .month : .day
        let end = calendar.date(byAdding: unit, value: 1, to: last) ?? last
        return start ... end
    }

    private static func stackedSegments(
        _ e: DailyCostReport.DayEntry, in report: DailyCostReport, gap: Double) -> [StackedSegment]
    {
        var result: [StackedSegment] = []
        var cumulative = 0.0
        for s in e.segments {
            let value = report.chartValue(s)
            let inset = result.isEmpty ? 0 : min(gap, value / 2)
            result.append(StackedSegment(
                segment: s, yStart: cumulative + inset, yEnd: cumulative + value))
            cumulative += value
        }
        return result
    }

    private static let tooltipRowHeight: CGFloat = 12
    private static let tooltipRowSpacing: CGFloat = 2
    private static let tooltipVerticalPadding: CGFloat = 4

    /// The chart's last label: "Today so far" while the final bar is today, since its dashed cap is still filling.
    private func axisEndLabel(for entry: DailyCostReport.DayEntry, report: DailyCostReport) -> String {
        report.granularity == .day && calendar.isDate(entry.date, inSameDayAs: now)
            ? String(localized: "Today so far")
            : tooltipTitle(for: entry, granularity: report.granularity)
    }

    private func tooltipTitle(for entry: DailyCostReport.DayEntry, granularity: CostGranularity) -> String {
        switch granularity {
        case .day: Self.formatter("MMMd", calendar: calendar).string(from: entry.date)
        case .month: Self.formatter("yyyyMMM", calendar: calendar).string(from: entry.date)
        }
    }

    /// A segment's tokens, led by its dollars unless the provider has no cost.
    static func segmentDetail(_ s: DailyCostReport.Segment, provider: AgentProvider) -> String {
        let tokens = String(localized: "\(CostStatFormatter.tokens(s.tokens)) tokens")
        return provider.isTokenBased ? tokens : "\(CostStatFormatter.usd(s.costUSD)) · \(tokens)"
    }

    /// That day's biggest first, since the tooltip only has room for four.
    static func tooltipSegments(_ e: DailyCostReport.DayEntry, in r: DailyCostReport) -> [DailyCostReport.Segment] {
        e.segments.sorted { r.chartValue($0) > r.chartValue($1) }
    }

    private func tooltipRows(
        _ e: DailyCostReport.DayEntry, r: DailyCostReport) -> [(color: Color, label: String)]
    {
        Self.tooltipSegments(e, in: r).map { s in
            (segmentColor(s, in: r),
             String(localized: "\(segmentName(s)) \(Self.segmentDetail(s, provider: r.provider))", comment: "A chart tooltip row: the model or account name, then its cost or token count."))
        }
    }

    private func tooltip(title: String, rows: [(color: Color, label: String)]) -> some View {
        let shownRows = Array(rows.prefix(4))
        return VStack(alignment: .leading, spacing: Self.tooltipRowSpacing * panelScale) {
            PanelDataText(text: title, size: 10, weight: .semibold)
                .foregroundStyle(TerminalColors.secondaryText)
                .lineLimit(1)
            ForEach(Array(shownRows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 4 * panelScale) {
                    Circle().fill(row.color).frame(width: 6 * panelScale, height: 6 * panelScale)
                    Text(row.label)
                        .panelFont(size: 10) { $0.monospacedDigit() }
                        .foregroundStyle(TerminalColors.primaryText)
                        .lineLimit(1)
                }
                .frame(minHeight: Self.tooltipRowHeight * panelScale)
            }
            if rows.count > shownRows.count {
                Text(String(localized: "+\(rows.count - shownRows.count) more"))
                    .panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundStyle(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, Self.tooltipVerticalPadding * panelScale)
        .background(RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous).fill(NightPalette.well))
        .allowsHitTesting(false)
    }

    /// The day whose bar (with a little grace above it) is under `location`.
    private func barEntry(
        at location: CGPoint, proxy: ChartProxy, geo: GeometryProxy, in r: DailyCostReport
    ) -> DailyCostReport.DayEntry? {
        guard let plotFrame = proxy.plotFrame else { return nil }
        let origin = geo[plotFrame].origin
        guard let date: Date = proxy.value(atX: location.x - origin.x),
              let entry = entry(at: date, in: r),
              let barTop = proxy.position(forY: r.chartValue(entry))
        else { return nil }
        return location.y - origin.y >= barTop - Self.hoverGracePixels ? entry : nil
    }

    @ViewBuilder private func chart(_ r: DailyCostReport) -> some View {
        let motionStyle = ThemeStore.shared.resolved.motion
        let maxY = r.entries.map(r.chartValue).max() ?? 0
        TimelineView(.animation(paused: !isSweeping || isAnimationPaused)) { timeline in
            chartPlot(r, at: timeline.date, motionStyle: motionStyle, maxY: maxY)
        }
    }

    @ViewBuilder private func chartPlot(
        _ r: DailyCostReport,
        at date: Date,
        motionStyle: MotionStyle,
        maxY: Double
    ) -> some View {
        let gap = maxY * Self.segmentGapPixels / scaledChartHeight
        let unit: Calendar.Component = r.granularity == .month ? .month : .day
        Chart {
            ForEach(Array(r.entries.enumerated()), id: \.element.id) { index, e in
                let scale = CostChartSweep.progress(
                    at: index,
                    barCount: r.entries.count,
                    currentRange: range,
                    settledRange: settledRange,
                    activeSweep: activeSweep,
                    date: date,
                    motionStyle: motionStyle,
                    reduceMotion: reduceMotion
                )
                ForEach(Self.stackedSegments(e, in: r, gap: gap)) { s in
                    BarMark(
                        x: .value("Period", e.date, unit: unit),
                        yStart: .value("Cost", s.yStart * scale),
                        yEnd: .value("Cost", s.yEnd * scale))
                        .foregroundStyle(segmentColor(s.segment, in: r))
                        .opacity(selected == nil || selected?.id == e.id ? 1 : Self.unselectedDayOpacity)
                }
                if r.granularity != .month, calendar.isDate(e.date, inSameDayAs: now), e.requestCount > 0 {
                    // Today is still filling: a dashed top edge keeps a partial day from reading as a light one.
                    RuleMark(
                        xStart: .value("Period", e.date),
                        xEnd: .value("Period", calendar.date(byAdding: .day, value: 1, to: e.date) ?? e.date),
                        y: .value("Cost", r.chartValue(e) * scale))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                        .foregroundStyle(TerminalColors.primaryText.opacity(0.7))
                }
            }
        }
        .chartXScale(domain: Self.xDomain(r, calendar: calendar))
        .chartYScale(domain: 0 ... max(maxY, 1e-9))
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .animation(Motion.select(motionStyle, reduceMotion: reduceMotion), value: selected)
        .frame(height: scaledChartHeight)
        .overlay(alignment: .bottom) {
            if chartFocused {
                Capsule().fill(NightPalette.ink).frame(height: 2).allowsHitTesting(false)
            }
        }
        .focusable()
        .focused($chartFocused)
        .onKeyPress(.leftArrow) { step(by: -1, in: r); return .handled }
        .onKeyPress(.rightArrow) { step(by: 1, in: r); return .handled }
        .onKeyPress(.escape) {
            guard isPinned else { return .ignored }
            unpin()
            return .handled
        }
        // One adjustable element replaces the per-bar marks, so VoiceOver steps days the way the arrow keys do.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(r.provider.isTokenBased ? String(localized: "Tokens") : String(localized: "Cost"))
        .accessibilityValue(currentEntry(r).map { e in
            ([tooltipTitle(for: e, granularity: r.granularity)] + tooltipRows(e, r: r).map(\.label)).joined(separator: ", ")
        } ?? "")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(by: 1, in: r)
            case .decrement: step(by: -1, in: r)
            @unknown default: break
            }
        }
        .accessibilityChartDescriptor(CostChartDescriptor(
            points: r.entries.map { e in
                (
                    label: tooltipTitle(for: e, granularity: r.granularity),
                    value: r.chartValue(e),
                    summary: tooltipRows(e, r: r).map(\.label).joined(separator: ", ")
                )
            },
            isTokens: r.provider.isTokenBased
        ))
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            hover(barEntry(at: location, proxy: proxy, geo: geo, in: r))
                        case .ended:
                            hover(nil)
                        }
                    }
                    .onTapGesture { location in
                        chartFocused = true
                        let entry = barEntry(at: location, proxy: proxy, geo: geo, in: r)
                        if let entry, !(isPinned && entry.id == selected?.id) {
                            isPinned = true
                            select(entry)
                        } else {
                            unpin()
                            hover(entry)
                        }
                    }
                if let selected = currentEntry(r), let plotFrame = proxy.plotFrame {
                    let rows = tooltipRows(selected, r: r)
                    if !rows.isEmpty,
                       let barX = proxy.position(forX: midpoint(for: selected, granularity: r.granularity))
                    {
                        let onLeftHalf = barX < geo[plotFrame].width / 2
                        tooltip(title: tooltipTitle(for: selected, granularity: r.granularity), rows: rows)
                            .padding(2)
                            .frame(
                                maxWidth: .infinity, maxHeight: .infinity,
                                alignment: onLeftHalf ? .topTrailing : .topLeading)
                    }
                }
            }
        }
    }
}

/// Lets VoiceOver read the chart as one series, one spoken line per day.
private struct CostChartDescriptor: AXChartDescriptorRepresentable {
    let points: [(label: String, value: Double, summary: String)]
    let isTokens: Bool

    func makeChartDescriptor() -> AXChartDescriptor {
        let top = max(points.map(\.value).max() ?? 0, 1)
        let xAxis = AXCategoricalDataAxisDescriptor(
            title: String(localized: "Day", comment: "Chart axis title for the period."),
            categoryOrder: points.map(\.label)
        )
        let yAxis = AXNumericDataAxisDescriptor(
            title: isTokens ? String(localized: "Tokens") : String(localized: "Cost"),
            range: 0...top,
            gridlinePositions: [],
            valueDescriptionProvider: { isTokens ? CostStatFormatter.tokens(Int($0)) : CostStatFormatter.usd($0) }
        )
        let series = AXDataSeriesDescriptor(
            name: isTokens ? String(localized: "Tokens") : String(localized: "Cost"),
            isContinuous: false,
            dataPoints: points.map { AXDataPoint(x: $0.label, y: $0.value, additionalValues: [], label: $0.summary) }
        )
        return AXChartDescriptor(
            title: String(localized: "Usage by day"),
            summary: nil,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }

    func updateChartDescriptor(_ descriptor: AXChartDescriptor) {
        descriptor.series = makeChartDescriptor().series
    }
}

/// A stack in a combined cost chart, keyed like the segments `DailyCostReport.combined` makes.
struct CostSeries: Equatable {
    let key: String
    let name: String
    let color: Color

    static var providers: [CostSeries] {
        [
            CostSeries(key: AgentProvider.claude.rawValue, name: AgentProvider.claude.displayName, color: ChartPalette.current.tone(for: .claude)),
            CostSeries(key: AgentProvider.codex.rawValue, name: AgentProvider.codex.displayName, color: ChartPalette.current.tone(for: .codex)),
            CostSeries(key: AgentProvider.devin.rawValue, name: AgentProvider.devin.displayName, color: ChartPalette.current.tone(for: .devin)),
            CostSeries(key: AgentProvider.antigravity.rawValue, name: ChartSeries.antigravity.title, color: ChartPalette.current.tone(for: .antigravity)),
        ]
    }
}

/// What the costs are and how fresh: under the chart, or further down a small page.
struct CostNotes: View {
    let report: DailyCostReport
    let lastScan: Date?
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            if !report.provider.isTokenBased, report.entries.contains(where: { $0.requestCount > 0 || $0.costUSD > 0 || $0.totalTokens > 0 }) {
                Text("Costs are estimates at API prices.")
                    .foregroundStyle(TerminalColors.secondaryText)
            }
            if report.entries.contains(where: { $0.requestCount > 0 && $0.pricedFraction < 1 }) {
                Text("Some models lack pricing, so cost is partial")
                    .foregroundStyle(TerminalColors.secondaryText)
                    .padding(.bottom, -6 * panelScale)
            }
            if let lastScan {
                // The age moves on with the clock, so the caption does not read as a snapshot.
                TimelineView(.periodic(from: .now, by: 30)) { context in
                    Text(UsageStatusLine.costsUpdatedText(lastScan, now: context.date))
                        .foregroundStyle(TerminalColors.dimmedText)
                }
            }
        }
        .panelFont(size: 10)
    }
}
