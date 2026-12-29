import XCTest
@testable import lazynotch

final class CostRangeTests: XCTestCase {
    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }

    private func day(_ s: String) -> Date {
        let f = DateFormatter()
        f.calendar = utcCalendar
        f.timeZone = utcCalendar.timeZone
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)!
    }

    private func totals(input: Int = 100, output: Int = 50, costNanos: Int) -> ModelTokenTotals {
        ModelTokenTotals(input: input, output: output, costNanos: costNanos, requestCount: 1, pricedCount: 1)
    }

    func testMonthSteppingCrossesYearBoundary() {
        let janNow = day("2026-01-15")
        let decReport = DailyCostReport.make(
            provider: .claude,
            buckets: ["2025-12-31": ["claude-opus-4": totals(costNanos: 2_000_000_000)]],
            range: .month(offset: -1),
            now: janNow,
            calendar: utcCalendar
        )

        XCTAssertEqual(decReport.entries.count, 31)
        XCTAssertEqual(decReport.entries.first?.day, "2025-12-01")
        XCTAssertEqual(decReport.entries.last?.day, "2025-12-31")
        XCTAssertEqual(decReport.windowCostUSD, 2.0, accuracy: 1e-9)
    }

    func testLeapAndNonLeapFebruary() {
        let leapReport = DailyCostReport.make(
            provider: .claude,
            buckets: [:],
            range: .month(offset: -1),
            now: day("2024-03-10"),
            calendar: utcCalendar
        )
        XCTAssertEqual(leapReport.entries.count, 29)
        XCTAssertEqual(leapReport.entries.last?.day, "2024-02-29")

        let nonLeapReport = DailyCostReport.make(
            provider: .claude,
            buckets: [:],
            range: .month(offset: -1),
            now: day("2025-03-10"),
            calendar: utcCalendar
        )
        XCTAssertEqual(nonLeapReport.entries.count, 28)
        XCTAssertEqual(nonLeapReport.entries.last?.day, "2025-02-28")
    }

    func testCurrentMonthEndsAtTodayAndPastMonthEndsAtMonthEnd() {
        let now = day("2026-11-12")
        let currentMonth = DailyCostReport.make(
            provider: .claude, buckets: [:], range: .month(offset: 0), now: now, calendar: utcCalendar
        )
        XCTAssertEqual(currentMonth.entries.count, 12)
        XCTAssertEqual(currentMonth.entries.first?.day, "2026-11-01")
        XCTAssertEqual(currentMonth.entries.last?.day, "2026-11-12")

        let pastMonth = DailyCostReport.make(
            provider: .claude, buckets: [:], range: .month(offset: -1), now: now, calendar: utcCalendar
        )
        XCTAssertEqual(pastMonth.entries.count, 31)
        XCTAssertEqual(pastMonth.entries.first?.day, "2026-10-01")
        XCTAssertEqual(pastMonth.entries.last?.day, "2026-10-31")
    }

    func testYearOffsetsAndMonthlyAggregation() {
        let now = day("2026-04-10")
        let buckets: DayModelBuckets = [
            "2025-02-10": ["claude-opus-4": totals(costNanos: 4_000_000_000)],
            "2025-02-20": ["claude-sonnet-4": totals(costNanos: 1_000_000_000)],
            "2025-11-05": [
                "claude-haiku-4": totals(costNanos: 500_000_000),
                "claude-fable-5": totals(costNanos: 2_000_000_000),
                "claude-opus-4": totals(costNanos: 3_000_000_000),
            ],
            "2026-01-15": ["claude-opus-4": totals(costNanos: 6_000_000_000)],
        ]

        let previousYear = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .year(offset: -1), now: now, calendar: utcCalendar
        )
        XCTAssertEqual(previousYear.granularity, .month)
        XCTAssertEqual(previousYear.entries.count, 12)
        XCTAssertEqual(previousYear.entries.first?.day, "2025-01")
        XCTAssertEqual(previousYear.entries.last?.day, "2025-12")
        XCTAssertEqual(previousYear.entries[1].day, "2025-02")
        XCTAssertEqual(previousYear.entries[1].costUSD, 5.0, accuracy: 1e-9)
        XCTAssertEqual(previousYear.entries[10].day, "2025-11")
        XCTAssertEqual(previousYear.entries[10].costUSD, 5.5, accuracy: 1e-9)
        XCTAssertEqual(previousYear.windowCostUSD, 10.5, accuracy: 1e-9)
        XCTAssertEqual(previousYear.shadedModels, ["claude-opus-4", "claude-fable-5", "claude-sonnet-4", "claude-haiku-4"])
        // November has no sonnet (rank 2), and haiku keeps its own rank.
        XCTAssertEqual(previousYear.entries[10].segments.map(\.rank), [0, 1, 3])
        XCTAssertEqual(previousYear.entries[10].segments.last?.models, ["claude-haiku-4"])

        let currentYear = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .year(offset: 0), now: now, calendar: utcCalendar
        )
        XCTAssertEqual(currentYear.entries.map(\.day), ["2026-01", "2026-02", "2026-03", "2026-04"])
        XCTAssertEqual(currentYear.windowCostUSD, 6.0, accuracy: 1e-9)
    }

    func testAllTimeStartsAtEarliestBucketAndMonthlyCombinedRanksModels() {
        let now = day("2026-12-04")
        let claude: DayModelBuckets = [
            "2026-10-09": ["claude-opus-4": totals(costNanos: 2_000_000_000)],
            "2026-12-01": ["claude-sonnet-4": totals(costNanos: 1_000_000_000)],
        ]
        let codex: DayModelBuckets = [
            "2026-11-15": ["gpt-5.5": totals(costNanos: 5_000_000_000)],
        ]

        let single = DailyCostReport.make(
            provider: .claude, buckets: claude, range: .allTime, now: now, calendar: utcCalendar
        )
        XCTAssertEqual(single.granularity, .month)
        XCTAssertEqual(single.earliestDate, day("2026-10-09"))
        XCTAssertEqual(single.entries.map(\.day), ["2026-10", "2026-11", "2026-12"])
        XCTAssertEqual(single.windowCostUSD, 3.0, accuracy: 1e-9)

        let combined = DailyCostReport.combined(
            [(key: "claude", buckets: claude), (key: "codex", buckets: codex)],
            provider: .claude, range: .allTime, now: now, calendar: utcCalendar
        )
        XCTAssertEqual(combined.earliestDate, day("2026-10-09"))
        XCTAssertEqual(combined.entries.map(\.day), ["2026-10", "2026-11", "2026-12"])
        XCTAssertEqual(combined.topModel, "gpt-5.5")
        XCTAssertEqual(combined.entries[1].topModel, "gpt-5.5")
        XCTAssertEqual(combined.windowCostUSD, 8.0, accuracy: 1e-9)

        let emptyAllTime = DailyCostReport.make(
            provider: .claude, buckets: [:], range: .allTime, now: now, calendar: utcCalendar
        )
        XCTAssertTrue(emptyAllTime.entries.isEmpty)
        XCTAssertNil(emptyAllTime.earliestDate)
    }

    func testLast30MatchesLegacyDailyReportAndLast7HasSevenDays() {
        let now = day("2026-12-04")
        let buckets: DayModelBuckets = [
            "2026-11-10": ["claude-opus-4": totals(costNanos: 1_000_000_000)],
            "2026-12-02": ["claude-opus-4": totals(costNanos: 3_000_000_000)],
            "2026-12-04": ["claude-sonnet-4": totals(costNanos: 4_000_000_000)],
        ]
        let windowStart = utcCalendar.date(byAdding: .day, value: -29, to: now)!
        let legacy = DailyCostReport.make(
            provider: .claude, buckets: buckets, windowStart: windowStart, today: now, calendar: utcCalendar
        )
        let ranged30 = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .last30, now: now, calendar: utcCalendar
        )
        XCTAssertEqual(ranged30, legacy)

        let ranged7 = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .last7, now: now, calendar: utcCalendar
        )
        XCTAssertEqual(ranged7.entries.count, 7)
        XCTAssertEqual(ranged7.windowCostUSD, 7.0, accuracy: 1e-9)
    }

    func testAppSettingsPersistsKindOnlyAndResetsOffsets() {
        let suiteName = "CostRangeTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        XCTAssertEqual(AppSettings.costRange(in: defaults), .last30)

        AppSettings.setCostRange(.month(offset: -3), in: defaults)
        XCTAssertEqual(AppSettings.costRange(in: defaults), .month(offset: 0))

        AppSettings.setCostRange(.year(offset: -1), in: defaults)
        XCTAssertEqual(AppSettings.costRange(in: defaults), .allTime, "Year has no tab, so it opens on All time")

        AppSettings.setCostRange(.allTime, in: defaults)
        XCTAssertEqual(AppSettings.costRange(in: defaults), .allTime)
    }

    @MainActor
    func testDashboardStatItemsUsePairedThreeColumnLayoutForRollingAndSingleForPeriods() {
        let now = day("2026-12-04")
        let buckets: DayModelBuckets = [
            "2026-10-09": ["claude-opus-4": totals(input: 1_000, output: 500, costNanos: 2_000_000_000)],
            "2026-12-04": ["claude-sonnet-4": totals(input: 600, output: 400, costNanos: 3_000_000_000)],
        ]

        let report30 = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .last30, now: now, calendar: utcCalendar
        )
        let stats30 = CostDashboardView.statItems(report30, selected: nil, range: .last30, now: now, calendar: utcCalendar)
        XCTAssertEqual(stats30.count, 3)
        XCTAssertEqual(stats30[0].title, String(localized: "Today"))
        XCTAssertEqual(stats30[0].subtitle, String(localized: "1K tokens"))
        XCTAssertEqual(stats30[1].title, CostDashboardView.lastPrefix + "30d")
        XCTAssertEqual(stats30[1].subtitle, String(localized: "1K tokens"))
        XCTAssertEqual(stats30[2].title, String(localized: "Top model"))

        let report7 = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .last7, now: now, calendar: utcCalendar
        )
        let hovered = report7.entries.last
        let stats7 = CostDashboardView.statItems(report7, selected: hovered, range: .last7, now: now, calendar: utcCalendar)
        XCTAssertEqual(stats7.count, 3)
        XCTAssertEqual(stats7[1].title, CostDashboardView.lastPrefix + "7d")
        XCTAssertEqual(stats7[0].subtitle, String(localized: "1K tokens"))

        // The page's lead is the picked period's total, and a hovered day never changes it.
        let lead7 = CostDashboardView.leadFigures(report7, selected: hovered, range: .last7, now: now, calendar: utcCalendar)
        XCTAssertEqual(lead7.total.title, CostDashboardView.lastPrefix + "7d")
        XCTAssertEqual(lead7.total.value, stats7[1].value)
        XCTAssertEqual(lead7.rest.map(\.title), [stats7[0].title, stats7[2].title])
        let lead30 = CostDashboardView.leadFigures(report30, selected: nil, range: .last30, now: now, calendar: utcCalendar)
        XCTAssertEqual(lead30.total.title, CostDashboardView.lastPrefix + "30d")

        let reportMonth = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .month(offset: -1), now: now, calendar: utcCalendar
        )
        let statsMonth = CostDashboardView.statItems(
            reportMonth, selected: nil, range: .month(offset: -1), now: now, calendar: utcCalendar
        )
        XCTAssertEqual(statsMonth.count, 3)
        XCTAssertNil(statsMonth[0].subtitle)
        XCTAssertFalse(statsMonth.map(\.title).contains(String(localized: "Today")))

        let leadMonth = CostDashboardView.leadFigures(reportMonth, selected: nil, range: .month(offset: -1), now: now, calendar: utcCalendar)
        XCTAssertEqual(leadMonth.total.title, statsMonth[0].title)
        XCTAssertEqual(leadMonth.rest.count, 2)
        let hoveredMonth = CostDashboardView.leadFigures(
            reportMonth, selected: reportMonth.entries.first, range: .month(offset: -1), now: now, calendar: utcCalendar)
        XCTAssertEqual(hoveredMonth.total.value, leadMonth.total.value)
        XCTAssertEqual(hoveredMonth.rest.count, 3)

        let reportAll = DailyCostReport.make(
            provider: .claude, buckets: buckets, range: .allTime, now: now, calendar: utcCalendar
        )
        let statsAll = CostDashboardView.statItems(reportAll, selected: nil, range: .allTime, now: now, calendar: utcCalendar)
        XCTAssertEqual(statsAll.count, 3)
        XCTAssertTrue(statsAll[0].title.contains("2026"))
    }

    @MainActor
    func testTabVisibilityFollowsSelectedRangeSpend() async {
        let cal = Calendar.current
        let now = Date()
        let todayKey = DailyCostReport.dayKey(now, calendar: cal)
        let oldDayKey = DailyCostReport.dayKey(cal.date(byAdding: .day, value: -45, to: now)!, calendar: cal)

        let todayTotals = totals(costNanos: 2_000_000_000)
        let oldTotals = totals(costNanos: 5_000_000_000)
        let claudeStore = CostHistoryStore(calendar: cal, provider: .claude) { _ in
            [todayKey: ["claude-sonnet-4": todayTotals]]
        }
        let codexStore = CostHistoryStore(calendar: cal, provider: .codex) { _ in
            [oldDayKey: ["gpt-5": oldTotals]]
        }
        await claudeStore.refresh()
        await codexStore.refresh()

        let view30 = UsageDetailView(
            claudeUsage: ClaudeUsageService(),
            codexUsage: CodexUsageService(),
            devinUsage: DevinUsageService(readUsage: { _ in nil }),
            costStore: claudeStore,
            codexCostStore: codexStore,
            devinCostStore: CostHistoryStore(provider: .devin) { _ in [:] },
            defaultProvider: .claude,
            initialRange: .last30
        )
        XCTAssertFalse(view30.codexHasData)
        XCTAssertEqual(view30.tabs, [.provider(.claude)])

        let viewAll = UsageDetailView(
            claudeUsage: ClaudeUsageService(),
            codexUsage: CodexUsageService(),
            devinUsage: DevinUsageService(readUsage: { _ in nil }),
            costStore: claudeStore,
            codexCostStore: codexStore,
            devinCostStore: CostHistoryStore(provider: .devin) { _ in [:] },
            defaultProvider: .claude,
            initialRange: .allTime
        )
        XCTAssertTrue(viewAll.codexHasData)
        XCTAssertEqual(viewAll.tabs, [.provider(.claude), .provider(.codex), .all])
    }

    @MainActor
    func testBrandChartColorsRestoredAndNightTonesPreserved() {
        XCTAssertEqual(AgentProvider.claude.accentColor, TerminalColors.claudeOrange)
        XCTAssertEqual(AgentProvider.codex.accentColor, TerminalColors.codexAccent)
        XCTAssertEqual(AgentProvider.devin.accentColor, TerminalColors.devinAccent)

        XCTAssertEqual(TerminalColors.claudeChartShades.first, TerminalColors.claudeOrangeDeep)
        XCTAssertEqual(TerminalColors.devinChartShades.first, TerminalColors.devinAccentDeep)
        XCTAssertEqual(
            CostSeries.providers.map(\.color),
            [TerminalColors.claudeOrange, TerminalColors.codexAccent, TerminalColors.devinAccent, TerminalColors.antigravityAccent]
        )
    }

    @MainActor
    func testUsageDetailViewComputesReportsForSelectedRange() async throws {
        let cal = Calendar.current
        let now = Date()
        let todayKey = DailyCostReport.dayKey(now, calendar: cal)
        let lastYearDate = cal.date(byAdding: .year, value: -1, to: now)!
        let lastYearKey = DailyCostReport.dayKey(lastYearDate, calendar: cal)

        let lastYearTotals = totals(costNanos: 4_000_000_000)
        let todayTotals = totals(costNanos: 2_000_000_000)
        let claudeStore = CostHistoryStore(calendar: cal, provider: .claude) { _ in
            [
                lastYearKey: ["claude-opus-4": lastYearTotals],
                todayKey: ["claude-sonnet-4": todayTotals],
            ]
        }
        await claudeStore.refresh()

        let viewAllTime = UsageDetailView(
            claudeUsage: ClaudeUsageService(),
            codexUsage: CodexUsageService(),
            devinUsage: DevinUsageService(readUsage: { _ in nil }),
            costStore: claudeStore,
            codexCostStore: CostHistoryStore(provider: .codex) { _ in [:] },
            devinCostStore: CostHistoryStore(provider: .devin) { _ in [:] },
            defaultProvider: .claude,
            initialRange: .allTime
        )
        let reportAll = try XCTUnwrap(viewAllTime.claudeCostReport)
        XCTAssertEqual(reportAll.granularity, .month)
        XCTAssertEqual(reportAll.windowCostUSD, 6.0, accuracy: 1e-9)

        let view30 = UsageDetailView(
            claudeUsage: ClaudeUsageService(),
            codexUsage: CodexUsageService(),
            devinUsage: DevinUsageService(readUsage: { _ in nil }),
            costStore: claudeStore,
            codexCostStore: CostHistoryStore(provider: .codex) { _ in [:] },
            devinCostStore: CostHistoryStore(provider: .devin) { _ in [:] },
            defaultProvider: .claude,
            initialRange: .last30
        )
        let report30 = try XCTUnwrap(view30.claudeCostReport)
        XCTAssertEqual(report30.granularity, .day)
        XCTAssertEqual(report30.windowCostUSD, 2.0, accuracy: 1e-9)
    }

    func testLast90CoversNinetyDaysEndingToday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 4, hour: 15))!
        let bounds = try XCTUnwrap(CostRange.last90.bounds(now: now, buckets: [:], calendar: calendar))
        XCTAssertEqual(bounds.end, calendar.startOfDay(for: now))
        XCTAssertEqual(calendar.dateComponents([.day], from: bounds.start, to: bounds.end).day, 89)
        XCTAssertEqual(CostRange.last90.granularity, .day)
        XCTAssertTrue(CostRange.last90.showsToday)
    }

    func testSavedRangesWithoutATabOpenOnTheNearestShownTab() {
        XCTAssertEqual(CostRange(kindRawValue: "last90"), .last30)
        XCTAssertEqual(CostRange(kindRawValue: "year"), .allTime)
        XCTAssertEqual(CostRange(kindRawValue: "month"), .month(offset: 0))
    }
}
