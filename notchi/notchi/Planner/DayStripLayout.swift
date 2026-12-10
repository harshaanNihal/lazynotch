import Foundation

nonisolated struct DayStripLayout: Equatable, Sendable {
    struct Window: Equatable, Sendable {
        let start: Date
        let end: Date

        var duration: TimeInterval {
            end.timeIntervalSince(start)
        }
    }

    struct EventSpan: Identifiable, Equatable, Sendable {
        let event: PlannerEvent
        let xRange: ClosedRange<CGFloat>
        let lane: Int
        let laneCount: Int

        var id: String { event.id }
    }

    struct ReminderTick: Identifiable, Equatable, Sendable {
        let reminder: PlannerTask
        let x: CGFloat

        var id: String { reminder.id }
    }

    struct HourTick: Identifiable, Equatable, Sendable {
        let date: Date
        let hour: Int
        let x: CGFloat

        var id: Int { hour }
    }

    enum Caption: Equatable, Sendable {
        case upNext(title: String, in: TimeInterval)
        case inProgress(title: String, left: TimeInterval)
        case nothingElse
    }

    struct CenterLabelPlacement: Equatable, Sendable {
        let x: CGFloat
        let showsStart: Bool
        let showsEnd: Bool
    }

    static let defaultStartHour = 9
    static let defaultEndHour = 18
    /// How close the next event must be before the track between now and it is drawn.
    static let closingGapLead: TimeInterval = 15 * 60

    let window: Window
    let eventSpans: [EventSpan]
    let reminderTicks: [ReminderTick]
    let hourTicks: [HourTick]
    let nowX: CGFloat?
    let startLabel: String
    let endLabel: String
    let nowLabel: String?
    /// From the now marker to the next event's start, once that event is within `closingGapLead`.
    let closingGap: ClosedRange<CGFloat>?
    let caption: Caption
    let accessibilitySummary: String

    /// Maps `date` linearly onto `0...width` within `window`, clamping values outside the range.
    static func xPosition(for date: Date, in window: Window, width: CGFloat) -> CGFloat {
        let safeWidth = max(0, width)
        let duration = window.duration
        guard duration > 0, safeWidth > 0 else { return 0 }
        let fraction = date.timeIntervalSince(window.start) / duration
        return CGFloat(min(max(fraction, 0), 1)) * safeWidth
    }

    /// Maps a start/end span onto an x-coordinate range within `window`.
    static func xRange(start: Date, end: Date, in window: Window, width: CGFloat) -> ClosedRange<CGFloat> {
        let startX = xPosition(for: start, in: window, width: width)
        let endX = xPosition(for: end, in: window, width: width)
        return startX...max(startX, endX)
    }

    /// Centers a floating label under `markerX`, clamps it inside `0...totalWidth`,
    /// and hides either end label when the floating label would come within `minGap` of it.
    static func placeCenterLabel(
        markerX: CGFloat,
        labelWidth: CGFloat,
        startWidth: CGFloat,
        endWidth: CGFloat,
        totalWidth: CGFloat,
        minGap: CGFloat = 6
    ) -> CenterLabelPlacement {
        let safeTotal = max(0, totalWidth)
        let clampedWidth = min(max(0, labelWidth), safeTotal)
        let x = min(max(0, markerX - clampedWidth / 2), max(0, safeTotal - clampedWidth))
        let right = x + clampedWidth
        let showsStart = x >= startWidth + minGap
        let showsEnd = right <= safeTotal - endWidth - minGap
        return CenterLabelPlacement(x: x, showsStart: showsStart, showsEnd: showsEnd)
    }

    static func formattedClockTime(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", components.hour ?? 0, components.minute ?? 0)
    }

    /// The time under a point `fraction` of the way along the strip.
    func date(atFraction fraction: Double) -> Date {
        window.start.addingTimeInterval(window.duration * min(max(fraction, 0), 1))
    }

    /// The title of the first event running at `date`, for the hover scrub.
    func eventTitle(at date: Date) -> String? {
        eventSpans.first { $0.event.start <= date && date < $0.event.end }?.event.title
    }

    var captionText: String {
        switch caption {
        case .upNext(let title, let interval):
            String(localized: "Up next · \(title) in \(Self.formattedDuration(interval))")
        case .inProgress(let title, let interval):
            String(localized: "Now · \(title), \(Self.formattedDuration(interval)) left")
        case .nothingElse:
            String(localized: "Nothing else today")
        }
    }

    static func hasTimedItems(
        events: [PlannerEvent],
        reminders: [PlannerTask],
        now: Date,
        calendar: Calendar = .current
    ) -> Bool {
        let dayStart = calendar.startOfDay(for: now)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(24 * 3600)
        return !timedEventsToday(from: events, dayStart: dayStart, dayEnd: dayEnd).isEmpty
            || !timedRemindersToday(from: reminders, dayStart: dayStart, dayEnd: dayEnd).isEmpty
    }

    static func make(
        events: [PlannerEvent],
        reminders: [PlannerTask],
        now: Date,
        calendar: Calendar = .current,
        width: CGFloat
    ) -> DayStripLayout {
        let safeWidth = max(0, width)
        let dayStart = calendar.startOfDay(for: now)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(24 * 3600)

        let todayEvents = timedEventsToday(from: events, dayStart: dayStart, dayEnd: dayEnd)
        let todayReminders = timedRemindersToday(from: reminders, dayStart: dayStart, dayEnd: dayEnd)

        let window = computeWindow(
            events: todayEvents,
            reminders: todayReminders,
            dayStart: dayStart,
            dayEnd: dayEnd,
            calendar: calendar
        )

        let duration = window.duration
        func xPosition(for date: Date) -> CGFloat {
            Self.xPosition(for: date, in: window, width: safeWidth)
        }

        let eventSpans = buildEventSpans(todayEvents, xPosition: xPosition)
        let reminderTicks = todayReminders.map { item in
            ReminderTick(reminder: item.task, x: xPosition(for: item.due))
        }
        let hourTicks = buildHourTicks(
            window: window,
            dayStart: dayStart,
            dayEnd: dayEnd,
            calendar: calendar,
            xPosition: xPosition
        )

        let nowX: CGFloat? = if duration > 0, now >= window.start, now <= window.end {
            xPosition(for: now)
        } else {
            nil
        }

        let startLabel = Self.formattedClockTime(window.start, calendar: calendar)
        let endLabel = window.end >= dayEnd
            ? "24:00"
            : Self.formattedClockTime(window.end, calendar: calendar)
        let nowTime = Self.formattedClockTime(now, calendar: calendar)
        let nowLabel: String? = nowX != nil ? String(localized: "now · \(nowTime)") : nil

        let closingGap: ClosedRange<CGFloat>? = nowX.flatMap { nowX in
            guard let next = eventSpans.filter({ $0.event.start > now }).min(by: { $0.event.start < $1.event.start }),
                  next.event.start.timeIntervalSince(now) <= closingGapLead,
                  next.xRange.lowerBound > nowX
            else { return nil }
            return nowX...next.xRange.lowerBound
        }

        let (caption, nextEvent) = selectCaption(from: todayEvents.map(\.event), now: now)
        let summary = buildAccessibilitySummary(
            startLabel: startLabel,
            endLabel: endLabel,
            nowTime: nowX != nil ? nowTime : nil,
            timedEventCount: todayEvents.count,
            reminderCount: todayReminders.count,
            caption: caption,
            nextEvent: nextEvent
        )

        return DayStripLayout(
            window: window,
            eventSpans: eventSpans,
            reminderTicks: reminderTicks,
            hourTicks: hourTicks,
            nowX: nowX,
            startLabel: startLabel,
            endLabel: endLabel,
            nowLabel: nowLabel,
            closingGap: closingGap,
            caption: caption,
            accessibilitySummary: summary
        )
    }

    static func formattedDuration(_ interval: TimeInterval) -> String {
        let totalMinutes = max(1, Int((interval / 60).rounded(.up)))
        return Duration.seconds(totalMinutes * 60)
            .formatted(.units(allowed: [.hours, .minutes], width: .narrow, zeroValueUnits: .hide))
    }

    // MARK: - Helpers

    private struct ClampedEvent {
        let event: PlannerEvent
        let start: Date
        let end: Date
    }

    private struct TimedReminder {
        let task: PlannerTask
        let due: Date
    }

    private static func timedEventsToday(
        from events: [PlannerEvent],
        dayStart: Date,
        dayEnd: Date
    ) -> [ClampedEvent] {
        events
            .filter { event in
                guard !event.isAllDay else { return false }
                if event.end > event.start {
                    return event.end > dayStart && event.start < dayEnd
                }
                return event.start >= dayStart && event.start < dayEnd
            }
            .map { event in
                let clampedStart = max(event.start, dayStart)
                let clampedEnd = min(max(event.end, clampedStart), dayEnd)
                return ClampedEvent(event: event, start: clampedStart, end: clampedEnd)
            }
            .sorted { lhs, rhs in
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                if lhs.end != rhs.end { return lhs.end < rhs.end }
                if lhs.event.title != rhs.event.title { return lhs.event.title < rhs.event.title }
                return lhs.event.id < rhs.event.id
            }
    }

    private static func timedRemindersToday(
        from reminders: [PlannerTask],
        dayStart: Date,
        dayEnd: Date
    ) -> [TimedReminder] {
        reminders
            .compactMap { task -> TimedReminder? in
                guard !task.isCompleted, task.dueHasTime, let due = task.due else { return nil }
                guard due >= dayStart && due < dayEnd else { return nil }
                return TimedReminder(task: task, due: due)
            }
            .sorted { lhs, rhs in
                if lhs.due != rhs.due { return lhs.due < rhs.due }
                if lhs.task.title != rhs.task.title { return lhs.task.title < rhs.task.title }
                return lhs.task.id < rhs.task.id
            }
    }

    private static func computeWindow(
        events: [ClampedEvent],
        reminders: [TimedReminder],
        dayStart: Date,
        dayEnd: Date,
        calendar: Calendar
    ) -> Window {
        let defaultStart = calendar.date(bySettingHour: defaultStartHour, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(TimeInterval(defaultStartHour) * 3600)
        let defaultEnd = calendar.date(bySettingHour: defaultEndHour, minute: 0, second: 0, of: dayStart)
            ?? dayStart.addingTimeInterval(TimeInterval(defaultEndHour) * 3600)

        let timestamps = events.flatMap { [$0.start, $0.end] } + reminders.map(\.due)
        guard let earliest = timestamps.min(), let latest = timestamps.max() else {
            return Window(start: defaultStart, end: defaultEnd)
        }

        let start: Date
        if earliest < defaultStart {
            let hourStart = calendar.dateInterval(of: .hour, for: earliest)?.start ?? earliest
            start = max(dayStart, hourStart)
        } else {
            start = defaultStart
        }

        let end: Date
        if latest > defaultEnd {
            if latest >= dayEnd {
                end = dayEnd
            } else if let hourInterval = calendar.dateInterval(of: .hour, for: latest) {
                end = latest == hourInterval.start ? latest : min(dayEnd, hourInterval.end)
            } else {
                end = min(dayEnd, latest)
            }
        } else {
            end = defaultEnd
        }

        return Window(start: start, end: max(start, end))
    }

    private static func buildEventSpans(
        _ events: [ClampedEvent],
        xPosition: (Date) -> CGFloat
    ) -> [EventSpan] {
        guard !events.isEmpty else { return [] }

        var placements: [(event: PlannerEvent, startX: CGFloat, endX: CGFloat, lane: Int, cluster: Int)] = []
        var laneEnds: [Date] = []
        var clusterIndex = -1
        var clusterMaxEnd = Date.distantPast
        var clusterMaxLane: [Int: Int] = [:]

        for item in events {
            if item.start >= clusterMaxEnd {
                clusterIndex += 1
                laneEnds.removeAll(keepingCapacity: true)
            }
            clusterMaxEnd = max(clusterMaxEnd, item.end)

            let lane: Int
            if let freeLane = laneEnds.firstIndex(where: { $0 <= item.start }) {
                lane = freeLane
                laneEnds[freeLane] = item.end
            } else {
                lane = laneEnds.count
                laneEnds.append(item.end)
            }

            clusterMaxLane[clusterIndex] = max(clusterMaxLane[clusterIndex] ?? 0, lane)
            placements.append((
                event: item.event,
                startX: xPosition(item.start),
                endX: xPosition(item.end),
                lane: lane,
                cluster: clusterIndex
            ))
        }

        return placements.map { placement in
            let laneCount = (clusterMaxLane[placement.cluster] ?? 0) + 1
            return EventSpan(
                event: placement.event,
                xRange: placement.startX...max(placement.startX, placement.endX),
                lane: placement.lane,
                laneCount: laneCount
            )
        }
    }

    private static func buildHourTicks(
        window: Window,
        dayStart: Date,
        dayEnd: Date,
        calendar: Calendar,
        xPosition: (Date) -> CGFloat
    ) -> [HourTick] {
        let spanHours = max(1, Int((window.duration / 3600).rounded()))
        let stepHours = spanHours <= 12 ? 2 : 3

        var ticks: [HourTick] = []
        for hourOffset in 0...24 where hourOffset % stepHours == 0 {
            let candidate: Date? = if hourOffset == 24 {
                dayEnd
            } else {
                calendar.date(byAdding: .hour, value: hourOffset, to: dayStart)
            }
            guard let tickDate = candidate, tickDate >= window.start, tickDate <= window.end else {
                continue
            }
            ticks.append(HourTick(
                date: tickDate,
                hour: hourOffset,
                x: xPosition(tickDate)
            ))
        }
        return ticks
    }

    private static func selectCaption(
        from events: [PlannerEvent],
        now: Date
    ) -> (Caption, PlannerEvent?) {
        if let active = events
            .filter({ $0.start <= now && now < $0.end })
            .min(by: { lhs, rhs in
                if lhs.end != rhs.end { return lhs.end < rhs.end }
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                if lhs.title != rhs.title { return lhs.title < rhs.title }
                return lhs.id < rhs.id
            }) {
            return (.inProgress(title: active.title, left: active.end.timeIntervalSince(now)), active)
        }

        if let next = events
            .filter({ $0.start > now })
            .min(by: { lhs, rhs in
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                if lhs.end != rhs.end { return lhs.end < rhs.end }
                if lhs.title != rhs.title { return lhs.title < rhs.title }
                return lhs.id < rhs.id
            }) {
            return (.upNext(title: next.title, in: next.start.timeIntervalSince(now)), next)
        }

        return (.nothingElse, nil)
    }

    private static func buildAccessibilitySummary(
        startLabel: String,
        endLabel: String,
        nowTime: String?,
        timedEventCount: Int,
        reminderCount: Int,
        caption: Caption,
        nextEvent: PlannerEvent?
    ) -> String {
        var parts: [String] = [
            String(localized: "Timeline \(startLabel) to \(endLabel).")
        ]
        if let nowTime {
            parts.append(String(localized: "Now \(nowTime)."))
        }
        if timedEventCount > 0 {
            parts.append(String(localized: "^[\(timedEventCount) event](inflect: true) today."))
        }
        if reminderCount > 0 {
            parts.append(String(localized: "^[\(reminderCount) timed reminder](inflect: true)."))
        }
        switch caption {
        case .inProgress(let title, let left):
            parts.append(String(localized: "Now: \(title), \(formattedDuration(left)) left."))
        case .upNext(let title, _):
            if let nextEvent {
                let timeText = nextEvent.start.formatted(date: .omitted, time: .shortened)
                parts.append(String(localized: "Next: \(title) at \(timeText)."))
            } else {
                parts.append(String(localized: "Next: \(title)."))
            }
        case .nothingElse:
            if timedEventCount > 0 {
                parts.append(String(localized: "Nothing else today."))
            }
        }
        return parts.joined(separator: " ")
    }
}
