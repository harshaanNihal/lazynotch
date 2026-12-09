import Accessibility
import Charts
import SwiftUI

enum CostStatFormatter {
    private static let usdFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = Locale(identifier: "en_US")
        f.currencyCode = "USD"
        f.currencySymbol = "$"
        f.usesGroupingSeparator = true
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    static func tokens(_ n: Int) -> String {
        // Token counts read as K/M/B everywhere; en_IN would otherwise give "430Cr".
        n.formatted(.number.notation(.compactName).locale(Locale(identifier: "en_US")))
    }

    static func usd(_ amount: Double) -> String {
        usdFormatter.string(from: NSNumber(value: amount)) ?? String(format: "$%.2f", amount)
    }

    private static let gptPrefix = "GPT-"
    private static let longestPrefixedGptName = "GPT-5.5"

    /// `compact`: drop "GPT-" from long GPT names so they fit a stat column; rows with room pass false.
    static func modelName(_ raw: String, compact: Bool = true) -> String {
        var s = raw
        if let slash = s.lastIndex(of: "/") { s = String(s[s.index(after: slash)...]) }
        // Antigravity names carry the effort level ("Gemini 4 Hydrogen (High)"); the stat needs only the model.
        if s.hasSuffix(")"), let open = s.lastIndex(of: "("), open > s.startIndex {
            s = String(s[..<open]).trimmingCharacters(in: .whitespaces)
        }
        if s.lowercased().hasPrefix("gpt") {
            let named = "GPT" + s.dropFirst(3)
            guard compact, named.count > longestPrefixedGptName.count, named.hasPrefix(gptPrefix) else {
                return named
            }
            return String(named.dropFirst(gptPrefix.count))
        }
        if s.hasPrefix("claude-") { s.removeFirst("claude-".count) }
        if s.lowercased().hasPrefix("swe-") {
            return sweModelName(s.split(separator: "-").dropFirst().map(String.init))
        }
        let parts = s.split(separator: "-").map(String.init)
        guard let family = parts.first, !family.isEmpty else { return raw }
        let name = family.prefix(1).uppercased() + family.dropFirst()
        let version = parts.dropFirst().joined(separator: ".")
        return version.isEmpty ? name : "\(name) \(version)"
    }

    private static func sweModelName(_ parts: [String]) -> String {
        let version = parts.prefix { Int($0) != nil }
        guard !version.isEmpty else {
            return (["SWE"] + parts.map { $0.prefix(1).uppercased() + $0.dropFirst() }).joined(separator: " ")
        }
        return "SWE-" + version.joined(separator: ".")
    }
}

/// Computes per-bar grow-in progress (0...1) from the baseline on range/period changes.
struct CostChartSweep: Equatable {
    static let maxStaggerSpread: TimeInterval = 0.08
    static let maxStepDelay: TimeInterval = 0.02
    static let springResponse: TimeInterval = 0.32

    let id: UUID
    let range: CostRange
    let startDate: Date
    let style: MotionStyle

    init(id: UUID = UUID(), range: CostRange, startDate: Date, style: MotionStyle) {
        self.id = id
        self.range = range
        self.startDate = startDate
        self.style = style
    }

    static func supportsSweep(style: MotionStyle, reduceMotion: Bool) -> Bool {
        Motion.select(style, reduceMotion: reduceMotion) != nil
    }

    static func stepDelay(barCount: Int) -> TimeInterval {
        guard barCount > 1 else { return 0 }
        return min(maxStepDelay, maxStaggerSpread / Double(barCount - 1))
    }

    static func delay(at index: Int, barCount: Int) -> TimeInterval {
        guard index > 0, barCount > 1 else { return 0 }
        return Double(min(index, barCount - 1)) * stepDelay(barCount: barCount)
    }

    static func totalDuration(barCount: Int) -> TimeInterval {
        delay(at: max(0, barCount - 1), barCount: barCount) + springResponse
    }

    func progress(
        at index: Int,
        barCount: Int,
        date: Date,
        motionStyle: MotionStyle,
        reduceMotion: Bool
    ) -> Double {
        guard Self.supportsSweep(style: motionStyle, reduceMotion: reduceMotion) else {
            return 1
        }
        let elapsedSinceStart = date.timeIntervalSince(startDate)
        if elapsedSinceStart >= Self.totalDuration(barCount: barCount) {
            return 1
        }
        let barElapsed = elapsedSinceStart - Self.delay(at: index, barCount: barCount)
        guard barElapsed > 0 else { return 0 }
        let dampingRatio: Double = motionStyle == .lively ? 0.82 : 1.0
        let spring = Spring(response: Self.springResponse, dampingRatio: dampingRatio)
        return max(0, spring.value(target: 1.0, time: barElapsed))
    }

