import Foundation

/// The chronological Day > Today model: separates all-day events, interleaves timed events and timed
/// reminders around `now`, and groups untimed reminders under Anytime.
nonisolated struct TodayTimeline: Equatable, Sendable {
    enum TimedItem: Identifiable, Equatable, Sendable {
        case event(PlannerEvent, isPast: Bool)
        case reminder(PlannerTask, due: Date, isPast: Bool)

        var id: String {
            switch self {
            case .event(let event, _): "event-\(event.id)"
            case .reminder(let task, _, _): "reminder-\(task.id)"
            }
        }

        var sortDate: Date {
            switch self {
            case .event(let event, _): event.start
            case .reminder(_, let due, _): due
            }
        }

        var title: String {
            switch self {
            case .event(let event, _): event.title
            case .reminder(let task, _, _): task.title
            }
        }

        var isPast: Bool {
            switch self {
            case .event(_, let past), .reminder(_, _, let past): past
            }
        }

        private var kindOrder: Int {
            switch self {
            case .event: 0
            case .reminder: 1
            }
        }

        static func chronologicalOrder(_ lhs: TimedItem, _ rhs: TimedItem) -> Bool {
            if lhs.sortDate != rhs.sortDate { return lhs.sortDate < rhs.sortDate }
            if lhs.kindOrder != rhs.kindOrder { return lhs.kindOrder < rhs.kindOrder }
            let titleOrder = lhs.title.localizedCaseInsensitiveCompare(rhs.title)
            if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
            return lhs.id < rhs.id
        }
    }

    let allDayEvents: [PlannerEvent]
    let timedBeforeNow: [TimedItem]
    let timedAfterNow: [TimedItem]
    let anytimeTasks: [PlannerTask]

    var timedItems: [TimedItem] { timedBeforeNow + timedAfterNow }

    static func build(
        events: [PlannerEvent],
        tasks: [PlannerTask],
        now: Date,
        calendar: Calendar = .current
    ) -> TodayTimeline {
        var allDay: [PlannerEvent] = []
        var timed: [TimedItem] = []

        for event in events {
            if event.isEffectivelyAllDay(on: now, calendar: calendar) {
                allDay.append(event)
            } else {
                timed.append(.event(event, isPast: event.end <= now))
            }
        }

        var anytime: [PlannerTask] = []
        for task in tasks {
            if task.dueHasTime, let due = task.due {
                timed.append(.reminder(task, due: due, isPast: task.isCompleted || due < now))
            } else {
                anytime.append(task)
            }
        }

        timed.sort(by: TimedItem.chronologicalOrder)

        let splitIndex = timed.firstIndex { $0.sortDate > now } ?? timed.endIndex
        let before = Array(timed[..<splitIndex])
        let after = Array(timed[splitIndex...])

        return TodayTimeline(
            allDayEvents: allDay,
            timedBeforeNow: before,
            timedAfterNow: after,
            anytimeTasks: anytime
        )
    }
}
