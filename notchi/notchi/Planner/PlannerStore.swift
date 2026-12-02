import AppKit
import EventKit
import Observation
import os
import SwiftUI

private let logger = Logger(subsystem: "com.ruban.notchi", category: "PlannerStore")

nonisolated struct PlannerEvent: Identifiable, Equatable, Sendable {
    let id: String
    let calendarItemIdentifier: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let color: Color
}

nonisolated struct PlannerTask: Identifiable, Equatable, Sendable {
    /// The reminder's `calendarItemIdentifier`.
    let id: String
    let title: String
    let due: Date?
    let dueHasTime: Bool
    var isCompleted: Bool

    func isOverdue(at now: Date, calendar: Calendar = .current) -> Bool {
        guard let due else { return false }
        // A date-only reminder is due all day, so it's only overdue once that day has passed.
        return dueHasTime ? due < now : due < calendar.startOfDay(for: now)
    }
}

@MainActor
@Observable
final class PlannerStore {
    enum EventKitAccess {
        case notDetermined, granted, denied

        init(_ status: EKAuthorizationStatus) {
            switch status {
            case .fullAccess: self = .granted
            case .notDetermined: self = .notDetermined
            default: self = .denied
            }
        }
    }

    static let shared = PlannerStore()

    nonisolated static let maxTasks = 50

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    private(set) var calendarAccess: EventKitAccess
    private(set) var remindersAccess: EventKitAccess
    private(set) var events: [PlannerEvent] = []
    private(set) var tasks: [PlannerTask] = []

    private let eventStore = EKEventStore()
    // Completed reminders drop out of the incomplete-reminders fetch; these keep them on screen,
    // struck through, until the next explicit refresh.
    private var completedTasks: [String: PlannerTask] = [:]
    private var changeObserver: NSObjectProtocol?

    private init() {
        calendarAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .event))
        remindersAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .reminder))
        changeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.scheduleReload()
            }
        }
    }

    func requestCalendarAccess() async {
        do {
            _ = try await eventStore.requestFullAccessToEvents()
        } catch {
            logger.error("Calendar access request failed: \(error.localizedDescription, privacy: .public)")
        }
        await reload()
    }

    func requestRemindersAccess() async {
        do {
            _ = try await eventStore.requestFullAccessToReminders()
        } catch {
            logger.error("Reminders access request failed: \(error.localizedDescription, privacy: .public)")
        }
        await reload()
    }

    func refresh() async {
        completedTasks = [:]
        await reload()
    }

    /// Re-reads events and tasks without clearing tasks just ticked off (for the closed-notch ear).
    func reloadInBackground() async {
        await reload()
    }

    func addTask(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, remindersAccess == .granted else { return }
        guard let calendar = eventStore.defaultCalendarForNewReminders() else {
            logger.error("No default Reminders list to add a task to")
            return
        }
        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = trimmed
        reminder.calendar = calendar
        do {
            try eventStore.save(reminder, commit: true)
        } catch {
            logger.error("Failed to save reminder: \(error.localizedDescription, privacy: .public)")
            return
        }
        scheduleReload()
    }

    func toggleTask(id: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }),
              let reminder = eventStore.calendarItem(withIdentifier: id) as? EKReminder
        else { return }
        let completing = !tasks[index].isCompleted
        reminder.isCompleted = completing
        do {
            try eventStore.save(reminder, commit: true)
        } catch {
            logger.error("Failed to update reminder: \(error.localizedDescription, privacy: .public)")
            return
        }
        tasks[index].isCompleted = completing
        if completing {
            completedTasks[id] = tasks[index]
        } else {
            completedTasks[id] = nil
        }
    }

    func openInCalendar(_ event: PlannerEvent) {
        let encoded = event.calendarItemIdentifier
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? event.calendarItemIdentifier
        if let url = URL(string: "ical://ekevent/\(encoded)?method=show&options=more"),
           NSWorkspace.shared.open(url) {
            return
        }
        openApplication(bundleIdentifier: "com.apple.iCal")
    }

    func openReminders() {
        openApplication(bundleIdentifier: "com.apple.reminders")
    }

    private func openApplication(bundleIdentifier: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            logger.error("No application found for \(bundleIdentifier, privacy: .public)")
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    private func scheduleReload() {
        Task { await reload() }
    }

    private func reload() async {
        calendarAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .event))
        remindersAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .reminder))

        let now = Date()
        events = calendarAccess == .granted ? fetchTodayEvents(now: now) : []

        guard remindersAccess == .granted else {
            tasks = []
            return
        }
        let reminders = await withCheckedContinuation { continuation in
            Self.fetchIncompleteReminders(in: eventStore) { continuation.resume(returning: $0) }
        }
        tasks = Self.todayTasks(from: reminders, keeping: Array(completedTasks.values), now: now)
    }

    private func fetchTodayEvents(now: Date) -> [PlannerEvent] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = eventStore.events(matching: predicate)
            .map { event in
                let identifier = event.calendarItemIdentifier
                return PlannerEvent(
                    // Recurring occurrences share an identifier, so the start date keeps them distinct.
                    id: "\(identifier)-\(event.startDate.timeIntervalSinceReferenceDate)",
                    calendarItemIdentifier: identifier,
                    title: event.title ?? "",
                    start: event.startDate,
                    end: event.endDate,
                    isAllDay: event.isAllDay,
                    color: event.calendar.map { Color(cgColor: $0.cgColor) } ?? TerminalColors.secondaryText
                )
            }
        return Self.mergingDuplicates(events)
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return lhs.isAllDay }
                return lhs.start < rhs.start
            }
    }

    /// The same meeting shows once per calendar it's on; keeps the first copy, and so its calendar's colour.
    nonisolated static func mergingDuplicates(_ events: [PlannerEvent]) -> [PlannerEvent] {
        struct Key: Hashable {
            let title: String
            let start: Date
            let end: Date
        }
        var seen = Set<Key>()
        return events.filter { seen.insert(Key(title: $0.title, start: $0.start, end: $0.end)).inserted }
    }

    // EventKit calls back on a background queue, so only Sendable values leave it.
    private nonisolated static func fetchIncompleteReminders(
        in store: EKEventStore,
        completion: @escaping @Sendable ([PlannerTask]) -> Void
    ) {
        // An undated predicate, since a dated one would drop reminders that have no due date.
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        store.fetchReminders(matching: predicate) { reminders in
            let calendar = Calendar.current
            let tasks = (reminders ?? []).map { reminder in
                let components = reminder.dueDateComponents
                return PlannerTask(
                    id: reminder.calendarItemIdentifier,
                    title: reminder.title ?? "",
                    due: components.flatMap { calendar.date(from: $0) },
                    dueHasTime: components?.hour != nil,
                    isCompleted: false
                )
            }
            completion(tasks)
        }
    }

    nonisolated static func todayTasks(
        from incomplete: [PlannerTask],
        keeping completed: [PlannerTask],
        now: Date,
        calendar: Calendar = .current
    ) -> [PlannerTask] {
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now
        let completedIds = Set(completed.map(\.id))
        let dueSoon = incomplete.filter { task in
            guard !completedIds.contains(task.id) else { return false }
            guard let due = task.due else { return true }
            return due < startOfTomorrow
        }
        return (dueSoon + completed)
            .sorted { lhs, rhs in
                switch (lhs.due, rhs.due) {
                case let (l?, r?): l < r
                case (_?, nil): true
                case (nil, _?): false
                case (nil, nil): lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                }
            }
            .prefix(maxTasks)
            .map { $0 }
    }
}
