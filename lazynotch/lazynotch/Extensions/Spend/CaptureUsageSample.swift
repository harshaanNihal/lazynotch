import Foundation

/// Capture mode's usage: neutral, deterministic sample figures that stand in for the owner's transcripts, usage files and
/// limits. Nothing here reads the machine or the network.
nonisolated enum CaptureUsageSample {
    /// Each model's share of a day's spend.
    private static let claudeModels: [(name: String, share: Double)] = [("claude-opus-5-6", 0.55), ("claude-sonnet-5-6", 0.37), ("claude-haiku-5-5", 0.08)]
    private static let codexModels: [(name: String, share: Double)] = [("gpt-5.1-codex", 0.7), ("gpt-5.1-codex-mini", 0.3)]
    /// Days of history, newest last.
    static let days = 60

    /// Cost history for the provider, `scale` shrinking it for a second account. Devin and Antigravity stay empty.
    static func buckets(provider: AgentProvider, scale: Double = 1, now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) -> DayModelBuckets {
        let models: [(name: String, share: Double)]
        let dailyDollars: Double
        switch provider {
        case .claude: (models, dailyDollars) = (claudeModels, 14 * scale)
        case .codex: (models, dailyDollars) = (codexModels, 6 * scale)
        case .devin, .cursor, .opencode, .gemini, .copilot, .antigravity: return [:]
        }
        let today = calendar.startOfDay(for: now)
        var result: DayModelBuckets = [:]
        for back in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            let weekend = calendar.isDateInWeekend(day)
            // A fixed wobble per day, lighter on weekends, so the chart has shape but never changes between runs.
            let factor = (0.35 + 0.65 * abs(sin(Double(back) * 1.7))) * (weekend ? 0.3 : 1)
            var perModel: [String: ModelTokenTotals] = [:]
            for model in models {
                let dollars = dailyDollars * factor * model.share
                let tokens = Int(dollars * 160_000)
                perModel[model.name] = ModelTokenTotals(
                    input: tokens / 20, cacheRead: tokens * 3 / 4, cacheCreation: tokens / 10, output: tokens / 20,
                    costNanos: Int(dollars * 1_000_000_000), requestCount: max(1, Int(dollars * 9)), pricedCount: max(1, Int(dollars * 9))
                )
            }
            result[DailyCostReport.dayKey(day, calendar: calendar)] = perModel
        }
        return result
    }

    /// A 5-hour and a weekly limit, `percent` used, resetting `hours` from now.
    static func quota(percent: Double, resetsInHours hours: Double, now: Date = Date()) -> QuotaPeriod {
        QuotaPeriod(utilization: percent, resetsAt: ISO8601Timestamps.plain.string(from: now.addingTimeInterval(hours * 3600)))
    }

    /// Agent hours for the last week: a working day of overlapping sessions, a lighter evening, quiet weekends.
    static func agentHours(now: Date = Date(), calendar: Calendar = .autoupdatingCurrent) -> AgentHoursReport {
        let today = calendar.startOfDay(for: now)
        var intervals: [AgentActivityInterval] = []
        for back in 0..<AgentHoursReport.maxDays {
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { continue }
            let quiet = calendar.isDateInWeekend(day)
            // (provider, start hour, hours long): Claude carries the day, Codex joins for a stretch.
            let blocks: [(AgentProvider, Double, Double)] = quiet
                ? [(.claude, 11, 1.5)]
                : [(.claude, 9 + Double(back % 3) * 0.5, 3), (.claude, 10.5, 2), (.codex, 13, 2.5), (.claude, 14, 3.5), (.claude, 20, 1 + Double(back % 2))]
            for (index, block) in blocks.enumerated() {
                guard let start = calendar.date(byAdding: .minute, value: Int(block.1 * 60), to: day) else { continue }
                let end = start.addingTimeInterval(block.2 * 3600)
                guard start < now else { continue }
                intervals.append(AgentActivityInterval(sessionId: "sample-\(back)-\(index)", provider: block.0, start: start, end: min(end, now)))
            }
        }
        return AgentHoursReport.make(intervals: intervals, now: now, calendar: calendar)
    }
}
