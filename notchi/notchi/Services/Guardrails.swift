import Foundation

enum Guardrails {
    static let paceWindowSeconds: TimeInterval = 15 * 60
    static let minimumPaceSamples = 3

    /// Projects minutes until 100% usage from a linear fit over the last 15 minutes of samples.
    /// Returns nil when fewer than 3 samples exist in the window, the rate is non-positive,
    /// or the projected time-to-100% is after `resetsAt`.
    static func minutesLeft(
        samples: [(date: Date, percent: Double)],
        now: Date,
        resetsAt: Date?
    ) -> Double? {
        let cutoff = now.addingTimeInterval(-paceWindowSeconds)
        let recent = samples
            .filter { $0.date >= cutoff && $0.date <= now }
            .sorted { $0.date < $1.date }

        guard recent.count >= minimumPaceSamples, let firstDate = recent.first?.date else {
            return nil
        }

        let xs = recent.map { $0.date.timeIntervalSince(firstDate) / 60.0 }
        let ys = recent.map(\.percent)
        let count = Double(recent.count)
        let meanX = xs.reduce(0, +) / count
        let meanY = ys.reduce(0, +) / count

        var numerator = 0.0
        var denominator = 0.0
        for (x, y) in zip(xs, ys) {
            let dx = x - meanX
            numerator += dx * (y - meanY)
            denominator += dx * dx
        }

        guard denominator > 0 else { return nil }
        let slopePerMinute = numerator / denominator
        guard slopePerMinute > 0 else { return nil }

        let currentPercent = recent.last?.percent ?? meanY
        let remainingPercent = max(0, 100.0 - currentPercent)
        let projectedMinutes = remainingPercent / slopePerMinute

        if let resetsAt, now.addingTimeInterval(projectedMinutes * 60) > resetsAt {
            return nil
        }

        return projectedMinutes
    }

    /// Returns whole seconds remaining in the prompt-cache warm window, or nil once expired.
    static func cacheSecondsLeft(
        lastActivity: Date,
        now: Date,
        window: TimeInterval = 300
    ) -> Int? {
        let remaining = window - now.timeIntervalSince(lastActivity)
        guard remaining > 0 else { return nil }
        return Int(remaining)
    }

    /// One date per second across the last minute of the cache window, the only stretch the row shows anything.
    static func cacheCoolingTicks(lastActivity: Date, window: TimeInterval = 300) -> [Date] {
        (0...60).map { lastActivity.addingTimeInterval(window - 60 + TimeInterval($0)) }
    }

    static func formattedPaceText(minutesLeft: Double) -> String {
        let totalMinutes = max(0, Int(minutesLeft.rounded()))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            return String(localized: "~\(hours)h \(minutes)m left at this pace")
        }
        return String(localized: "~\(minutes)m left at this pace")
    }
}

@MainActor
final class UsagePaceStore {
    static let shared = UsagePaceStore()

    private let maxSamplesPerKey = 60
    private var samplesByKey: [String: [(date: Date, percent: Double)]] = [:]

    init() {}

    func record(key: String, percent: Double, at date: Date) {
        var samples = samplesByKey[key, default: []]
        samples.append((date: date, percent: percent))
        if samples.count > maxSamplesPerKey {
            samples.removeFirst(samples.count - maxSamplesPerKey)
        }
        samplesByKey[key] = samples
    }

    func minutesLeft(key: String, now: Date, resetsAt: Date?) -> Double? {
        Guardrails.minutesLeft(samples: samplesByKey[key] ?? [], now: now, resetsAt: resetsAt)
    }

    static func claudeKey(for service: ClaudeUsageService) -> String {
        if service === ClaudeUsageService.shared {
            return "\(AgentProvider.claude.rawValue):default"
        }
        for account in ClaudeUsageServices.shared.trackedAccounts {
            if ClaudeUsageServices.shared.service(for: account) === service {
                return "\(AgentProvider.claude.rawValue):\(account.storageSuffix ?? "default")"
            }
        }
        return "\(AgentProvider.claude.rawValue):default"
    }
}
