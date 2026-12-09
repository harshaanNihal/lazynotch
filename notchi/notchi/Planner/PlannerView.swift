import AppKit
import SwiftUI

struct PlannerView: View {
    @AppStorage(PlannerSection.storageKey) private var section: PlannerSection = .today
    @Environment(\.panelScale) private var panelScale

    private let store = PlannerStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionSwitcher

            Group {
                switch section {
                case .today:
                    PlannerTodayView(store: store)
                case .focus:
                    PlannerFocusView()
                case .notes:
                    PlannerNotesView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .task { await store.refresh() }
    }

    private var sectionSwitcher: some View {
        SegmentedChoice(
            options: PlannerSection.allCases,
            selection: $section,
            name: { $0.localizedTitle },
            expands: true
        )
    }
}

// MARK: - Today

private struct PlannerTodayView: View {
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

    private func calendarSection(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            PlannerSectionHeader(title: "Calendar")

            switch store.calendarAccess {
            case .granted:
                if store.events.isEmpty {
                    PlannerEmptyLabel(text: "No events today")
                } else {
                    ForEach(store.events) { event in
                        PlannerEventRow(event: event, now: now) {
                            store.openInCalendar(event)
                        }
                    }
                }
            case .notDetermined:
                PanelPillButton(title: "Allow Calendar", systemImage: "calendar") {
                    Task { await store.requestCalendarAccess() }
                }
                .padding(.horizontal, 6)
            case .denied:
                PlannerAccessDeniedView(
                    message: "Turn on Calendar access in System Settings → Privacy & Security.",
                    privacyAnchor: "Privacy_Calendars"
                )
            }
        }
    }

