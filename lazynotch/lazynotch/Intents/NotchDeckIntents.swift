import AppIntents
import Foundation

nonisolated enum NotchDeckIntentError: Error, CustomLocalizedStringResourceConvertible {
    case remindersAccessRequired
    case emptyTaskTitle
    case taskNotSaved
    case dayOff

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .remindersAccessRequired:
            "Open lazyNotch → Day and allow Reminders."
        case .emptyTaskTitle:
            "Enter a task title."
        case .taskNotSaved:
            "Couldn't save the task. Check Reminders and try again."
        case .dayOff:
            "Day is off. Turn on Day in lazyNotch Extensions."
        }
    }
}

extension NotchDeckIntentError {
    static func requireDay(in defaults: UserDefaults = .standard) throws {
        guard ExtensionID.day.isOn(in: defaults) else { throw NotchDeckIntentError.dayOff }
    }
}

nonisolated struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Add task to lazyNotch"
    static let description = IntentDescription("Adds a reminder task through lazyNotch.")

    @Parameter(title: "Title")
    var title: String

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try NotchDeckIntentError.requireDay()
        guard PlannerStore.shared.remindersAccess == .granted else {
            throw NotchDeckIntentError.remindersAccessRequired
        }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NotchDeckIntentError.emptyTaskTitle
        }
        guard PlannerStore.shared.addTask(title: trimmed) != nil else {
            throw NotchDeckIntentError.taskNotSaved
        }
        return .result(dialog: "Added \"\(trimmed)\" to lazyNotch.")
    }
}

nonisolated struct StartFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Start focus in lazyNotch"
    static let description = IntentDescription("Starts the lazyNotch focus timer.")

    @Parameter(title: "Minutes")
    var minutes: Int?

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try NotchDeckIntentError.requireDay()
        let stored = UserDefaults.standard.integer(forKey: FocusTimer.focusLengthMinutesKey)
        let resolvedMinutes = IntentText.resolvedFocusMinutes(requested: minutes, storedDefault: stored)
        FocusTimer.shared.start(.focus, duration: TimeInterval(resolvedMinutes * 60))
        let unit = resolvedMinutes == 1 ? "minute" : "minutes"
        return .result(dialog: "Started focus for \(resolvedMinutes) \(unit).")
    }
}

nonisolated struct EndFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "End focus in lazyNotch"
    static let description = IntentDescription("Resets the lazyNotch focus timer.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        try NotchDeckIntentError.requireDay()
        FocusTimer.shared.reset()
        return .result(dialog: "Focus timer reset.")
    }
}

nonisolated struct TodaySummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "What's on today"
    static let description = IntentDescription("Summarizes today's upcoming events and open tasks in lazyNotch.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        try NotchDeckIntentError.requireDay()
        let store = PlannerStore.shared
        await store.reloadInBackground()
        let summary = IntentText.todaySummary(
            events: store.events,
            tasks: store.tasks,
            now: Date(),
            isQuiet: CallQuiet.shared.isQuiet
        )
        return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
    }
}

nonisolated struct AgentsNeedingYouIntent: AppIntent {
    static let title: LocalizedStringResource = "Which agents need me"
    static let description = IntentDescription("Lists active agents waiting on you in lazyNotch.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let store = SessionStore.shared
        let titles = IntentText.waitingAgentTitles(from: store.sortedSessions) {
            store.displaySessionLabel(for: $0)
        }
        let message = IntentText.agentsNeedingYou(titles: titles, isQuiet: CallQuiet.shared.isQuiet)
        return .result(value: message, dialog: IntentDialog(stringLiteral: message))
    }
}

nonisolated struct NotchDeckShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Add a task to \(.applicationName)"
            ],
            shortTitle: "Add Task",
            systemImageName: "checklist"
        )
        AppShortcut(
            intent: StartFocusIntent(),
            phrases: [
                "Start focus in \(.applicationName)"
            ],
            shortTitle: "Start Focus",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: EndFocusIntent(),
            phrases: [
                "End focus in \(.applicationName)"
            ],
            shortTitle: "End Focus",
            systemImageName: "stop.circle"
        )
        AppShortcut(
            intent: TodaySummaryIntent(),
            phrases: [
                "What's on today in \(.applicationName)"
            ],
            shortTitle: "What's on Today",
            systemImageName: "calendar"
        )
        AppShortcut(
            intent: AgentsNeedingYouIntent(),
            phrases: [
                "Which agents need me in \(.applicationName)"
            ],
            shortTitle: "Agents Needing You",
            systemImageName: "bell"
        )
    }
}
