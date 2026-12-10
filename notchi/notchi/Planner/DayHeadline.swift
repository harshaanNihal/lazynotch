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

    /// `tomorrowEvents` only matter once today has nothing left: a call within the hour counts down across midnight.
    static func resolve(
        events: [PlannerEvent],
        tomorrowEvents: [PlannerEvent] = [],
        now: Date,
        calendar: Calendar = .current
    ) -> DayHeadline {
        let timedEvents = events.filter { !$0.isEffectivelyAllDay(on: now, calendar: calendar) }
        let activeOrUpcoming = timedEvents.filter { $0.end > now }
        if let current = activeOrUpcoming.filter({ $0.start <= now }).min(by: { $0.start < $1.start }) {
            return .now(title: current.title)
        }
        guard let next = activeOrUpcoming.min(by: { $0.start < $1.start }) else {
            let tomorrow = TomorrowAgenda.build(events: tomorrowEvents, now: now, calendar: calendar).timed.first
            if let tomorrow {
                let seconds = tomorrow.start.timeIntervalSince(now)
                if seconds <= countdownLimit {
                    return .upNext(title: tomorrow.title, minutes: max(1, Int((seconds / 60).rounded(.up))))
                }
            }
            return timedEvents.isEmpty && tomorrow == nil ? .clear : .finished
        }
        let seconds = next.start.timeIntervalSince(now)
        guard seconds <= countdownLimit else { return .later(title: next.title, start: next.start) }
        return .upNext(title: next.title, minutes: max(1, Int((seconds / 60).rounded(.up))))
    }
}