    private func remindersSection(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            PlannerSectionHeader(title: "Reminders") {
                if store.remindersAccess == .granted {
                    Button(action: store.openReminders) {
                        Image(systemName: "arrow.up.right")
                            .panelIcon(size: 10, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .frame(width: 20 * panelScale, height: 20 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(String(localized: "Open Reminders"))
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
                        .foregroundColor(TerminalColors.secondaryText)
                        .padding(.leading, 6 + PlannerTaskRow.checkboxWidth * panelScale + 8)
                        .padding(.trailing, 6)
                }
                wrapUpRow
            case .notDetermined:
                PanelPillButton(title: "Allow Reminders", systemImage: "checklist") {
                    Task { await store.requestRemindersAccess() }
                }
                .padding(.horizontal, 6)
            case .denied:
                PlannerAccessDeniedView(
                    message: "Turn on Reminders access in System Settings → Privacy & Security.",
                    privacyAnchor: "Privacy_Reminders"
                )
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
            HStack(spacing: 8) {
                Text("Moved \(count) to tomorrow")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                Button("Undo") {
                    undoDismissTask?.cancel()
                    rolledCount = nil
                    store.undoRoll()
                }
                .buttonStyle(.plain)
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .accessibilityLabel(String(localized: "Undo move to tomorrow"))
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
                .contentShape(Rectangle())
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
            return
        }
        newTaskTitle = ""
        parsedDueHint = nil
        if let due = phrase.due,
           let date = Calendar.current.date(from: due),
           !Calendar.current.isDateInToday(date) {
            addedConfirmation = String(localized: "Added for \(Self.formatDue(date, hasTime: phrase.hasTime))")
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

                    Text(event.title)
                        .panelFont(size: 12)
                        .foregroundColor(isPast ? TerminalColors.secondaryText : TerminalColors.primaryText)
                        .lineLimit(1)
                        .truncationMode(.tail)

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
                let joinShape = RoundedRectangle(cornerRadius: themedRadius(10 * panelScale))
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
                    .padding(.horizontal, 8)
                    .frame(height: 20 * panelScale)
                    .background(joinShape.fill(TerminalColors.hoverBackground))
                    .contentShape(joinShape)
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
                    .frame(width: Self.checkboxWidth * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? String(localized: "Mark incomplete") : String(localized: "Mark complete"))

            Text(task.title)
                .panelFont(size: 12)
                .strikethrough(task.isCompleted, color: TerminalColors.dimmedText)
                .foregroundColor(task.isCompleted ? TerminalColors.dimmedText : TerminalColors.primaryText)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer(minLength: 4)

            if let due = task.due, !task.isCompleted {
                dueLabel(due)
                    .panelFont(size: 10, weight: .medium, transform: { $0.monospacedDigit() })
                    .foregroundColor(task.isOverdue(at: now) ? TerminalColors.red : TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .animation(motion, value: task.isCompleted)
    }

    private func dueLabel(_ due: Date) -> Text {
        if !Calendar.current.isDate(due, inSameDayAs: now) {
            return Text(due, format: .dateTime.month(.abbreviated).day())
        }
        return task.dueHasTime ? Text(due, format: .dateTime.hour().minute()) : Text("Today")
    }
}

// MARK: - Focus

private struct PlannerFocusView: View {
    private let timer = FocusTimer.shared
    private let quiet = QuietFocus.shared
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var wakeCount = 0
    @State private var resetUndoVisible = false
    @State private var resetUndoTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 12) {
            kindPicker

            lengthPicker
                .opacity(isIdle && timer.selectedKind == .focus ? 1 : 0)
                .disabled(!(isIdle && timer.selectedKind == .focus))
                .accessibilityHidden(!(isIdle && timer.selectedKind == .focus))

            TimelineView(.animation(minimumInterval: 1, paused: !isRunning)) { context in
                let remaining = timer.remaining(at: context.date)
                VStack(spacing: 8) {
                    creature(remaining: remaining)

                    Text(Self.clockString(remaining))
                        .panelFont(size: 15, weight: .semibold, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.secondaryText)
                        .accessibilityLabel(String(localized: "Time remaining"))
                        .accessibilityAddTraits(.updatesFrequently)

                    progressBar(fraction: 1 - remaining / timer.currentDuration)
                        .accessibilityHidden(true)
                        .overlay(alignment: .bottomLeading) { finishesOnBar }
                }
            }

            if resetUndoVisible && isIdle {
                HStack(spacing: 8) {
                    Text("Focus reset")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.secondaryText)
                    Button("Undo") {
                        resetUndoTask?.cancel()
                        resetUndoVisible = false
                        timer.undoReset()
                    }
                    .buttonStyle(.plain)
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .accessibilityLabel(String(localized: "Undo reset"))
                }
            } else {
                Text(statusLabel)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
            }

            controls

            Spacer(minLength: 0)

            if timer.completedFocusSessionsToday > 0 {
                Text("^[\(timer.completedFocusSessionsToday) focus session](inflect: true) today")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .onAppear(perform: timer.refreshCompletedCount)
    }

    private var isIdle: Bool { timer.phase == .idle }

    private var motionStyle: MotionStyle { ThemeStore.shared.resolved.motion }

    /// The run's creature: its glow drains as the run goes, it dozes off in the last minute and pops awake when Focus ends.
    private func creature(remaining: TimeInterval) -> some View {
        let stepped = reduceMotion || motionStyle == .still
        let level = isIdle ? 1 : FocusCreature.glowLevel(
            elapsed: timer.currentDuration - remaining, duration: timer.currentDuration, stepped: stepped
        )
        let mood = FocusCreature.mood(phase: timer.phase, remaining: remaining)
        return GlowPet(mood: mood, size: 44 * panelScale, pack: timer.currentKind == .focus ? Self.dozingPack : nil, revealRank: 0)
            .environment(\.glowReveal, FocusCreature.revealProgress(forGlow: level))
            // It breathes only while the run goes; a waiting or paused timer holds it still.
            .environment(\.isAnimationPaused, isAnimationPaused || !isRunning)
            .keyframeAnimator(initialValue: 1.0, trigger: wakeCount) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                MoveKeyframe(1.28)
                CubicKeyframe(1, duration: 0.45)
            }
            .onChange(of: timer.lastFocusCompletedAt) { _, completedAt in
                guard completedAt != nil, Motion.pop(motionStyle, reduceMotion: reduceMotion) != nil else { return }
                wakeCount += 1
            }
            .accessibilityHidden(true)
    }

    /// The live theme with the resting colour set to the alive one, so the creature keeps its lime as its eyes close.
    private static var dozingPack: ThemePack {
        let theme = ThemeStore.shared.resolved
        var palette = theme.palette
        palette.inkDim = palette.aliveFill
        return ThemePack(
            id: theme.packId, displayName: "", palette: palette, typography: theme.typography, avatar: theme.avatar,
            corners: theme.corners, motion: theme.motion, voice: theme.voice, glow: theme.glow, colorScheme: theme.colorScheme
        )
    }

    /// Agents that finished during this run, resting on the bar where the run stood when each finished.
    @ViewBuilder
    private var finishesOnBar: some View {
        // The container stays for the whole run, so even the first finish plays its drop.
        if timer.currentKind == .focus, !isIdle {
            let size = 10 * panelScale
            let barWidth = 180 * panelScale
            ZStack(alignment: .bottomLeading) {
                ForEach(quiet.held) { finish in
                    GlowPet(mood: .idle, size: size, label: finish.name)
                        .offset(x: barWidth * finish.barFraction(runDuration: timer.currentDuration) - size * 0.65, y: size * 0.17 - 3 * panelScale)
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
            .frame(width: barWidth, alignment: .bottomLeading)
            .animation(Motion.pop(motionStyle, reduceMotion: reduceMotion), value: quiet.held.map(\.id))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "\(quiet.held.count) agents finished during Focus"))
            .accessibilityValue(quiet.held.map { finish in
                String(localized: "\(finish.name) finished at \(finish.finishedAt.formatted(date: .omitted, time: .shortened))")
            }.joined(separator: ", "))
            .accessibilityHidden(quiet.held.isEmpty)
        }
    }

    private var isRunning: Bool {
        if case .running = timer.phase { true } else { false }
    }

    private func resetTimer() {
        timer.reset()
        resetUndoVisible = true
        resetUndoTask?.cancel()
        resetUndoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { resetUndoVisible = false }
        }
    }

    private var kindPicker: some View {
        SegmentedChoice(
            options: [FocusKind.focus, .rest],
            selection: Binding(get: { timer.currentKind }, set: { timer.selectedKind = $0 }),
            name: { kind in
                switch kind {
                case .focus:
                    let minutes = isIdle || timer.currentKind != .focus ? timer.focusMinutes : Int((timer.currentDuration / 60).rounded())
                    return String(localized: "Focus · \(minutes)m")
                case .rest: return String(localized: "Break · 5m")
                }
            },
            compact: true
        )
        .disabled(!isIdle)
        .opacity(isIdle ? 1 : 0.5)
    }

    private var lengthPicker: some View {
        SegmentedChoice(
            options: FocusTimer.allowedFocusMinutes,
            selection: Binding(get: { timer.focusMinutes }, set: { timer.focusMinutes = $0 }),
            name: { String(localized: "\($0)m") },
            compact: true
        )
    }

    private func progressBar(fraction: Double) -> some View {
        let barShape = RoundedRectangle(cornerRadius: themedRadius(1.5 * panelScale))
        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                barShape.fill(TerminalColors.subtleBackground)
                barShape
                    .fill(timer.currentKind == .focus ? NightPalette.glowInk : TerminalColors.secondaryText)
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(width: 180 * panelScale, height: 3 * panelScale)
    }

    private var statusLabel: LocalizedStringKey {
        switch timer.phase {
        case .idle: timer.selectedKind == .focus ? "Ready to focus" : "Ready for a break"
        case .running(let kind, _): kind == .focus ? "Focusing" : "On a break"
        case .paused: "Paused"
        }
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 8) {
            switch timer.phase {
            case .idle:
                PanelPillButton(title: "Start", systemImage: "play.fill", isPrimary: true) {
                    resetUndoVisible = false
                    timer.start(timer.selectedKind)
                }
            case .running:
                PanelPillButton(title: "Pause", systemImage: "pause.fill", action: timer.pause)
                PanelPillButton(title: "+5", systemImage: "plus") {
                    timer.extend(by: 5 * 60)
                }
                .accessibilityLabel(String(localized: "Add 5 minutes"))
                PanelPillButton(title: "Reset", systemImage: "arrow.counterclockwise", action: resetTimer)
            case .paused:
                PanelPillButton(title: "Resume", systemImage: "play.fill", action: timer.resume)
                PanelPillButton(title: "+5", systemImage: "plus") {
                    timer.extend(by: 5 * 60)
                }
                .accessibilityLabel(String(localized: "Add 5 minutes"))
                PanelPillButton(title: "Reset", systemImage: "arrow.counterclockwise", action: resetTimer)
            }
        }
    }

    private static func clockString(_ remaining: TimeInterval) -> String {
        let totalSeconds = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}

// MARK: - Notes

private struct PlannerNotesView: View {
    @Bindable private var notes = PlannerNotes.shared
    private let store = PlannerStore.shared
    @State private var failedHint: String?
    @Bindable private var dispatch = DispatchStore.shared
    /// The agent just started from a line here, so its launch line shows under the Notes.
    @State private var sentFromNotes = false
    @State private var ticks: [NotesTaskTick] = []
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let linked = PlannerNotes.linkedLines(in: notes.text, links: notes.taskLinks)
        let resolved = ThemeStore.shared.resolved
        NotesTextView(
            text: $notes.text,
            linkedLines: linked,
            doneIds: Set(store.linkedCompletion.filter(\.value).keys),
            font: resolved.typography.nsFont(size: 13 * PanelTypography.fontScale(panelScale: panelScale)),
            textColor: NSColor(TerminalColors.primaryText),
            linkColor: NSColor(TerminalColors.secondaryText),
            accessibilityLabel: String(localized: "Notes"),
            onCommandReturn: convertLineToTask,
            onSendLine: sendLineToAgent,
            onOpenReminder: store.openReminder,
            onTicks: { ticks = $0 }
        )
            .padding(6)
            .overlay(alignment: .topLeading) {
                if notes.text.isEmpty {
                    Text(store.remindersAccess == .granted
                         ? "Jot something down. Press ⌘↩ to turn a line into a task."
                         : "Jot something down.")
                        .panelFont(size: 13)
                        .foregroundColor(TerminalColors.dimmedText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topLeading) { doneTicks }
            .overlay(alignment: .bottomLeading) {
                if sentFromNotes, let progress = dispatch.progress, dispatch.isSending {
                    LaunchLine(progress: progress)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                } else if sentFromNotes, dispatch.statusIsError, let status = dispatch.status {
                    Text(status)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                } else if let failedHint {
                    Text(failedHint)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .background(RoundedRectangle(cornerRadius: themedRadius(8)).fill(TerminalColors.subtleBackground))
            .onChange(of: notes.text) { _, _ in failedHint = nil }
            .onChange(of: linked.map(\.reminderId), initial: true) { _, ids in store.watchLinkedReminders(Set(ids)) }
            .onDisappear(perform: notes.saveNow)
    }

    /// A tick after each "→" line whose reminder is done; it pops in, or simply appears under Reduce Motion and Still.
    private var doneTicks: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(ticks) { tick in
                Image(systemName: "checkmark")
                    .panelIcon(size: 9, weight: .bold)
                    .foregroundColor(NightPalette.glowInk)
                    .frame(width: 12 * panelScale, height: 12 * panelScale)
                    .offset(x: tick.point.x + 3 * panelScale, y: tick.point.y - 6 * panelScale)
                    .transition(.scale(scale: 0.3).combined(with: .opacity))
                    .accessibilityLabel(String(localized: "\(tick.title) is done in Reminders"))
            }
        }
        .padding(6)
        .clipped()
        .allowsHitTesting(false)
        .animation(Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: ticks.map(\.id))
    }

    /// ⌘⇧↩: the line becomes a new Claude task, marked "⇢" as one undoable edit. The store announces how the launch ends.
    private func sendLineToAgent(caret offset: Int) -> NotesCommandReturn {
        let text = notes.text
        let caret = String.Index(utf16Offset: min(offset, text.utf16.count), in: text)
        guard let extraction = PlannerNotes.extractTaskFromLine(in: text, at: caret, marker: "⇢ ") else { return .ignored }
        if let reason = dispatch.startFromNotes(extraction.taskTitle) {
            failedHint = reason
            AccessibilityNotification.Announcement(reason).post()
            return .handled
        }
        sentFromNotes = true
        return .replaced(text: extraction.newText, caret: extraction.newCaret.utf16Offset(in: extraction.newText))
    }

    private func convertLineToTask(caret offset: Int) -> NotesCommandReturn {
        let text = notes.text
        let caret = String.Index(utf16Offset: min(offset, text.utf16.count), in: text)
        guard let extraction = PlannerNotes.extractTaskFromLine(in: text, at: caret) else {
            return .ignored
        }
        guard let added = store.addReminder(title: extraction.taskTitle) else {
            failedHint = store.remindersAccess == .granted
                ? String(localized: "Couldn't save the task. Check Reminders and try again.")
                : String(localized: "Allow Reminders in Day › Today to make tasks.")
            return .handled
        }
        notes.link(line: extraction.taskTitle, toReminder: added.id)
        return .replaced(text: extraction.newText, caret: extraction.newCaret.utf16Offset(in: extraction.newText))
    }
}

// MARK: - Shared pieces

private struct PlannerSectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: () -> Trailing

    init(title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            Text(title)
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
            Spacer()
            trailing()
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 2)
    }
}

private struct PlannerEmptyLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.dimmedText)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
    }
}

private struct PlannerAccessDeniedView: View {
    let message: LocalizedStringKey
    let privacyAnchor: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(message)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            PanelPillButton(title: "Open System Settings", systemImage: "gearshape") {
                guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(privacyAnchor)") else { return }
                NSWorkspace.shared.open(url)
            }
        }
        .padding(.horizontal, 6)
    }
}
