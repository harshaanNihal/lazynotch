import Foundation

/// The Day page headline: the event in progress, else the next one today, else a clear day.
nonisolated enum DayHeadline: Equatable {
    case now(title: String)
    case upNext(title: String, minutes: Int)
    /// More than an hour away: the clock time reads better than "in 135 min".
    case later(title: String, start: Date)
    /// Nothing scheduled, and the day had no timed events.
    case clear
    /// Every timed event today is over.
    case finished

    static let countdownLimit: TimeInterval = 60 * 60

    static func resolve(events: [PlannerEvent], now: Date) -> DayHeadline {
        let timed = events.filter { !$0.isAllDay && $0.end > now }
        if let current = timed.filter({ $0.start <= now }).min(by: { $0.start < $1.start }) {
            return .now(title: current.title)
        }
        guard let next = timed.min(by: { $0.start < $1.start }) else {
            return events.contains { !$0.isAllDay } ? .finished : .clear
        }
        let seconds = next.start.timeIntervalSince(now)
        guard seconds <= countdownLimit else { return .later(title: next.title, start: next.start) }
        return .upNext(title: next.title, minutes: max(1, Int((seconds / 60).rounded(.up))))
    }
}
