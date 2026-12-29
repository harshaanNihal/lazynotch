import AppKit
import SwiftUI

struct PlannerTodayView: View {
    let store: PlannerStore
    @AppStorage("dayShowsMonth") private var showsMonth = false
    @State private var newTaskTitle = ""
    @State private var parsedDueHint: String?
    @State private var addedConfirmation: String?
    @State private var addFailure: String?
    @State private var confirmationTask: Task<Void, Never>?
    @State private var rolledCount: Int?
    @State private var rolledLeftRepeating = false
    @State private var undoDismissTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        TimelineView(.periodic(from: Self.minuteTimelineStart(), by: 60)) { context in
            if cardPage == nil {
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    scrollingBody(now: context.date)
                    // Pinned under the list so a long day never scrolls it out of view.
                    if store.remindersAccess == .granted { pinnedAddRow }
                }
            } else {
                cards(now: context.date)
            }
        }
    }

    private func cards(now: Date) -> some View {
        let timeline = timeline(now: now)
        return CardSplit {
            VStack(alignment: .leading, spacing: 12 * panelScale) {
                VStack(alignment: .leading, spacing: 4 * panelScale) {
                    DayCardHead(title: headline(now: now))
                    HStack(spacing: 8 * panelScale) {
                        Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                        Spacer(minLength: 0)
                        monthButton
                    }
                    calendarPermission
                }
                monthCalendar(now: now)
                dayOverview(timeline: timeline, now: now)
                eventList(timeline: timeline, now: now)
            }
        } side: {
            tasksSide(timeline: timeline, now: now)
        }
    }

    @ViewBuilder
    private func eventList(timeline: TodayTimeline, now: Date) -> some View {
        let isEvent: (TodayTimeline.TimedItem) -> Bool = { if case .event = $0 { true } else { false } }
        let before = timeline.timedBeforeNow.filter(isEvent)
        let after = timeline.timedAfterNow.filter(isEvent)
        let highlightedId = Self.highlightedEventID(events: store.events, now: now)
        if store.calendarAccess == .granted {
            VStack(alignment: .leading, spacing: 2 * panelScale) {
                if !before.isEmpty || !after.isEmpty {
                    ForEach(before) { timelineRow($0, now: now, highlightedEventID: highlightedId) }
                    NowDividerRow(now: now)
                    ForEach(after) { timelineRow($0, now: now, highlightedEventID: highlightedId) }
                }
                tomorrowSection(now: now)
            }
        }
    }

    private func tasksSide(timeline: TodayTimeline, now: Date) -> some View {
        let timed: [(task: PlannerTask, isPast: Bool)] = timeline.timedItems.compactMap {
            if case .reminder(let task, _, let isPast) = $0 { (task, isPast) } else { nil }
        }
        let rows = timed + timeline.anytimeTasks.map { ($0, $0.isCompleted) }
        let left = rows.count { !$0.task.isCompleted }
        return VStack(alignment: .leading, spacing: 4 * panelScale) {
            HStack(spacing: 6 * panelScale) {
                DaySideTitle(text: String(localized: "Tasks"))
                Spacer(minLength: 0)
                if store.remindersAccess == .granted {
                    if left > 0 {
                        Text("\(left) left")
                            .panelFont(size: 11) { $0.monospacedDigit() }
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                    openRemindersButton
                }
            }
            if store.remindersAccess == .granted {
                ForEach(rows, id: \.task.id) { row in
                    PlannerTaskRow(task: row.task, now: now, showsTimeColumn: false, isPast: row.isPast) {
                        store.toggleTask(id: row.task.id)
                    }
                }
                if rows.isEmpty { PlannerEmptyLabel(text: "Nothing due") }
                wrapUpRow
                pinnedAddRow
            } else {
                remindersPermission
            }
        }
    }

    private func timeline(now: Date) -> TodayTimeline {
        TodayTimeline.build(
            events: store.calendarAccess == .granted ? store.events : [],
            tasks: store.remindersAccess == .granted ? store.tasks : [],
            now: now
        )
    }

    @ViewBuilder
    private func dayOverview(timeline: TodayTimeline, now: Date) -> some View {
        if store.calendarAccess == .granted, !timeline.allDayEvents.isEmpty {
            allDayLine(events: timeline.allDayEvents)
        }
        if (store.calendarAccess == .granted || store.remindersAccess == .granted),
           DayStripLayout.hasTimedItems(events: store.events, reminders: store.tasks, now: now) {
            DayStripView(
                events: store.events,
                reminders: store.tasks,
                now: now,
                onSelectEvent: store.openInCalendar
            )
        }
    }

    private func scrollingBody(now: Date) -> some View {
        Group {
            let timeline = timeline(now: now)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12 * panelScale) {
                    masthead(now: now)
                    dayOverview(timeline: timeline, now: now)
                    todaySection(timeline: timeline, now: now)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // The bottom fade is 16 pt: scrolled to the end, the last rows (and the Anytime kicker) clear it.
            .contentMargins(.bottom, 16 * panelScale, for: .scrollContent)
            .panelScrollFade(scale: panelScale, bottomClearance: 16 * panelScale)
        }
    }

    @ViewBuilder
    private var pinnedAddRow: some View {
        addTaskField
        if let hint = toggleFailureHint ?? addFailure ?? parsedDueHint ?? addedConfirmation {
            Text(hint)
                .panelFont(size: 10, tabular: true)
                .foregroundColor(toggleFailureHint != nil || addFailure != nil ? TerminalColors.red : TerminalColors.secondaryText)
                .padding(.leading, (PlannerTaskRow.checkboxWidth + 8) * panelScale)
        }
    }

    private static func minuteTimelineStart() -> Date {
        let now = Date()
        return Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
    }

    /// The one thing that matters: what is next, or how to connect the calendar. The dateline sits in Day's top row.
    private func masthead(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            DayMasthead {
                PanelHeadline(headline(now: now))
                    .lineLimit(2)
            } trailing: {
                HStack(spacing: 10 * panelScale) {
                    monthButton
                    if store.remindersAccess == .granted {
                        openRemindersButton
                    }
                }
            }
            calendarPermission
            monthCalendar(now: now)
        }
    }

    @ViewBuilder
    private var monthButton: some View {
        if store.calendarAccess == .granted {
            PanelTextAction(title: showsMonth ? "Hide month" : "Month", icon: "calendar", role: .quiet, size: .small) { showsMonth.toggle() }
        }
    }

    @ViewBuilder
    private func monthCalendar(now: Date) -> some View {
        if showsMonth, store.calendarAccess == .granted { MonthCalendarView(store: store, now: now) }
    }

    private func headline(now: Date) -> String {
        switch store.calendarAccess {
        case .granted:
            Self.headlineText(DayHeadline.resolve(events: store.events, tomorrowEvents: store.tomorrowEvents, now: now))
        case .notDetermined, .denied:
            String(localized: "Connect your calendar to see what's next")
        }
    }

    @ViewBuilder
    private var calendarPermission: some View {
        switch store.calendarAccess {
        case .granted:
            EmptyView()
        case .notDetermined:
            PanelTextAction(title: "Allow Calendar", role: .alive) {
                Task { await store.requestCalendarAccess() }
            }
            .padding(.top, 4 * panelScale)
        case .denied:
            PlannerAccessDeniedView(
                message: "Turn on Calendar access in System Settings → Privacy & Security.",
                privacyAnchor: "Privacy_Calendars"
            )
            .padding(.top, 2 * panelScale)
        }
    }

    static func headlineText(_ headline: DayHeadline) -> String {
        switch headline {
        case .now(let title): String(localized: "\(title) is on now")
        case .upNext(let title, let minutes): String(localized: "\(title) in \(minutes) min")
        case .later(let title, let start): String(localized: "\(title) at \(start.formatted(date: .omitted, time: .shortened))")
        case .clear: String(localized: "Nothing scheduled")
        case .finished: String(localized: "Nothing more today")
        }
    }

    /// Trailing end of the dateline; its hit area is 24pt but takes no height from the line.
    private var openRemindersButton: some View {
        Button(action: store.openReminders) {
            Image(systemName: "arrow.up.right")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.dimmedText)
                .frame(width: 24 * panelScale, height: 24 * panelScale, alignment: .trailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.vertical, -7 * panelScale)
        .help(String(localized: "Open Reminders"))
        .accessibilityLabel(String(localized: "Open Reminders"))
    }

    private func allDayLine(events: [PlannerEvent]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
            Text("All day")
                .panelKicker()
                .layoutPriority(1)
            // A scroll view reports no text baseline, so a hidden line of the links' own font carries it and the
            // scroll view fills it as an overlay: the kicker meets the links' real baseline in every theme font.
            Text(verbatim: "Ag")
                .panelFont(size: 11, weight: .medium)
                .hidden()
                .accessibilityHidden(true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6 * panelScale) {
                            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                                if index > 0 {
                                    Text("·")
                                        .panelFont(size: 11)
                                        .foregroundColor(TerminalColors.dimmedText)
                                        .accessibilityHidden(true)
                                }
                                AllDayEventLink(event: event) {
                                    store.openInCalendar(event)
                                }
                            }
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
        }
    }

    /// The headline already says "Nothing scheduled" or "Nothing more today", so the list doesn't repeat it.
    private func headlineAlreadySaysEmpty(now: Date) -> Bool {
        guard store.calendarAccess == .granted else { return false }
        switch DayHeadline.resolve(events: store.events, tomorrowEvents: store.tomorrowEvents, now: now) {
        case .clear, .finished: return true
        case .now, .upNext, .later: return false
        }
    }

    private var toggleFailureHint: String? {
        store.toggleFailed ? String(localized: "Couldn't update that task. Check Reminders and try again.") : nil
    }

    private func todaySection(timeline: TodayTimeline, now: Date) -> some View {
        let highlightedId = Self.highlightedEventID(events: store.events, now: now)
        return VStack(alignment: .leading, spacing: 2 * panelScale) {
            if !timeline.timedItems.isEmpty {
                ForEach(timeline.timedBeforeNow) { item in
                    timelineRow(item, now: now, highlightedEventID: highlightedId)
                }
                NowDividerRow(now: now)
                ForEach(timeline.timedAfterNow) { item in
                    timelineRow(item, now: now, highlightedEventID: highlightedId)
                }
            }

            if !timeline.anytimeTasks.isEmpty {
                Text("Anytime")
                    .panelKicker()
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, timeline.timedItems.isEmpty ? 2 * panelScale : 6 * panelScale)
                    .padding(.bottom, 2 * panelScale)
                ForEach(timeline.anytimeTasks) { task in
                    PlannerTaskRow(task: task, now: now, showsTimeColumn: false, isPast: task.isCompleted) {
                        store.toggleTask(id: task.id)
                    }
                }
            }

            if store.remindersAccess == .granted {
                if timeline.timedItems.isEmpty && timeline.anytimeTasks.isEmpty && !headlineAlreadySaysEmpty(now: now) {
                    PlannerEmptyLabel(text: "Nothing due")
                }
                wrapUpRow
            } else {
                remindersPermission
            }

            if store.calendarAccess == .granted {
                tomorrowSection(now: now)
            }
        }
    }

    @ViewBuilder
    private var remindersPermission: some View {
        switch store.remindersAccess {
        case .granted:
            EmptyView()
        case .notDetermined:
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                Text("Show your reminders as today's tasks.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                PanelTextAction(title: "Allow Reminders") {
                    Task { await store.requestRemindersAccess() }
                }
            }
        case .denied:
            PlannerAccessDeniedView(
                message: "Turn on Reminders access in System Settings → Privacy & Security.",
                privacyAnchor: "Privacy_Reminders"
            )
        }
    }

    @ViewBuilder
    private func tomorrowSection(now: Date) -> some View {
        let agenda = TomorrowAgenda.build(events: store.tomorrowEvents, now: now)
        if !agenda.isEmpty, let start = TomorrowAgenda.tomorrowStart(now: now) {
            Text(verbatim: "\(String(localized: "Tomorrow")) · \(start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))")
                .panelKicker()
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8 * panelScale)
                .padding(.bottom, 2 * panelScale)
            if !agenda.allDay.isEmpty {
                allDayLine(events: agenda.allDay)
            }
            ForEach(agenda.timed) { event in
                PlannerEventRow(event: event, now: now, isPast: false, isHighlighted: false) {
                    store.openInCalendar(event)
                }
            }
        }
    }

    @ViewBuilder
    private func timelineRow(_ item: TodayTimeline.TimedItem, now: Date, highlightedEventID: String?) -> some View {
        switch item {
        case .event(let event, let isPast):
            PlannerEventRow(
                event: event,
                now: now,
                isPast: isPast,
                isHighlighted: event.id == highlightedEventID
            ) {
                store.openInCalendar(event)
            }
        case .reminder(let task, _, let isPast):
            PlannerTaskRow(task: task, now: now, showsTimeColumn: true, isPast: isPast) {
                store.toggleTask(id: task.id)
            }
        }
    }

    private static func highlightedEventID(events: [PlannerEvent], now: Date) -> String? {
        let timed = events.filter { !$0.isEffectivelyAllDay(on: now) && $0.end > now }
        if let current = timed.filter({ $0.start <= now }).min(by: { $0.start < $1.start }) {
            return current.id
        }
        guard let next = timed.min(by: { $0.start < $1.start }),
              next.start.timeIntervalSince(now) <= DayHeadline.countdownLimit
        else { return nil }
        return next.id
    }

    private var addTaskField: some View {
        HStack(spacing: 8 * panelScale) {
            Image(systemName: "plus")
                .panelIcon(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .frame(width: PlannerTaskRow.checkboxWidth * panelScale)

            TextField("", text: $newTaskTitle)
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                // Drawn here rather than as the field's prompt, which AppKit paints in its own grey.
                .overlay(alignment: .leading) {
                    if newTaskTitle.isEmpty {
                        Text("Add a task")
                            .panelFont(size: 12)
                            .foregroundColor(TerminalColors.dimmedText)
                            .lineLimit(1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(String(localized: "Add a task"))
                .onSubmit(addTask)
                .onChange(of: newTaskTitle) { _, updated in
                    addFailure = nil
                    parsedDueHint = Self.duePreview(for: updated)
                }
        }
        .padding(.vertical, 4 * panelScale)
    }

    @ViewBuilder
    private var wrapUpRow: some View {
        if let count = rolledCount {
            UndoToast(text: rolledLeftRepeating ? "Moved \(count) to tomorrow. Repeating ones stay." : "Moved \(count) to tomorrow", textWeight: .regular, undoLabel: String(localized: "Undo move to tomorrow")) {
                undoDismissTask?.cancel()
                rolledCount = nil
                store.undoRoll()
            }
            .padding(.vertical, 4 * panelScale)
        } else if !PlannerStore.rollCandidates(store.tasks).isEmpty {
            // Wraps in the narrow side card.
            Button(action: wrapUp) {
                PanelTextActionLabel(
                    title: "Move unfinished to tomorrow", icon: "arrow.turn.down.right", role: .quiet, size: .small,
                    wraps: cardPage != nil, trailing: { EmptyView() }
                )
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(Text("Move unfinished to tomorrow"))
            .padding(.vertical, 4 * panelScale)
        }
    }

    private func addTask() {
        let input = newTaskTitle
        guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        guard let phrase = store.addTask(title: input) else {
            addFailure = String(localized: "Couldn't save the task. Check Reminders and try again.")
            AccessibilityNotification.Announcement(String(localized: "Couldn't save the task. Check Reminders and try again.")).post()
            return
        }
        addFailure = nil
        newTaskTitle = ""
        parsedDueHint = nil
        if let due = phrase.due,
           let date = Calendar.current.date(from: due),
           !Calendar.current.isDateInToday(date) {
            let added = String(localized: "Added for \(Self.formatDue(date, hasTime: phrase.hasTime))")
            addedConfirmation = added
            AccessibilityNotification.Announcement(added).post()
            confirmationTask?.cancel()
            confirmationTask = Task {
                try? await Task.sleep(for: .seconds(3))
                if !Task.isCancelled {
                    addedConfirmation = nil
                }
            }
        }
    }

    private func wrapUp() {
        let count: Int
        let leftRepeating = PlannerStore.hasRepeatingToStay(store.tasks)
        switch store.rollUnfinishedToTomorrow() {
        case .moved(let moved):
            addFailure = nil
            count = moved
        case .nothingToMove:
            addFailure = nil
            return
        case .failed:
            let message = String(localized: "Couldn't move your tasks to tomorrow. Try again.")
            addFailure = message
            AccessibilityNotification.Announcement(message).post()
            return
        }
        rolledCount = count
        rolledLeftRepeating = leftRepeating
        let moved = leftRepeating
            ? String(localized: "Moved \(count) to tomorrow. Repeating ones stay.")
            : String(localized: "Moved \(count) to tomorrow")
        AccessibilityNotification.Announcement(moved).post()
        undoDismissTask?.cancel()
        undoDismissTask = Task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled {
                rolledCount = nil
            }
        }
    }

    private static func duePreview(for text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let phrase = TaskPhrase.parse(trimmed)
        guard let due = phrase.due, let date = Calendar.current.date(from: due) else { return nil }
        return formatDue(date, hasTime: phrase.hasTime)
    }

    private static func formatDue(_ date: Date, hasTime: Bool) -> String {
        let calendar = Calendar.current
        let dayPart: String
        if calendar.isDateInToday(date) {
            dayPart = String(localized: "Today")
        } else if calendar.isDateInTomorrow(date) {
            dayPart = String(localized: "Tomorrow")
        } else {
            dayPart = date.formatted(.dateTime.month(.abbreviated).day())
        }
        guard hasTime else { return dayPart }
        return String(localized: "\(dayPart) \(date.formatted(date: .omitted, time: .shortened))")
    }
}

private struct AllDayEventLink: View {
    let event: PlannerEvent
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(event.title)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .underline(isHovered)
                .lineLimit(1)
                .widenHitArea(h: 2, v: 6)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(String(localized: "Open in Calendar"))
    }
}

private struct NowDividerRow: View {
    let now: Date
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 6 * panelScale) {
            Text("now")
                .panelFont(size: 10, weight: .semibold)
                .foregroundColor(NightPalette.glowInk)
            Text(now, format: .dateTime.hour().minute())
                .panelFont(size: 10, weight: .medium, tabular: true)
                .foregroundColor(NightPalette.glowInk)
            Rectangle()
                .fill(NightPalette.glowInk.opacity(0.35))
                .frame(height: 1)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 4 * panelScale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "now"))
        .accessibilityValue(now.formatted(date: .omitted, time: .shortened))
    }
}

