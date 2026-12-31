import Foundation

nonisolated struct UsagePeriodDisplay: Equatable {
    let title: String
    let percentUsed: Int
    let resetText: String?
    var isStale: Bool = false
    /// Where usage would be at an even pace (0...1), when the window's length is known.
    var paceFraction: Double? = nil
    /// The time left alone ("3h 30m"), for a figure with no room for the whole caption.
    var timeToReset: String? = nil

    var isAheadOfPace: Bool {
        !isStale && UsageMetrics.isAheadOfPace(percentUsed: percentUsed, paceFraction: paceFraction)
    }
}

nonisolated struct ExtraUsageDisplay: Equatable {
    let usedUSD: Double
    let monthlyLimitUSD: Double

    var percentUsed: Int {
        guard monthlyLimitUSD > 0 else { return 0 }
        return min(max(Int((usedUSD / monthlyLimitUSD * 100).rounded()), 0), 100)
    }
}

nonisolated enum UsageMetrics {
    static let sessionLength: TimeInterval = 5 * 3600
    static let dayLength: TimeInterval = 24 * 3600
    static let weekLength: TimeInterval = 7 * dayLength

    static func paceFraction(resetDate: Date?, length: TimeInterval?, now: Date = Date()) -> Double? {
        guard let resetDate, let length, length > 0, resetDate > now else { return nil }
        return min(max(1 - resetDate.timeIntervalSince(now) / length, 0), 1)
    }

    static func isAheadOfPace(percentUsed: Int, paceFraction: Double?) -> Bool {
        guard let paceFraction else { return false }
        return Double(percentUsed) / 100 > paceFraction + 0.02
    }

    /// "24% used".
    static func percentUsedText(_ percent: Int) -> String { String(localized: "\(percent)% used") }

    /// The masthead draws the number large and "used" at caption size; this is the number's half of `percentUsedText`.
    static func percentFigureText(_ percent: Int) -> String { String(localized: "\(percent)%") }

    /// The reset caption, with the pace warning appended when use is running faster than the window allows.
    static func resetCaption(_ resetText: String, isAheadOfPace: Bool) -> String {
        isAheadOfPace ? String(localized: "\(resetText) · on pace to run out early") : resetText
    }

    /// The even-pace fraction for the ring's window; Antigravity's non-weekly window has no known length.
    @MainActor
    static func paceFraction(for window: UsageWindow, now: Date = Date()) -> Double? {
        let length: TimeInterval? = if window.isWeekly {
            weekLength
        } else {
            switch window.source {
            case .devin: dayLength
            case .claude, .codex: sessionLength
            case .cursor, .opencode, .gemini, .copilot, .antigravity: nil
            }
        }
        return paceFraction(resetDate: window.period.resetDate, length: length, now: now)
    }

    /// Where a footer bar's pace mark sits: a tick at the share it will reach by reset, or past the end.
    enum PaceMark: Equatable {
        case tick(Double)
        case pastEnd
    }

    /// Too early in a window, one burst projects far past the end, so the mark waits for a tenth of the window.
    static let paceMarkMinimumElapsed = 0.1

    /// Projects the average pace since the window opened to its reset. A recent-pace run-out (`runsOutBeforeReset`,
    /// the same signal as the "left at this pace" text) always wins, so the bar never contradicts that text.
    static func paceMark(
        percentUsed: Int, resetDate: Date?, length: TimeInterval?, runsOutBeforeReset: Bool, now: Date = Date()
    ) -> PaceMark? {
        if runsOutBeforeReset { return .pastEnd }
        guard percentUsed > 0,
              let elapsed = paceFraction(resetDate: resetDate, length: length, now: now),
              elapsed >= paceMarkMinimumElapsed else { return nil }
        let projected = Double(percentUsed) / 100 / elapsed
        return projected >= 1 ? .pastEnd : .tick(projected)
    }

    static func periodDisplay(
        title: String, usage: QuotaPeriod?, isStale: Bool = false, length: TimeInterval? = nil, now: Date = Date()
    ) -> UsagePeriodDisplay? {
        guard let usage else { return nil }
        return periodDisplay(title: title, period: usage, isStale: isStale, length: length, now: now)
    }

    static func periodDisplay(
        title: String, period: QuotaPeriod, isStale: Bool = false, length: TimeInterval? = nil, now: Date = Date()
    ) -> UsagePeriodDisplay {
        UsagePeriodDisplay(
            title: title,
            percentUsed: min(max(period.usagePercentage, 0), 100),
            resetText: period.formattedResetTime.map { String(localized: "resets in \($0)") },
            isStale: isStale,
            paceFraction: paceFraction(resetDate: period.resetDate, length: length, now: now),
            timeToReset: period.formattedResetTime
        )
    }

    /// An Antigravity quota window; one already past its reset reads as stale.
    static func antigravityDisplay(window: AntigravityStatus.QuotaWindow, now: Date = Date()) -> UsagePeriodDisplay {
        periodDisplay(title: window.title, period: window.period, isStale: window.period.resetDate.map { $0 <= now } ?? false, now: now)
    }

    static func claudeHasData(usage: QuotaPeriod?, weeklyUsage: QuotaPeriod?, modelUsage: QuotaPeriod?, extraUsage: ExtraUsage?) -> Bool {
        usage != nil || weeklyUsage != nil || modelUsage != nil || extraUsageDisplay(extraUsage) != nil
    }

    static func codexHasData(usage: QuotaPeriod?, weeklyUsage: QuotaPeriod?) -> Bool {
        usage != nil || weeklyUsage != nil
    }

    static func extraUsageDisplay(_ extraUsage: ExtraUsage?) -> ExtraUsageDisplay? {
        guard let extraUsage,
              extraUsage.isEnabled,
              let monthlyLimit = extraUsage.monthlyLimit, monthlyLimit > 0,
              let usedCredits = extraUsage.usedCredits else {
            return nil
        }
        return ExtraUsageDisplay(
            usedUSD: usedCredits / centsPerDollar,
            monthlyLimitUSD: monthlyLimit / centsPerDollar
        )
    }

    // The OAuth usage endpoint reports extra_usage credits in cents.
    private static let centsPerDollar = 100.0
}
