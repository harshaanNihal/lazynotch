import SwiftUI

extension CostDashboardView {
    static func periodLabel(range: CostRange, now: Date, calendar: Calendar) -> String {
        switch range {
        case .month(let offset):
            let current = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
            let target = calendar.date(byAdding: .month, value: offset, to: current) ?? current
            return formatter("yyyyMMMM", calendar: calendar).string(from: target)
        case .year(let offset):
            let current = calendar.date(from: calendar.dateComponents([.year], from: now)) ?? now
            let target = calendar.date(byAdding: .year, value: offset, to: current) ?? current
            return formatter("yyyy", calendar: calendar).string(from: target)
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

    /// The window stat's title starts with this, so the view can keep its duration lowercase.
    static let lastPrefix = String(localized: "Last ")

    typealias StatItem = (title: String, value: String, subtitle: String?)

    /// The figures for a page that leads with the period's total. The total never follows the hovered day; the rest do.
    static func leadFigures(
        _ r: DailyCostReport,
        selected: DailyCostReport.DayEntry?,
        range: CostRange,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) -> (total: StatItem, rest: [StatItem]) {
        // Ranges with a "Today" put the total second.
        let totalIndex = range.showsToday ? 1 : 0
        let period = statItems(r, selected: nil, range: range, now: now, calendar: calendar)
        var rest = selected == nil ? period : statItems(r, selected: selected, range: range, now: now, calendar: calendar)
        // Without a "Today", a hovered day takes the total's place in the list instead of standing beside it.
        if range.showsToday || selected == nil { rest.remove(at: totalIndex) }
        return (period[totalIndex], rest)
    }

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
            let df = formatter("MMMd", calendar: calendar)
            let windowTitle = lastPrefix + periodLabel(range: range, now: now, calendar: calendar)
            let selectedTokens = CostStatFormatter.tokens(selected?.totalTokens ?? r.todayTokens)
            let windowTokens = CostStatFormatter.tokens(r.windowTokens)
            return [
                (
                    selected.map { df.string(from: $0.date) } ?? String(localized: "Today"),
                    tokenOnly ? selectedTokens : "≈ " + CostStatFormatter.usdStat(selected?.costUSD ?? r.todayCostUSD),
                    tokenOnly ? apiEstimate(selected?.costUSD ?? r.todayCostUSD) : String(localized: "\(selectedTokens) tokens")
                ),
                (
                    windowTitle,
                    tokenOnly ? windowTokens : "≈ " + CostStatFormatter.usdStat(r.windowCostUSD),
                    tokenOnly ? apiEstimate(r.windowCostUSD) : String(localized: "\(windowTokens) tokens")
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
                    ? formatter("yyyyMMM", calendar: calendar).string(from: selected.date)
                    : formatter("MMMd", calendar: calendar).string(from: selected.date)
                let items: [(title: String, value: String, subtitle: String?)] = [
                    (label, "≈ " + CostStatFormatter.usdStat(selected.costUSD), nil),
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
                    let dateText = formatter("dMMMy", calendar: calendar).string(from: earliest)
                    title = String(localized: "All time · since \(dateText)")
                } else {
                    title = String(localized: "All time")
                }
            } else {
                title = periodLabel(range: range, now: now, calendar: calendar)
            }
            let items: [(title: String, value: String, subtitle: String?)] = [
                (title, "≈ " + CostStatFormatter.usdStat(r.windowCostUSD), nil),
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
        String(localized: "≈ \(CostStatFormatter.usdStat(usd)) at API prices")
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

    private struct FormatterKey: Hashable {
        let template: String
        let calendarID: Calendar.Identifier
        let timeZoneID: String
        let localeID: String
    }

    private static var formatters: [FormatterKey: DateFormatter] = [:]

    /// Cached per template, calendar, time zone and locale; building a DateFormatter on every render is slow.
    static func formatter(_ template: String, calendar: Calendar) -> DateFormatter {
        let key = FormatterKey(
            template: template, calendarID: calendar.identifier,
            timeZoneID: calendar.timeZone.identifier, localeID: Locale.current.identifier
        )
        if let cached = formatters[key] { return cached }
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.setLocalizedDateFormatFromTemplate(template)
        formatters[key] = f
        return f
    }
}