    static func progress(
        at index: Int,
        barCount: Int,
        currentRange: CostRange,
        settledRange: CostRange?,
        activeSweep: CostChartSweep?,
        date: Date,
        motionStyle: MotionStyle,
        reduceMotion: Bool
    ) -> Double {
        guard supportsSweep(style: motionStyle, reduceMotion: reduceMotion) else {
            return 1
        }
        if let activeSweep, activeSweep.range == currentRange {
            return activeSweep.progress(
                at: index,
                barCount: barCount,
                date: date,
                motionStyle: motionStyle,
                reduceMotion: reduceMotion
            )
        }
        if let settledRange, settledRange != currentRange {
            // Range changed on this render pass; hold at baseline until onChange starts the sweep.
            return 0
        }
        return 1
    }
}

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

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: DailyCostReport.DayEntry?
    /// A clicked or arrow-stepped day stays selected until Esc, another click or a range change.
    @State private var isPinned = false
    @FocusState private var chartFocused: Bool
    @State private var settledRange: CostRange?
    @State private var activeSweep: CostChartSweep?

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
        VStack(alignment: .leading, spacing: Self.sectionSpacing) {
            if let onRangeChange {
                rangeHeader(onRangeChange: onRangeChange)
            }
            if let report {
                statsRow(report)
                VStack(alignment: .leading, spacing: 5) {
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
                                Text(tooltipTitle(for: first, granularity: report.granularity))
                                Spacer()
                                Text(tooltipTitle(for: last, granularity: report.granularity))
                            }
                            .panelFont(size: 10)
                            .foregroundStyle(TerminalColors.secondaryText)
                            .accessibilityHidden(true)
                        }
                    }
                    if report.entries.contains(where: { $0.requestCount > 0 && $0.pricedFraction < 1 }) {
                        Text("Some models lack pricing, so cost is partial")
                            .panelFont(size: 10)
                            .foregroundStyle(TerminalColors.secondaryText)
                            .padding(.bottom, -9)
                    }
                }
            } else {
                Text("Scanning usage…")
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundStyle(TerminalColors.secondaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: scaledStatRowHeight + Self.sectionSpacing + scaledChartHeight)
            }
        }
        .onAppear {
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
                activeSweep = CostChartSweep(range: newRange, startDate: Date(), style: style)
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
        VStack(alignment: .leading, spacing: 6) {
            SegmentedChoice(
                options: Array(CostRange.Kind.allCases),
                selection: Binding(
                    get: { range.kind },
                    set: { kind in
                        if range.kind != kind { onRangeChange(CostRange.fromKind(kind)) }
                    }
                ),
                name: Self.rangeKindTitle,
                compact: true
            )
            if range.showsStepper {
                stepperRow(onRangeChange: onRangeChange)
            }
        }
    }

    private static let stepperLabelWidth: CGFloat = 116

    private func stepperRow(onRangeChange: @escaping (CostRange) -> Void) -> some View {
        let isMonth = range.kind == .month
        let prevLabel = isMonth ? String(localized: "Previous month") : String(localized: "Previous year")
        let nextLabel = isMonth ? String(localized: "Next month") : String(localized: "Next year")
        return HStack(spacing: 6) {
            Button {
                onRangeChange(range.stepped(by: -1))
            } label: {
                Image(systemName: "chevron.left")
                    .panelIcon(size: 10, weight: .semibold)
                    .foregroundStyle(TerminalColors.secondaryText)
                    .frame(width: 20 * panelScale, height: 18 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(prevLabel)

            let periodText = Self.periodLabel(range: range, now: now, calendar: calendar)
            Text(periodText)
                .panelFont(size: 11, weight: .semibold) { $0.monospacedDigit() }
                .foregroundStyle(TerminalColors.primaryText)
                .lineLimit(1)
                .frame(width: Self.stepperLabelWidth * panelScale)
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: periodText)

            Button {
                onRangeChange(range.stepped(by: 1))
            } label: {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 10, weight: .semibold)
                    .foregroundStyle(range.canStepForward ? TerminalColors.secondaryText : TerminalColors.dimmedText.opacity(0.4))
                    .frame(width: 20 * panelScale, height: 18 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!range.canStepForward)
            .accessibilityLabel(nextLabel)

            Spacer(minLength: 0)
        }
        .frame(height: 18 * panelScale)
    }

    private static func rangeKindTitle(_ kind: CostRange.Kind) -> String {
        switch kind {
        case .last7: String(localized: "7D")
        case .last30: String(localized: "30D")
        case .last90: String(localized: "90D")
        case .month: String(localized: "Month")
        case .year: String(localized: "Year")
        case .allTime: String(localized: "All time")
        }
    }

    static func periodLabel(range: CostRange, now: Date, calendar: Calendar) -> String {
        switch range {
        case .month(let offset):
            let current = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
            let target = calendar.date(byAdding: .month, value: offset, to: current) ?? current
            return monthYearLongFormatter(calendar: calendar).string(from: target)
        case .year(let offset):
            let current = calendar.date(from: calendar.dateComponents([.year], from: now)) ?? now
            let target = calendar.date(byAdding: .year, value: offset, to: current) ?? current
            return yearFormatter(calendar: calendar).string(from: target)
        case .last7:
            return String(localized: "7d")
        case .last30:
            return String(localized: "30d")
        case .last90:
            return String(localized: "90d")
        case .allTime:
            return String(localized: "All time")
        }
    }

    static func emptyRangeMessage(range: CostRange, now: Date, calendar: Calendar) -> String {
        switch range {
        case .last7:
            String(localized: "No usage in the last 7 days")
        case .last30:
            String(localized: "No usage in the last 30 days")
        case .last90:
            String(localized: "No usage in the last 90 days")
        case .month, .year:
            String(localized: "No usage in \(periodLabel(range: range, now: now, calendar: calendar))")
        case .allTime:
            String(localized: "No usage yet")
        }
    }

    private static func isEmpty(_ r: DailyCostReport) -> Bool {
        r.entries.allSatisfy { $0.requestCount == 0 && $0.costUSD == 0 && $0.totalTokens == 0 }
    }

    private static let pairedColumnWeights: [CGFloat] = [0.32, 0.34, 0.34]
    private static let singleColumnWeights: [CGFloat] = [0.42, 0.24, 0.34]
    private static let statSpacing: CGFloat = 12
    private static let statValueBaseSize: CGFloat = 15

    static func statItems(
        _ r: DailyCostReport,
        selected: DailyCostReport.DayEntry?,
        range: CostRange = .last30,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> [(title: String, value: String, subtitle: String?)] {
        let tokenOnly = r.provider.isTokenBased
        switch range {
        case .last30, .last7, .last90:
            let df = dayFormatter(calendar: calendar)
            let windowTitle = switch range {
            case .last7: String(localized: "7 days")
            case .last90: String(localized: "90 days")
            default: String(localized: "30 days")
            }
            let selectedTokens = CostStatFormatter.tokens(selected?.totalTokens ?? r.todayTokens)
            let windowTokens = CostStatFormatter.tokens(r.windowTokens)
            return [
                (
                    selected.map { df.string(from: $0.date) } ?? String(localized: "Today"),
                    tokenOnly ? selectedTokens : CostStatFormatter.usd(selected?.costUSD ?? r.todayCostUSD),
                    tokenOnly ? apiEstimate(selected?.costUSD ?? r.todayCostUSD) : String(localized: "\(selectedTokens) tokens · at API prices")
                ),
                (
                    windowTitle,
                    tokenOnly ? windowTokens : CostStatFormatter.usd(r.windowCostUSD),
                    tokenOnly ? apiEstimate(r.windowCostUSD) : String(localized: "\(windowTokens) tokens · at API prices")
                ),
                (
                    String(localized: "Top model"),
                    (selected.map(\.topModel) ?? r.topModel).map { CostStatFormatter.modelName($0) } ?? "—",
                    nil
                ),
            ]
        case .month, .year, .allTime:
            if let selected {
                let label = r.granularity == .month
                    ? monthYearShortFormatter(calendar: calendar).string(from: selected.date)
                    : dayFormatter(calendar: calendar).string(from: selected.date)
                let items: [(title: String, value: String, subtitle: String?)] = [
                    (label, CostStatFormatter.usd(selected.costUSD), nil),
                    (String(localized: "Tokens"), CostStatFormatter.tokens(selected.totalTokens), nil),
                    (
                        String(localized: "Top model"),
                        selected.topModel.map { CostStatFormatter.modelName($0) } ?? "—",
                        nil
                    ),
                ]
                // No dollar column for a token-only provider: its tokens take the first column.
                return tokenOnly ? [(label, items[1].value, nil), items[2]] : items
            }
            let title: String
            if case .allTime = range {
                if let earliest = r.earliestDate {
                    let dateText = sinceFormatter(calendar: calendar).string(from: earliest)
                    title = String(localized: "All time · since \(dateText)")
                } else {
                    title = String(localized: "All time")
                }
            } else {
                title = periodLabel(range: range, now: now, calendar: calendar)
            }
            let items: [(title: String, value: String, subtitle: String?)] = [
                (title, CostStatFormatter.usd(r.windowCostUSD), nil),
                (String(localized: "Tokens"), CostStatFormatter.tokens(r.windowTokens), nil),
                (
                    String(localized: "Top model"),
                    r.topModel.map { CostStatFormatter.modelName($0) } ?? "—",
                    nil
                ),
            ]
            return tokenOnly ? [(title, items[1].value, nil), items[2]] : items
        }
    }

    /// A token-based provider's subtitle: what the tokens would cost at API prices, never presented as spend.
    static func apiEstimate(_ usd: Double) -> String {
        String(localized: "≈ \(CostStatFormatter.usd(usd)) at API prices")
    }

    private static let modelSizingReference = "Opus 4.8"

    /// Model names are sized as the reference so a long one truncates instead of shrinking every value.
    static func sizingValueSets(
        _ r: DailyCostReport,
        range: CostRange = .last30,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> [[String]] {
        let selections = [nil] + r.entries.filter { $0.requestCount > 0 }
        return selections.map { entry in
            var values = statItems(r, selected: entry, range: range, now: now, calendar: calendar).map(\.value)
            values[values.count - 1] = modelSizingReference
            return values
        }
    }

    @ViewBuilder private func statsRow(_ r: DailyCostReport) -> some View {
        let items = Self.statItems(r, selected: currentEntry(r), range: range, now: now, calendar: calendar)
        let peerValues = sizingPeerReports.flatMap { Self.sizingValueSets($0, range: range, now: now, calendar: calendar) }
        let weights = range.showsToday ? Self.pairedColumnWeights : Self.singleColumnWeights
        GeometryReader { geo in
            let available = geo.size.width - Self.statSpacing * CGFloat(items.count - 1)
            let widths = Array(weights.prefix(items.count)).map { $0 * available }
            let valueSize = Self.fittedValueFontSize(
                valueSets: Self.sizingValueSets(r, range: range, now: now, calendar: calendar) + peerValues,
                widths: widths,
                scale: panelScale
            )
            HStack(alignment: .top, spacing: Self.statSpacing) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    stat(item.title, item.value, subtitle: item.subtitle, valueSize: valueSize)
                        .frame(width: widths[index], alignment: .leading)
                }
            }
        }
        .frame(height: scaledStatRowHeight)
    }

    private static let statRowHeight: CGFloat = 34
    private static let pairedStatRowHeight: CGFloat = 46

    private static let statLayoutSafetyMargin: CGFloat = 2

    private struct FitKey: Hashable {
        let valueSets: [[String]]
        let widths: [CGFloat]
        let scale: CGFloat
        let packId: String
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
            let themed = ThemeStore.shared.resolved.typography.nsFont(size: size * scale)
            let font = NSFontManager.shared.convert(themed, toHaveTrait: .boldFontMask)
            let fits = pairs.allSatisfy { value, width in
                (value as NSString).size(withAttributes: [.font: font]).width <= width - statLayoutSafetyMargin
            }
            if fits { return size }
            size -= 1
        }
        return size
    }

    private func stat(_ title: String, _ value: String, subtitle: String? = nil, valueSize: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).panelFont(size: 10).foregroundStyle(TerminalColors.secondaryText)
                .lineLimit(1)
            Text(value).panelFont(size: valueSize, weight: .semibold) { $0.monospacedDigit() }
                .foregroundStyle(TerminalColors.primaryText)
                .lineLimit(1)
                .contentTransition(.numericText())
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: value)
            if let subtitle {
                Text(subtitle).panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundStyle(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: subtitle)
            }
        }
    }

    private func shade(rank: Int, provider: CostProvider) -> Color {
        let shades = switch provider {
        case .claude: TerminalColors.claudeChartShades
        case .codex: TerminalColors.codexChartShades
        case .devin: TerminalColors.devinChartShades
        case .antigravity: TerminalColors.antigravityChartShades
        }
        return shades[min(rank, shades.count - 1)]
    }

    private func segmentSeries(_ s: DailyCostReport.Segment) -> CostSeries? {
        guard let key = s.models.first else { return nil }
        return series.first { $0.key == key }
    }

    private func segmentColor(_ s: DailyCostReport.Segment, reportProvider: CostProvider) -> Color {
        segmentSeries(s)?.color ?? shade(rank: s.rank, provider: reportProvider)
    }

    nonisolated static func dayTokensTitle(dayLabel: String, bundle: Bundle = .main) -> String {
        String(
            localized: "cost.dayTokensTitle",
            defaultValue: "\(dayLabel) tokens",
            bundle: bundle,
            comment: "Token column title for a hovered day. Translations may omit the date: the column beside it already shows it."
        )
    }

    private static let defaultDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMd")
        return f
    }()

    private static let defaultMonthYearShortFormatter: DateFormatter = {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("yyyyMMM")
        return f
    }()

    private static func dayFormatter(calendar: Calendar) -> DateFormatter {
        if calendar.timeZone == TimeZone.current && calendar.identifier == Calendar.current.identifier {
            return defaultDayFormatter
        }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("MMMd")
        return f
    }

    private static func monthYearShortFormatter(calendar: Calendar) -> DateFormatter {
        if calendar.timeZone == TimeZone.current && calendar.identifier == Calendar.current.identifier {
            return defaultMonthYearShortFormatter
        }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("yyyyMMM")
        return f
    }

    private static func monthYearLongFormatter(calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("yyyyMMMM")
        return f
    }

    private static func yearFormatter(calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("yyyy")
        return f
    }

    private static func sinceFormatter(calendar: Calendar) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate("dMMMy")
        return f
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
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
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
    private static let tooltipRowSpacing: CGFloat = 3
    private static let tooltipVerticalPadding: CGFloat = 5

    private func tooltipTitle(for entry: DailyCostReport.DayEntry, granularity: CostGranularity) -> String {
        switch granularity {
        case .day: Self.dayFormatter(calendar: calendar).string(from: entry.date)
        case .month: Self.monthYearShortFormatter(calendar: calendar).string(from: entry.date)
        }
    }

    /// A segment's tokens, led by its dollars unless the provider has no cost.
    static func segmentDetail(_ s: DailyCostReport.Segment, provider: CostProvider) -> String {
        let tokens = String(localized: "\(CostStatFormatter.tokens(s.tokens)) tokens")
        return provider.isTokenBased ? tokens : "\(CostStatFormatter.usd(s.costUSD)) · \(tokens)"
    }

    private func tooltipRows(
        _ e: DailyCostReport.DayEntry, r: DailyCostReport) -> [(color: Color, label: String)]
    {
        e.segments.map { s in
            let name: String
            if let series = segmentSeries(s) {
                name = series.name
            } else if s.models.count == 1 {
                name = CostStatFormatter.modelName(s.models[0])
            } else {
                name = String(localized: "Other")
            }
            return (segmentColor(s, reportProvider: r.provider),
                    String(localized: "\(name) \(Self.segmentDetail(s, provider: r.provider))", comment: "A chart tooltip row: the model or account name, then its cost or token count."))
        }
    }

    private func tooltip(title: String, rows: [(color: Color, label: String)]) -> some View {
        VStack(alignment: .leading, spacing: Self.tooltipRowSpacing) {
            Text(title)
                .panelFont(size: 10, weight: .semibold)
                .foregroundStyle(TerminalColors.secondaryText)
                .lineLimit(1)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 4) {
                    Circle().fill(row.color).frame(width: 6, height: 6)
                    Text(row.label)
                        .panelFont(size: 10)
                        .foregroundStyle(TerminalColors.primaryText)
                        .lineLimit(1)
                }
                .frame(height: Self.tooltipRowHeight)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, Self.tooltipVerticalPadding)
        .background(RoundedRectangle(cornerRadius: 6).fill(NightPalette.well))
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
        TimelineView(.animation(paused: !isSweeping)) { timeline in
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
                        .foregroundStyle(segmentColor(s.segment, reportProvider: r.provider))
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
            CostSeries(key: CostProvider.claude.rawValue, name: AgentProvider.claude.displayName, color: TerminalColors.claudeOrange),
            CostSeries(key: CostProvider.codex.rawValue, name: AgentProvider.codex.displayName, color: TerminalColors.codexAccent),
            CostSeries(key: CostProvider.devin.rawValue, name: AgentProvider.devin.displayName, color: TerminalColors.devinAccent),
        ]
    }
}
