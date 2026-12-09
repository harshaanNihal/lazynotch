import SwiftUI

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

    static let defaultStartHour = 8
    static let defaultEndHour = 20
    /// How close the next event must be before the track between now and it is drawn.
    static let closingGapLead: TimeInterval = 15 * 60

    let window: Window
    let eventSpans: [EventSpan]
    let reminderTicks: [ReminderTick]
    let hourTicks: [HourTick]
    let nowX: CGFloat?
    /// From the now marker to the next event's start, once that event is within `closingGapLead`.
    let closingGap: ClosedRange<CGFloat>?
    let caption: Caption
    let timedEventCount: Int
    let accessibilitySummary: String

    var isEmpty: Bool {
        eventSpans.isEmpty && reminderTicks.isEmpty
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
            guard duration > 0, safeWidth > 0 else { return 0 }
            let fraction = date.timeIntervalSince(window.start) / duration
            return CGFloat(min(max(fraction, 0), 1)) * safeWidth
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

        let closingGap: ClosedRange<CGFloat>? = nowX.flatMap { nowX in
            guard let next = eventSpans.filter({ $0.event.start > now }).min(by: { $0.event.start < $1.event.start }),
                  next.event.start.timeIntervalSince(now) <= closingGapLead,
                  next.xRange.lowerBound > nowX
            else { return nil }
            return nowX...next.xRange.lowerBound
        }

        let (caption, nextEvent) = selectCaption(from: todayEvents.map(\.event), now: now)
        let summary = buildAccessibilitySummary(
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
            closingGap: closingGap,
            caption: caption,
            timedEventCount: todayEvents.count,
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
        timedEventCount: Int,
        reminderCount: Int,
        caption: Caption,
        nextEvent: PlannerEvent?
    ) -> String {
        var parts: [String] = []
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

struct DayStripView: View {
    let events: [PlannerEvent]
    let reminders: [PlannerTask]
    let now: Date
    let onSelectEvent: (PlannerEvent) -> Void

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the pointer sits along the strip, 0...1, while it hovers.
    @State private var scrubFraction: Double?

    var body: some View {
        let baseLayout = DayStripLayout.make(
            events: events,
            reminders: reminders,
            now: now,
            width: 0
        )

        VStack(alignment: .leading, spacing: 6 * panelScale) {
            GeometryReader { geometry in
                let width = geometry.size.width
                let layout = DayStripLayout.make(
                    events: events,
                    reminders: reminders,
                    now: now,
                    width: width
                )
                VStack(alignment: .leading, spacing: 1 * panelScale) {
                    trackLayer(layout: layout, width: width)
                    hourLabelsLayer(ticks: layout.hourTicks, width: width)
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location) where width > 0:
                        scrubFraction = min(max(location.x / width, 0), 1)
                    default:
                        scrubFraction = nil
                    }
                }
            }
            .frame(height: 21 * panelScale)

            Text(verbatim: scrubFraction.map { scrubCaption(baseLayout, fraction: $0) } ?? baseLayout.captionText)
                .panelFont(size: 11, weight: .semibold, transform: { $0.monospacedDigit() })
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 6)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: scrubFraction == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(baseLayout.accessibilitySummary)
    }

    /// "14:40 · Standup" under the pointer; the time alone between events.
    private func scrubCaption(_ layout: DayStripLayout, fraction: Double) -> String {
        let date = layout.date(atFraction: fraction)
        return [date.formatted(date: .omitted, time: .shortened), layout.eventTitle(at: date)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func trackLayer(layout: DayStripLayout, width: CGFloat) -> some View {
        let trackAreaHeight = 10 * panelScale
        let trackHeight = 2 * panelScale

        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: themedRadius(trackHeight / 2))
                .fill(NightPalette.slateDeep.opacity(0.5))
                .frame(width: width, height: trackHeight)

            ForEach(layout.hourTicks) { tick in
                let tickWidth = 1 * panelScale
                Capsule()
                    .fill(NightPalette.slate.opacity(0.45))
                    .frame(width: tickWidth, height: 4 * panelScale)
                    .offset(x: clampedX(tick.x, itemWidth: tickWidth, totalWidth: width))
            }

            if let gap = layout.closingGap {
                Capsule()
                    .fill(TerminalColors.secondaryText)
                    .frame(width: gap.upperBound - gap.lowerBound, height: trackHeight)
                    .offset(x: gap.lowerBound)
                    .allowsHitTesting(false)
            }

            ForEach(layout.eventSpans) { span in
                eventCapsule(span: span, totalWidth: width, trackAreaHeight: trackAreaHeight)
            }

            ForEach(layout.reminderTicks) { tick in
                let tickWidth = 1.5 * panelScale
                Capsule()
                    .fill(TerminalColors.secondaryText)
                    .frame(width: tickWidth, height: 7 * panelScale)
                    .offset(x: clampedX(tick.x, itemWidth: tickWidth, totalWidth: width))
                    .allowsHitTesting(false)
            }

            if let nowX = layout.nowX {
                let markerWidth = 1.5 * panelScale
                Capsule()
                    .fill(NightPalette.glowInk)
                    .frame(width: markerWidth, height: trackAreaHeight)
                    .offset(x: clampedX(nowX, itemWidth: markerWidth, totalWidth: width))
                    .allowsHitTesting(false)
            }

            if let scrubFraction {
                Rectangle()
                    .fill(TerminalColors.secondaryText)
                    .frame(width: 1, height: trackAreaHeight)
                    .offset(x: clampedX(width * scrubFraction, itemWidth: 1, totalWidth: width))
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: trackAreaHeight, alignment: .leading)
    }

    private func eventCapsule(
        span: DayStripLayout.EventSpan,
        totalWidth: CGFloat,
        trackAreaHeight: CGFloat
    ) -> some View {
        let minWidth = 4 * panelScale
        let rawWidth = span.xRange.upperBound - span.xRange.lowerBound
        let capsuleWidth = max(minWidth, rawWidth)
        let xOffset = min(span.xRange.lowerBound, max(0, totalWidth - capsuleWidth))

        let laneCount = max(1, span.laneCount)
        let laneGap = 1 * panelScale
        let capsuleHeight: CGFloat = if laneCount == 1 {
            6 * panelScale
        } else {
            max(2 * panelScale, (trackAreaHeight - laneGap * CGFloat(laneCount - 1)) / CGFloat(laneCount))
        }
        let totalLanesHeight = CGFloat(laneCount) * capsuleHeight + CGFloat(laneCount - 1) * laneGap
        let firstLaneCenterOffset = -totalLanesHeight / 2 + capsuleHeight / 2
        let yOffset = laneCount == 1
            ? 0
            : firstLaneCenterOffset + CGFloat(span.lane) * (capsuleHeight + laneGap)

        let isPast = span.event.end <= now
        let shape = RoundedRectangle(cornerRadius: themedRadius(capsuleHeight / 2))

        return Button {
            onSelectEvent(span.event)
        } label: {
            Group {
                if isPast {
                    shape.strokeBorder(NightPalette.slate, lineWidth: 1)
                } else {
                    shape.fill(NightPalette.slate)
                }
            }
            .frame(width: capsuleWidth, height: capsuleHeight)
            .contentShape(Rectangle().inset(by: -2))
        }
        .buttonStyle(.plain)
        .help(span.event.title)
        .offset(x: xOffset, y: yOffset)
    }

    private func hourLabelsLayer(ticks: [DayStripLayout.HourTick], width: CGFloat) -> some View {
        let edgeInset = 16 * panelScale
        return ZStack(alignment: .leading) {
            Color.clear
                .frame(width: width, height: 1)

            ForEach(ticks) { tick in
                Text(tick.date, format: .dateTime.hour())
                    .panelFont(size: 10, transform: { $0.monospacedDigit() })
                    .foregroundColor(TerminalColors.dimmedText)
                    .fixedSize()
                    .alignmentGuide(.leading) { dimensions in
                        if tick.x <= edgeInset {
                            return -tick.x
                        } else if width - tick.x <= edgeInset {
                            return dimensions.width - tick.x
                        } else {
                            return dimensions.width / 2 - tick.x
                        }
                    }
            }
        }
        .frame(width: width, height: 10 * panelScale, alignment: .leading)
    }

    private func clampedX(_ center: CGFloat, itemWidth: CGFloat, totalWidth: CGFloat) -> CGFloat {
        min(max(0, center - itemWidth / 2), max(0, totalWidth - itemWidth))
    }
}