private struct PlannerEventRow: View {
    let event: PlannerEvent
    let now: Date
    let isPast: Bool
    let isHighlighted: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    private var isInProgress: Bool {
        !event.isAllDay && event.start <= now && event.end > now
    }

    private var showJoin: Bool {
        event.joinURL != nil
            && !event.isAllDay
            && event.end > now
            && event.start <= now.addingTimeInterval(10 * 60)
    }

    private var accessibilityStatus: String? {
        if isInProgress { return String(localized: "happening now") }
        if isHighlighted { return String(localized: "up next") }
        return nil
    }

    var body: some View {
        HStack(spacing: 6 * panelScale) {
            Button(action: action) {
                HStack(spacing: 8 * panelScale) {
                    Circle()
                        .fill(event.color ?? TerminalColors.secondaryText)
                        .frame(width: 6 * panelScale, height: 6 * panelScale)
                        .frame(width: PlannerTaskRow.checkboxWidth * panelScale)
                        .accessibilityHidden(true)

                    Group {
                        if event.isAllDay {
                            Text("All day")
                        } else {
                            Text(event.start, format: .dateTime.hour().minute())
                        }
                    }
                    .panelFont(size: 11, tabular: true)
                    .foregroundColor(isPast ? TerminalColors.dimmedText : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .frame(width: 58 * panelScale, alignment: .leading)

                    HStack(spacing: 6 * panelScale) {
                        if isHighlighted {
                            Circle()
                                .fill(NightPalette.glowInk)
                                .frame(width: 5 * panelScale, height: 5 * panelScale)
                                .accessibilityHidden(true)
                        }

                        Text(event.title)
                            .panelFont(size: 12)
                            .foregroundColor(isPast ? TerminalColors.dimmedText : TerminalColors.primaryText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer(minLength: 0)
                }
                .frame(minHeight: 24 * panelScale)
                .padding(.horizontal, 10 * panelScale)
                .padding(.vertical, 2 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: themedRadius(6))
                        .fill(isHovered ? TerminalColors.hoverBackground : .clear)
                )
                // The hover pill reaches past the page inset; the text stays on it.
                .padding(.leading, -10 * panelScale)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .help(String(localized: "Open in Calendar"))
            .accessibilityValue(accessibilityStatus ?? "")
            .onHover { isHovered = $0 }

            if let joinURL = event.joinURL, showJoin {
                PanelTextAction(
                    title: "Join",
                    icon: "video.fill",
                    role: .normal,
                    size: .tiny,
                    accessibilityLabel: String(localized: "Join \(event.title)")
                ) {
                    NSWorkspace.shared.open(joinURL)
                }
            }
        }
    }
}

private struct PlannerTaskRow: View {
    static let checkboxWidth: CGFloat = 14

    let task: PlannerTask
    let now: Date
    let showsTimeColumn: Bool
    let isPast: Bool
    let onToggle: () -> Void
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        let motion = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let motionAllowed = motion != nil
        let overdue = !task.isCompleted && task.isOverdue(at: now)
        let dimmed = task.isCompleted || isPast

        HStack(spacing: 8 * panelScale) {
            Button(action: onToggle) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .panelIcon(size: 13)
                    .contentTransition(motionAllowed ? .symbolEffect(.replace) : .identity)
                    .symbolEffect(.bounce, value: motionAllowed ? task.isCompleted : false)
                    .foregroundColor(task.isCompleted ? NightPalette.glowInk : (dimmed ? TerminalColors.dimmedText : TerminalColors.secondaryText))
                    .frame(width: Self.checkboxWidth * panelScale, height: 24 * panelScale)
                    .widenHitArea(h: 5)
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(task.isCompleted
                ? String(localized: "Mark \(task.title) incomplete")
                : String(localized: "Mark \(task.title) complete"))
            .accessibilityValue(overdue ? String(localized: "overdue") : "")

            if showsTimeColumn, let due = task.due {
                Text(due, format: .dateTime.hour().minute())
                    .panelFont(size: 11, tabular: true)
                    .foregroundColor(dimmed ? TerminalColors.dimmedText : (overdue ? TerminalColors.primaryText : TerminalColors.secondaryText))
                    .lineLimit(1)
                    .frame(width: 58 * panelScale, alignment: .leading)
            }

            Text(task.title)
                .panelFont(size: 12)
                .strikethrough(task.isCompleted, color: TerminalColors.dimmedText)
                .foregroundColor(dimmed ? TerminalColors.dimmedText : TerminalColors.primaryText)
                // The side card is narrow, so a title there takes more lines.
                .lineLimit(cardPage == nil ? 1 : 3)
                .truncationMode(.tail)

            Spacer(minLength: 4 * panelScale)

            if let due = task.due, !task.isCompleted, !showsTimeColumn || !Calendar.current.isDate(due, inSameDayAs: now) {
                dueLabel(due)
                    .panelFont(size: 10, weight: overdue ? .semibold : .medium, tabular: true)
                    .foregroundColor(overdue ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2 * panelScale)
        .animation(motion, value: task.isCompleted)
    }

    private func dueLabel(_ due: Date) -> Text {
        if !Calendar.current.isDate(due, inSameDayAs: now) {
            return Text(due, format: .dateTime.month(.abbreviated).day())
        }
        return task.dueHasTime ? Text(due, format: .dateTime.hour().minute()) : Text("Today")
    }
}
