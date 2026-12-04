import Foundation

nonisolated enum CostProvider: String, Codable, Sendable, CaseIterable {
    case claude
    case codex
    case devin
    case antigravity

    /// Antigravity has no dollar cost, only plan quota, so its charts and stats count tokens.
    var isTokenBased: Bool { self == .antigravity }
}

nonisolated struct ModelTokenTotals: Equatable, Sendable, Codable {
    var input: Int = 0
    var cacheRead: Int = 0
    var cacheCreation: Int = 0
    var cacheCreation1h: Int = 0
    var output: Int = 0
    var costNanos: Int = 0
    var requestCount: Int = 0
    var pricedCount: Int = 0

    var totalTokens: Int { input + cacheRead + cacheCreation + output }
    var costUSD: Double { Double(costNanos) / 1_000_000_000 }

    static func + (l: ModelTokenTotals, r: ModelTokenTotals) -> ModelTokenTotals {
        ModelTokenTotals(
            input: l.input + r.input, cacheRead: l.cacheRead + r.cacheRead,
            cacheCreation: l.cacheCreation + r.cacheCreation,
            cacheCreation1h: l.cacheCreation1h + r.cacheCreation1h,
            output: l.output + r.output, costNanos: l.costNanos + r.costNanos,
            requestCount: l.requestCount + r.requestCount, pricedCount: l.pricedCount + r.pricedCount)
    }

    static func += (l: inout ModelTokenTotals, r: ModelTokenTotals) {
        l = l + r
    }
}

typealias DayModelBuckets = [String: [String: ModelTokenTotals]]

nonisolated enum CostGranularity: Equatable, Sendable {
    case day
    case month
}

nonisolated enum CostRange: Codable, Equatable, Hashable, Sendable {
    case last7
    case last30
    case last90
    case month(offset: Int)
    case year(offset: Int)
    case allTime

    enum Kind: String, CaseIterable, Codable, Hashable, Sendable {
        case last7
        case last30
        case last90
        case month
        case year
        case allTime
    }

    var kind: Kind {
        switch self {
        case .last7: .last7
        case .last30: .last30
        case .last90: .last90
        case .month: .month
        case .year: .year
        case .allTime: .allTime
        }
    }

    init?(kindRawValue: String?) {
        guard let kindRawValue, let kind = Kind(rawValue: kindRawValue) else { return nil }
        self = Self.fromKind(kind)
    }

    static func fromKind(_ kind: Kind) -> CostRange {
        switch kind {
        case .last7: .last7
        case .last30: .last30
        case .last90: .last90
        case .month: .month(offset: 0)
        case .year: .year(offset: 0)
        case .allTime: .allTime
        }
    }

    var granularity: CostGranularity {
        switch self {
        case .last7, .last30, .last90, .month: .day
        case .year, .allTime: .month
        }
    }

    var showsToday: Bool {
        switch self {
        case .last7, .last30, .last90: true
        case .month, .year, .allTime: false
        }
    }

    var showsStepper: Bool {
        switch self {
        case .month, .year: true
        case .last7, .last30, .last90, .allTime: false
        }
    }

    var canStepForward: Bool {
        switch self {
        case .month(let offset), .year(let offset): offset < 0
        case .last7, .last30, .last90, .allTime: false
        }
    }

    func stepped(by delta: Int) -> CostRange {
        switch self {
        case .month(let offset): .month(offset: min(0, offset + delta))
        case .year(let offset): .year(offset: min(0, offset + delta))
        case .last7, .last30, .last90, .allTime: self
        }
    }

    /// Date bounds `(start, end)` in `calendar`, plus the earliest non-empty day for `.allTime`.
    func bounds(
        now: Date,
        buckets: DayModelBuckets,
        calendar: Calendar
    ) -> (start: Date, end: Date, earliestDay: Date?)? {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .last7:
            let start = calendar.date(byAdding: .day, value: -6, to: today)!
            return (start, today, nil)
        case .last30:
            let start = calendar.date(byAdding: .day, value: -29, to: today)!
            return (start, today, nil)
        case .last90:
            let start = calendar.date(byAdding: .day, value: -89, to: today)!
            return (start, today, nil)
        case .month(let offset):
            let currentMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: today))!
            let targetMonth = calendar.date(byAdding: .month, value: offset, to: currentMonth)!
            let nextMonth = calendar.date(byAdding: .month, value: 1, to: targetMonth)!
            let lastDay = calendar.date(byAdding: .day, value: -1, to: nextMonth)!
            return (targetMonth, min(lastDay, today), nil)
        case .year(let offset):
            let currentYear = calendar.date(from: calendar.dateComponents([.year], from: today))!
            let targetYear = calendar.date(byAdding: .year, value: offset, to: currentYear)!
            let nextYear = calendar.date(byAdding: .year, value: 1, to: targetYear)!
            let lastDay = calendar.date(byAdding: .day, value: -1, to: nextYear)!
            return (targetYear, min(lastDay, today), nil)
        case .allTime:
            guard let earliest = DailyCostReport.earliestDate(in: buckets, upTo: today, calendar: calendar) else {
                return nil
            }
            return (earliest, today, earliest)
        }
    }
}

