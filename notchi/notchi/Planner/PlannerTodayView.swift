import AppKit
import SwiftUI

struct PlannerTodayView: View {
    let store: PlannerStore
    @State private var newTaskTitle = ""
    @State private var parsedDueHint: String?
    @State private var addedConfirmation: String?
    @State private var addFailure: String?
    @State private var confirmationTask: Task<Void, Never>?
    @State private var rolledCount: Int?
    @State private var undoDismissTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        TimelineView(.periodic(from: Self.minuteTimelineStart(), by: 60)) { context in
            let now = context.date
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    masthead(now: now)
                    if store.calendarAccess == .granted,
                       DayStripLayout.hasTimedItems(events: store.events, reminders: store.tasks, now: now) {
                        DayStripView(
                            events: store.events,
                            reminders: store.tasks,
                            now: now,
                            onSelectEvent: store.openInCalendar
                        )
                    }
                    calendarSection(now: now)
                    remindersSection(now: now)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private static func minuteTimelineStart() -> Date {
        let now = Date()
        return Calendar.current.dateInterval(of: .minute, for: now)?.start ?? now
    }

    /// The dateline and the one thing that matters: what is next, or how to connect the calendar.
    private func masthead(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(now, format: .dateTime.weekday(.wide).day().month(.wide))
                .panelKicker()
            switch store.calendarAccess {
            case .granted:
                PanelHeadline(Self.headlineText(DayHeadline.resolve(events: store.events, now: now)))
                    .lineLimit(2)
            case .notDetermined:
                PanelHeadline(String(localized: "Connect your calendar to see what's next."))
                PanelTextAction(title: "Allow Calendar") {
                    Task { await store.requestCalendarAccess() }
                }
                .padding(.top, 4)
            case .denied:
                PanelHeadline(String(localized: "Connect your calendar to see what's next."))
                PlannerAccessDeniedView(
                    message: "Turn on Calendar access in System Settings → Privacy & Security.",
                    privacyAnchor: "Privacy_Calendars"
                )
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 6)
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

    @ViewBuilder
    private func calendarSection(now: Date) -> some View {
        if store.calendarAccess == .granted, !store.events.isEmpty {
            let highlightedId = Self.highlightedEventID(events: store.events, now: now)
            VStack(alignment: .leading, spacing: 2) {
                PlannerSectionHeader(title: "Calendar")
                ForEach(store.events) { event in
                    PlannerEventRow(event: event, now: now, isHighlighted: event.id == highlightedId) {
                        store.openInCalendar(event)
                    }
                }
            }
        }
    }

    private static func highlightedEventID(events: [PlannerEvent], now: Date) -> String? {
        let timed = events.filter { !$0.isAllDay && $0.end > now }
        if let current = timed.filter({ $0.start <= now }).min(by: { $0.start < $1.start }) {
            return current.id
        }
        guard let next = timed.min(by: { $0.start < $1.start }),
              next.start.timeIntervalSince(now) <= DayHeadline.countdownLimit
        else { return nil }
        return next.id
    }

    private func remindersSection(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            PlannerSectionHeader(title: "Reminders") {
                if store.remindersAccess == .granted {
                    Button(action: store.openReminders) {
                        Image(systemName: "arrow.up.right")
                            .panelIcon(size: 10, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .frame(width: 20 * panelScale, height: 20 * panelScale, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Open Reminders"))
                }
            }

            switch store.remindersAccess {
            case .granted:
                if store.tasks.isEmpty {
                    PlannerEmptyLabel(text: "Nothing due")
                } else {
                    ForEach(store.tasks) { task in
                        PlannerTaskRow(task: task, now: now) {
                            store.toggleTask(id: task.id)
                        }
                    }
                }
                addTaskField
                if let hint = addFailure ?? parsedDueHint ?? addedConfirmation {
                    Text(hint)
                        .panelFont(size: 10)
                        .foregroundColor(addFailure != nil ? TerminalColors.red : TerminalColors.secondaryText)
                        .padding(.leading, 6 + PlannerTaskRow.checkboxWidth * panelScale + 8)
                        .padding(.trailing, 6)
                }
                wrapUpRow
            case .notDetermined:
                PanelTextAction(title: "Allow Reminders") {
                    Task { await store.requestRemindersAccess() }
                }
                .padding(.horizontal, 6)
            case .denied:
                PlannerAccessDeniedView(
                    message: "Turn on Reminders access in System Settings → Privacy & Security.",
                    privacyAnchor: "Privacy_Reminders"
                )
                .padding(.horizontal, 6)
            }
        }
    }

    private var addTaskField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .panelIcon(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .frame(width: PlannerTaskRow.checkboxWidth * panelScale)

            TextField("", text: $newTaskTitle, prompt: Text("Add a task").foregroundColor(TerminalColors.dimmedText))
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .accessibilityLabel(String(localized: "Add a task"))
                .onSubmit(addTask)
                .onChange(of: newTaskTitle) { _, updated in
                    addFailure = nil
                    parsedDueHint = Self.duePreview(for: updated)
                }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
    }

    @ViewBuilder
    private var wrapUpRow: some View {
        if let count = rolledCount {
            UndoToast(text: "Moved \(count) to tomorrow", textWeight: .regular, undoLabel: String(localized: "Undo move to tomorrow")) {
                undoDismissTask?.cancel()
                rolledCount = nil
                store.undoRoll()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
        } else if store.tasks.contains(where: { !$0.isCompleted && $0.due != nil }) {
            Button(action: wrapUp) {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.turn.down.right")
                        .panelIcon(size: 10)
                    Text("Move unfinished to tomorrow")
                        .panelFont(size: 11)
                }
                .foregroundColor(TerminalColors.secondaryText)
                .widenHitArea(h: 6, v: 5)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Move unfinished to tomorrow"))
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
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
        let count = store.rollUnfinishedToTomorrow()
        guard count > 0 else { return }
        rolledCount = count
        AccessibilityNotification.Announcement(String(localized: "Moved \(count) to tomorrow")).post()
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

private struct PlannerEventRow: View {
    let event: PlannerEvent
    let now: Date
    let isHighlighted: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    private var isPast: Bool { event.end < now }

    private var showJoin: Bool {
        event.joinURL != nil
            && !event.isAllDay
            && event.end > now
            && event.start <= now.addingTimeInterval(10 * 60)
    }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: action) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(event.color ?? TerminalColors.secondaryText)
                        .frame(width: 6 * panelScale, height: 6 * panelScale)

                    Group {
                        if event.isAllDay {
                            Text("All day")
                        } else {
                            Text(event.start, format: .dateTime.hour().minute())
                        }
                    }
                    .panelFont(size: 11, transform: { $0.monospacedDigit() })
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .frame(width: 58 * panelScale, alignment: .leading)

                    HStack(spacing: 6) {
                        if isHighlighted {
                            Circle()
                                .fill(NightPalette.glowInk)
                                .frame(width: 5 * panelScale, height: 5 * panelScale)
                                .accessibilityHidden(true)
                        }

                        Text(event.title)
                            .panelFont(size: 12)
                            .foregroundColor(isPast ? TerminalColors.secondaryText : TerminalColors.primaryText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: themedRadius(5))
                        .fill(isHovered ? TerminalColors.hoverBackground : .clear)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(String(localized: "Open in Calendar"))
            .onHover { isHovered = $0 }

            if let joinURL = event.joinURL, showJoin {
                Button {
                    NSWorkspace.shared.open(joinURL)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "video.fill")
                            .panelIcon(size: 9, weight: .semibold)
                        Text("Join")
                            .panelFont(size: 10, weight: .semibold)
                    }
                    .foregroundColor(TerminalColors.primaryText)
                    .frame(height: 20 * panelScale)
                    .widenHitArea(h: 6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Join \(event.title)"))
            }
        }
    }
}

private struct PlannerTaskRow: View {
    static let checkboxWidth: CGFloat = 14

    let task: PlannerTask
    let now: Date
    let onToggle: () -> Void
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let motion = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let motionAllowed = motion != nil

        HStack(spacing: 8) {
            Button(action: onToggle) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .panelIcon(size: 13)
                    .contentTransition(motionAllowed ? .symbolEffect(.replace) : .identity)
                    .symbolEffect(.bounce, value: motionAllowed ? task.isCompleted : false)
                    .foregroundColor(task.isCompleted ? NightPalette.glowInk : TerminalColors.secondaryText)
                    .frame(width: Self.checkboxWidth * panelScale, height: 22)
                    .widenHitArea(h: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted
                ? String(localized: "Mark \(task.title) incomplete")
                : String(localized: "Mark \(task.title) complete"))

            Text(task.title)
                .panelFont(size: 12)
                .strikethrough(task.isCompleted, color: TerminalColors.dimmedText)
                .foregroundColor(task.isCompleted ? TerminalColors.dimmedText : TerminalColors.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            if let due = task.due, !task.isCompleted {
                let overdue = task.isOverdue(at: now)
                dueLabel(due)
                    .panelFont(size: 10, weight: overdue ? .semibold : .medium, transform: { $0.monospacedDigit() })
                    .foregroundColor(overdue ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 1)
        .animation(motion, value: task.isCompleted)
    }

    private func dueLabel(_ due: Date) -> Text {
        if !Calendar.current.isDate(due, inSameDayAs: now) {
            return Text(due, format: .dateTime.month(.abbreviated).day())
        }
        return task.dueHasTime ? Text(due, format: .dateTime.hour().minute()) : Text("Today")
    }
}
