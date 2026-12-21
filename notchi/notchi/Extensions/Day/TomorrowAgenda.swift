import Foundation

/// Tomorrow's events for the Today page, so a call just after midnight is visible the evening before.
nonisolated struct TomorrowAgenda: Equatable, Sendable {
    let allDay: [PlannerEvent]
    let timed: [PlannerEvent]

    var isEmpty: Bool { allDay.isEmpty && timed.isEmpty }

    /// Events that start before tomorrow (including ones still running into it) belong to today.
    static func split(
        events: [PlannerEvent],
        now: Date,
        calendar: Calendar = .current
    ) -> (today: [PlannerEvent], tomorrow: [PlannerEvent]) {
        guard let tomorrowStart = tomorrowStart(now: now, calendar: calendar) else { return (events, []) }
        return (events.filter { $0.start < tomorrowStart }, events.filter { $0.start >= tomorrowStart })
    }

    static func build(events: [PlannerEvent], now: Date, calendar: Calendar = .current) -> TomorrowAgenda {
        guard let start = tomorrowStart(now: now, calendar: calendar),
              let end = calendar.date(byAdding: .day, value: 1, to: start)
        else { return TomorrowAgenda(allDay: [], timed: []) }
        let tomorrow = events.filter { $0.start >= start && $0.start < end }
        let allDay = tomorrow.filter { $0.isEffectivelyAllDay(on: start, calendar: calendar) }
        let timed = tomorrow.filter { !$0.isEffectivelyAllDay(on: start, calendar: calendar) }
            .sorted { ($0.start, $0.title) < ($1.start, $1.title) }
        return TomorrowAgenda(allDay: allDay, timed: timed)
    }

    static func tomorrowStart(now: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now))
    }
}