nonisolated struct DailyCostReport: Equatable, Sendable {
    nonisolated struct Segment: Equatable, Sendable, Identifiable {
        let rank: Int
        let costUSD: Double
        let models: [String]
        var tokens: Int = 0
        var id: Int { rank }
    }

    nonisolated struct DayEntry: Equatable, Sendable, Identifiable {
        let day: String
        let date: Date
        let costUSD: Double
        let totalTokens: Int
        let requestCount: Int
        let pricedFraction: Double
        let topModel: String?
        let segments: [Segment]
        var id: String { day }
    }

    static let shadedModelCount = 2

    let provider: CostProvider
    let entries: [DayEntry]
    let topModel: String?
    let shadedModels: [String]
    let granularity: CostGranularity
    let earliestDate: Date?

    init(
        provider: CostProvider,
        entries: [DayEntry],
        topModel: String?,
        shadedModels: [String],
        granularity: CostGranularity = .day,
        earliestDate: Date? = nil
    ) {
        self.provider = provider
        self.entries = entries
        self.topModel = topModel
        self.shadedModels = shadedModels
        self.granularity = granularity
        self.earliestDate = earliestDate
    }

    /// What a bar or segment measures: tokens for a token-based provider, else dollars.
    func chartValue(_ entry: DayEntry) -> Double {
        provider.isTokenBased ? Double(entry.totalTokens) : entry.costUSD
    }

    func chartValue(_ segment: Segment) -> Double {
        provider.isTokenBased ? Double(segment.tokens) : segment.costUSD
    }

    var windowCostUSD: Double { entries.reduce(0) { $0 + $1.costUSD } }
    var windowTokens: Int { entries.reduce(0) { $0 + $1.totalTokens } }
    var todayCostUSD: Double { entries.last?.costUSD ?? 0 }
    var todayTokens: Int { entries.last?.totalTokens ?? 0 }

    static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func monthKey(_ date: Date, calendar: Calendar) -> String {
        let c = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    static func date(fromDayKey key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    static func earliestDate(in buckets: DayModelBuckets, upTo limit: Date? = nil, calendar: Calendar) -> Date? {
        let limitKey = limit.map { dayKey($0, calendar: calendar) }
        guard let earliestKey = buckets.keys.filter({ key in
            guard key.count == 10, !(buckets[key]?.isEmpty ?? true) else { return false }
            if let limitKey, key > limitKey { return false }
            return true
        }).min() else {
            return nil
        }
        return date(fromDayKey: earliestKey, calendar: calendar)
    }

    static func make(
        provider: CostProvider, buckets: DayModelBuckets,
        windowStart: Date, today: Date = Date(), end: Date? = nil,
        calendar: Calendar, granularity: CostGranularity = .day,
        earliestDate: Date? = nil,
        shadedModelCount: Int = shadedModelCount) -> DailyCostReport
    {
        let startDay = calendar.startOfDay(for: windowStart)
        let lastDay = calendar.startOfDay(for: end ?? today)
        guard startDay <= lastDay else {
            return DailyCostReport(
                provider: provider, entries: [], topModel: nil, shadedModels: [],
                granularity: granularity, earliestDate: earliestDate)
        }

        var periods: [(key: String, date: Date, models: [String: ModelTokenTotals])] = []
        var windowTotalsByModel: [String: ModelTokenTotals] = [:]

        switch granularity {
        case .day:
            var cursor = startDay
            while cursor <= lastDay {
                let key = dayKey(cursor, calendar: calendar)
                let models = buckets[key] ?? [:]
                for (m, t) in models {
                    windowTotalsByModel[m, default: ModelTokenTotals()] += t
                }
                periods.append((key, cursor, models))
                cursor = calendar.date(byAdding: .day, value: 1, to: cursor)!
            }
        case .month:
            let sinceKey = dayKey(startDay, calendar: calendar)
            let untilKey = dayKey(lastDay, calendar: calendar)
            var monthBuckets: [String: [String: ModelTokenTotals]] = [:]
            for (key, models) in buckets where key >= sinceKey && key <= untilKey {
                let mKey = String(key.prefix(7))
                for (m, t) in models {
                    monthBuckets[mKey, default: [:]][m, default: ModelTokenTotals()] += t
                }
            }
            var cursor = calendar.date(from: calendar.dateComponents([.year, .month], from: startDay))!
            let endMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: lastDay))!
            while cursor <= endMonth {
                let key = monthKey(cursor, calendar: calendar)
                let models = monthBuckets[key] ?? [:]
                for (m, t) in models {
                    windowTotalsByModel[m, default: ModelTokenTotals()] += t
                }
                periods.append((key, cursor, models))
                cursor = calendar.date(byAdding: .month, value: 1, to: cursor)!
            }
        }

        let shadedModels = Array(rankedModels(in: windowTotalsByModel).prefix(shadedModelCount))
        let entries = periods.map { period -> DayEntry in
            var totals = ModelTokenTotals()
            for t in period.models.values { totals += t }
            let priced = totals.requestCount == 0 ? 1 : Double(totals.pricedCount) / Double(totals.requestCount)
            return DayEntry(
                day: period.key, date: period.date, costUSD: totals.costUSD,
                totalTokens: totals.totalTokens, requestCount: totals.requestCount,
                pricedFraction: priced, topModel: topModel(in: period.models),
                segments: segments(for: period.models, shadedModels: shadedModels, tokenBased: provider.isTokenBased))
        }
        return DailyCostReport(
            provider: provider, entries: entries,
            topModel: shadedModels.first, shadedModels: shadedModels,
            granularity: granularity, earliestDate: earliestDate)
    }

    static func make(
        provider: CostProvider, buckets: DayModelBuckets,
        range: CostRange, now: Date, calendar: Calendar,
        shadedModelCount: Int = shadedModelCount) -> DailyCostReport
    {
        guard let bounds = range.bounds(now: now, buckets: buckets, calendar: calendar) else {
            return DailyCostReport(
                provider: provider, entries: [], topModel: nil, shadedModels: [],
                granularity: range.granularity, earliestDate: nil)
        }
        return make(
            provider: provider, buckets: buckets,
            windowStart: bounds.start, today: now, end: bounds.end,
            calendar: calendar, granularity: range.granularity,
            earliestDate: bounds.earliestDay, shadedModelCount: shadedModelCount)
    }

    static func segments(
        for models: [String: ModelTokenTotals], shadedModels: [String], tokenBased: Bool = false) -> [Segment]
    {
        let value: (ModelTokenTotals) -> Double = tokenBased ? { Double($0.totalTokens) } : { $0.costUSD }
        var result: [Segment] = []
        for (rank, model) in shadedModels.enumerated() {
            if let totals = models[model], value(totals) > 0 {
                result.append(Segment(rank: rank, costUSD: totals.costUSD, models: [model], tokens: totals.totalTokens))
            }
        }
        let others = models.filter { !shadedModels.contains($0.key) && value($0.value) > 0 }
        if !others.isEmpty {
            let names = others
                .sorted { lhs, rhs in
                    value(lhs.value) != value(rhs.value)
                        ? value(lhs.value) > value(rhs.value)
                        : lhs.key < rhs.key
                }
                .map(\.key)
            result.append(Segment(
                rank: shadedModels.count,
                costUSD: others.values.reduce(0) { $0 + $1.costUSD },
                models: names,
                tokens: others.values.reduce(0) { $0 + $1.totalTokens }))
        }
        return result
    }

    static func combinedAcrossProviders(
        _ perProvider: [(provider: CostProvider, buckets: DayModelBuckets)],
        windowStart: Date, today: Date = Date(), end: Date? = nil,
        calendar: Calendar, granularity: CostGranularity = .day,
        earliestDate: Date? = nil) -> DailyCostReport
    {
        combined(
            CostProvider.allCases.compactMap { provider in
                perProvider.first { $0.provider == provider }.map { (provider.rawValue, $0.buckets) }
            },
            provider: perProvider.first?.provider ?? .claude,
            windowStart: windowStart, today: today, end: end,
            calendar: calendar, granularity: granularity, earliestDate: earliestDate)
    }

    /// One bar segment per series (a provider, a Claude account, …), stacked in the given order;
    /// each segment's `models` holds just its series key.
    static func combined(
        _ series: [(key: String, buckets: DayModelBuckets)], provider: CostProvider,
        windowStart: Date, today: Date = Date(), end: Date? = nil,
        calendar: Calendar, granularity: CostGranularity = .day,
        earliestDate: Date? = nil) -> DailyCostReport
    {
        let startDay = calendar.startOfDay(for: windowStart)
        let lastDay = calendar.startOfDay(for: end ?? today)
        let sinceKey = dayKey(startDay, calendar: calendar)
        let untilKey = dayKey(lastDay, calendar: calendar)

        var seriesBuckets: DayModelBuckets = [:]
        var modelBuckets: [String: [String: ModelTokenTotals]] = [:]
        for (key, buckets) in series {
            for (day, models) in buckets where day >= sinceKey && day <= untilKey {
                let modelBucketKey = granularity == .month ? String(day.prefix(7)) : day
                for (model, totals) in models {
                    seriesBuckets[day, default: [:]][key, default: ModelTokenTotals()] += totals
                    modelBuckets[modelBucketKey, default: [:]][model, default: ModelTokenTotals()] += totals
                }
            }
        }
        let base = make(
            provider: provider, buckets: seriesBuckets,
            windowStart: windowStart, today: today, end: end,
            calendar: calendar, granularity: granularity,
            earliestDate: earliestDate, shadedModelCount: series.count)
        let order = Dictionary(series.enumerated().map { ($0.element.key, $0.offset) }, uniquingKeysWith: { first, _ in first })
        var windowTotalsByModel: [String: ModelTokenTotals] = [:]
        for entry in base.entries {
            for (model, totals) in modelBuckets[entry.day] ?? [:] {
                windowTotalsByModel[model, default: ModelTokenTotals()] += totals
            }
        }
        let entries = base.entries.map { e in
            DayEntry(
                day: e.day, date: e.date, costUSD: e.costUSD,
                totalTokens: e.totalTokens, requestCount: e.requestCount,
                pricedFraction: e.pricedFraction,
                topModel: topModel(in: modelBuckets[e.day] ?? [:]),
                segments: e.segments.sorted { seriesOrder($0, order) < seriesOrder($1, order) })
        }
        return DailyCostReport(
            provider: base.provider, entries: entries,
            topModel: topModel(in: windowTotalsByModel),
            shadedModels: base.shadedModels,
            granularity: granularity, earliestDate: earliestDate)
    }

    static func combined(
        _ series: [(key: String, buckets: DayModelBuckets)], provider: CostProvider,
        range: CostRange, now: Date, calendar: Calendar) -> DailyCostReport
    {
        let today = calendar.startOfDay(for: now)
        let bounds: (start: Date, end: Date, earliestDay: Date?)?
        if case .allTime = range {
            let earliest = series.compactMap { earliestDate(in: $0.buckets, upTo: today, calendar: calendar) }.min()
            bounds = earliest.map { ($0, today, $0) }
        } else {
            bounds = range.bounds(now: now, buckets: [:], calendar: calendar)
        }
        guard let bounds else {
            return DailyCostReport(
                provider: provider, entries: [], topModel: nil, shadedModels: [],
                granularity: range.granularity, earliestDate: nil)
        }
        return combined(
            series, provider: provider,
            windowStart: bounds.start, today: now, end: bounds.end,
            calendar: calendar, granularity: range.granularity,
            earliestDate: bounds.earliestDay)
    }

    private static func seriesOrder(_ segment: Segment, _ order: [String: Int]) -> Int {
        segment.models.first.flatMap { order[$0] } ?? order.count
    }

    /// Adds up several sources' buckets, e.g. every Claude account's.
    static func merged(_ sources: [DayModelBuckets]) -> DayModelBuckets {
        var result: DayModelBuckets = [:]
        for buckets in sources {
            for (day, models) in buckets {
                for (model, totals) in models {
                    result[day, default: [:]][model, default: ModelTokenTotals()] += totals
                }
            }
        }
        return result
    }

    static func rankedModels(in totalsByModel: [String: ModelTokenTotals]) -> [String] {
        totalsByModel
            .sorted { lhs, rhs in
                if lhs.value.costNanos != rhs.value.costNanos {
                    return lhs.value.costNanos > rhs.value.costNanos
                }
                if lhs.value.totalTokens != rhs.value.totalTokens {
                    return lhs.value.totalTokens > rhs.value.totalTokens
                }
                return lhs.key < rhs.key
            }
            .map(\.key)
    }

    static func topModel(in totalsByModel: [String: ModelTokenTotals]) -> String? {
        rankedModels(in: totalsByModel).first
    }
}
