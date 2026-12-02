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
        HStack(spacing: 2) {
            ForEach(PlannerSection.allCases, id: \.self) { item in
                let isSelected = item == section
                Button(action: { section = item }) {
                    Text(item.title)
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.dimmedText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 22 * panelScale)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(isSelected ? TerminalColors.hoverBackground : .clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7).fill(TerminalColors.subtleBackground))
    }
}

// MARK: - Today

private struct PlannerTodayView: View {
    let store: PlannerStore
    @State private var newTaskTitle = ""
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                calendarSection
                remindersSection
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            PlannerSectionHeader(title: "Calendar")

            switch store.calendarAccess {
            case .granted:
                if store.events.isEmpty {
                    PlannerEmptyLabel(text: "No events today")
                } else {
                    let now = Date()
                    ForEach(store.events) { event in
                        PlannerEventRow(event: event, isPast: event.end < now) {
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

    private var remindersSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            PlannerSectionHeader(title: "Reminders") {
                if store.remindersAccess == .granted {
                    Button(action: store.openReminders) {
                        Image(systemName: "arrow.up.right")
                            .panelIcon(size: 10, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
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
                    let now = Date()
                    ForEach(store.tasks) { task in
                        PlannerTaskRow(task: task, now: now) {
                            store.toggleTask(id: task.id)
                        }
                    }
                }
                addTaskField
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
                .onSubmit(addTask)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
    }

    private func addTask() {
        store.addTask(title: newTaskTitle)
        newTaskTitle = ""
    }
}

private struct PlannerEventRow: View {
    let event: PlannerEvent
    let isPast: Bool
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle()
                    .fill(event.color)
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
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? TerminalColors.hoverBackground : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(String(localized: "Open in Calendar"))
        .onHover { isHovered = $0 }
    }
}

private struct PlannerTaskRow: View {
    static let checkboxWidth: CGFloat = 14

    let task: PlannerTask
    let now: Date
    let onToggle: () -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onToggle) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .panelIcon(size: 13)
                    .foregroundColor(task.isCompleted ? TerminalColors.green : TerminalColors.secondaryText)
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
                    .foregroundColor(task.isOverdue(at: now) ? TerminalColors.red.opacity(0.85) : TerminalColors.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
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
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(spacing: 12) {
            kindPicker

            if isIdle && timer.selectedKind == .focus {
                lengthPicker
            }

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = timer.remaining(at: context.date)
                VStack(spacing: 8) {
                    Text(Self.clockString(remaining))
                        .panelFont(size: 44, weight: .light, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.primaryText)

                    progressBar(fraction: 1 - remaining / timer.currentDuration)
                }
            }

            Text(statusLabel)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)

            controls

            Spacer(minLength: 0)

            Text("^[\(timer.completedFocusSessionsToday) focus session](inflect: true) today")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.dimmedText)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .onAppear(perform: timer.refreshCompletedCount)
    }

    private var isIdle: Bool { timer.phase == .idle }

    private var kindPicker: some View {
        HStack(spacing: 6) {
            kindChip(.focus, title: LocalizedStringKey("Focus · \(timer.focusMinutes)m"))
            kindChip(.rest, title: "Break · 5m")
        }
        .disabled(!isIdle)
        .opacity(isIdle ? 1 : 0.5)
    }

    private var lengthPicker: some View {
        HStack(spacing: 6) {
            ForEach(FocusTimer.allowedFocusMinutes, id: \.self) { minutes in
                lengthChip(minutes)
            }
        }
    }

    private func lengthChip(_ minutes: Int) -> some View {
        let isSelected = timer.focusMinutes == minutes
        return Button(action: { timer.focusMinutes = minutes }) {
            Text("\(minutes)m")
                .panelFont(size: 10, weight: .semibold)
                .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.dimmedText)
                .padding(.horizontal, 8)
                .frame(height: 20 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isSelected ? TerminalColors.hoverBackground : TerminalColors.subtleBackground)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "\(minutes) minutes"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func kindChip(_ kind: FocusKind, title: LocalizedStringKey) -> some View {
        let isSelected = timer.currentKind == kind
        return Button(action: { timer.selectedKind = kind }) {
            Text(title)
                .panelFont(size: 10, weight: .semibold)
                .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.dimmedText)
                .padding(.horizontal, 8)
                .frame(height: 20 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isSelected ? TerminalColors.hoverBackground : TerminalColors.subtleBackground)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func progressBar(fraction: Double) -> some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(TerminalColors.subtleBackground)
                Capsule()
                    .fill(timer.currentKind == .focus ? NightPalette.glow : TerminalColors.secondaryText)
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
                PanelPillButton(title: "Start", systemImage: "play.fill") {
                    timer.start(timer.selectedKind)
                }
            case .running:
                PanelPillButton(title: "Pause", systemImage: "pause.fill", action: timer.pause)
                PanelPillButton(title: "+5", systemImage: "plus") {
                    timer.extend(by: 5 * 60)
                }
                .accessibilityLabel(String(localized: "Add 5 minutes"))
                PanelPillButton(title: "Reset", systemImage: "arrow.counterclockwise", action: timer.reset)
            case .paused:
                PanelPillButton(title: "Resume", systemImage: "play.fill", action: timer.resume)
                PanelPillButton(title: "+5", systemImage: "plus") {
                    timer.extend(by: 5 * 60)
                }
                .accessibilityLabel(String(localized: "Add 5 minutes"))
                PanelPillButton(title: "Reset", systemImage: "arrow.counterclockwise", action: timer.reset)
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

    var body: some View {
        TextEditor(text: $notes.text)
            .scrollContentBackground(.hidden)
            .panelFont(size: 12, design: .monospaced)
            .foregroundColor(TerminalColors.primaryText)
            .padding(6)
            .overlay(alignment: .topLeading) {
                if notes.text.isEmpty {
                    Text("Jot something down")
                        .panelFont(size: 12, design: .monospaced)
                        .foregroundColor(TerminalColors.dimmedText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .allowsHitTesting(false)
                }
            }
            .background(RoundedRectangle(cornerRadius: 8).fill(TerminalColors.subtleBackground))
            .onDisappear(perform: notes.saveNow)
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
