import AppKit
import EventKit
import Observation
import os
import SwiftUI

private let logger = Logger(subsystem: "com.lazynotch.app", category: "PlannerStore")

nonisolated struct PlannerEvent: Identifiable, Equatable, Sendable {
    let id: String
    let calendarItemIdentifier: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let color: Color?
    var joinURL: URL? = nil

    /// True when EventKit marks it all-day, or when a calendar encodes an all-day item as 00:00..24:00 or a 00:00 midnight marker.
    func isEffectivelyAllDay(on day: Date, calendar: Calendar = .current) -> Bool {
        if isAllDay { return true }
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(24 * 3600)
        return Self.isImplicitAllDay(start: start, end: end, dayStart: dayStart, dayEnd: dayEnd)
    }

    static func isImplicitAllDay(start: Date, end: Date, dayStart: Date, dayEnd: Date) -> Bool {
        if start <= dayStart && end >= dayEnd.addingTimeInterval(-60) {
            return true
        }
        return start == dayStart && end == dayStart
    }
}

nonisolated struct PlannerTask: Identifiable, Equatable, Sendable {
    /// The reminder's `calendarItemIdentifier`.
    let id: String
    let title: String
    let due: Date?
    let dueHasTime: Bool
    var isCompleted: Bool
    /// A repeating reminder: rolling it to tomorrow would change its schedule, so it is never moved.
    var isRecurring = false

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

    static let shared: PlannerStore = {
        isCreated = true
        return PlannerStore()
    }()
    private(set) static var isCreated = false

    /// Day off: stop listening for calendar changes. Never builds the store to do it.
    static func stopIfCreated() {
        guard isCreated else { return }
        shared.stopObservingChanges()
    }

    /// Day on again: listen again, if the store was ever built.
    static func resumeIfCreated() {
        guard isCreated else { return }
        shared.observeChanges()
    }

    nonisolated static let maxTasks = 50

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    private(set) var calendarAccess: EventKitAccess
    private(set) var remindersAccess: EventKitAccess
    private(set) var events: [PlannerEvent] = []
    /// Counts the reloads, so that a view with events of its own knows when to read them again.
    private(set) var reloads = 0
    /// Events starting tomorrow; `events` stays today-only.
    private(set) var tomorrowEvents: [PlannerEvent] = []
    private(set) var tasks: [PlannerTask] = []
    /// Whether each reminder a Notes "→" line points at is completed; a deleted reminder has no entry.
    private(set) var linkedCompletion: [String: Bool] = [:]
    private var linkedIds: Set<String> = []

    /// Set for a few seconds after a checkbox change couldn't be saved, so Today can say why the box snapped back.
    private(set) var toggleFailed = false
    @ObservationIgnored private var toggleFailureTask: Task<Void, Never>?

    private struct RolledReminderSnapshot {
        let id: String
        let dueDateComponents: DateComponents?
        let alarmDates: [Date?]
    }

    private let eventStore = EKEventStore()
    // Completed reminders drop out of the incomplete-reminders fetch; these keep them on screen,
    // struck through, until the next explicit refresh.
    private var completedTasks: [String: PlannerTask] = [:]
    private var lastRollSnapshot: [RolledReminderSnapshot] = []
    private var changeObserver: NSObjectProtocol?
    private var linkedResolveTask: Task<Void, Never>?
    private var reloadTask: Task<Void, Never>?

    private init() {
        #if DEBUG
        if Self.isDebugSampleEnabled {
            calendarAccess = .granted
            remindersAccess = .granted
            let now = Date()
            (events, tomorrowEvents) = TomorrowAgenda.split(events: Self.debugSampleEvents(now: now), now: now)
            tasks = Self.debugSampleTasks(now: now)
            return
        }
        #endif
        calendarAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .event))
        remindersAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .reminder))
        observeChanges()
    }

    private func observeChanges() {
        guard changeObserver == nil else { return }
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

    private func stopObservingChanges() {
        if let changeObserver { NotificationCenter.default.removeObserver(changeObserver) }
        changeObserver = nil
        reloadTask?.cancel()
        linkedResolveTask?.cancel()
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

    func addTask(title: String) -> TaskPhrase? {
        addReminder(title: title)?.phrase
    }

    /// Adds a task and returns its reminder's `calendarItemIdentifier`, so a Notes line can follow it.
    func addReminder(title: String) -> (phrase: TaskPhrase, id: String)? {
        let phrase = TaskPhrase.parse(title)
        guard !phrase.title.isEmpty, remindersAccess == .granted else { return nil }
        guard let calendar = eventStore.defaultCalendarForNewReminders() else {
            logger.error("No default Reminders list to add a task to")
            return nil
        }
        let reminder = EKReminder(eventStore: eventStore)
        reminder.title = phrase.title
        reminder.calendar = calendar
        reminder.dueDateComponents = phrase.due
        if phrase.hasTime, let due = phrase.due, let dueDate = Calendar.current.date(from: due) {
            reminder.addAlarm(EKAlarm(absoluteDate: dueDate))
        }
        do {
            try eventStore.save(reminder, commit: true)
        } catch {
            logger.error("Failed to save reminder: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        scheduleReload()
        return (phrase, reminder.calendarItemIdentifier)
    }

    func watchLinkedReminders(_ ids: Set<String>) {
        guard ids != linkedIds else { return }
        linkedIds = ids
        resolveLinkedReminders()
    }

    /// Completed reminders leave the incomplete fetch, so linked ones are looked up one by one, off the main thread.
    private func resolveLinkedReminders() {
        let ids = linkedIds
        let granted = remindersAccess == .granted
        linkedResolveTask?.cancel()
        linkedResolveTask = Task {
            let result = granted ? await Task.detached { Self.linkedCompletion(for: ids) }.value : [:]
            guard !Task.isCancelled else { return }
            if result != linkedCompletion { linkedCompletion = result }
        }
    }

    private nonisolated static func linkedCompletion(for ids: Set<String>) -> [String: Bool] {
        let store = EKEventStore()
        var result: [String: Bool] = [:]
        for id in ids {
            if let reminder = store.calendarItem(withIdentifier: id) as? EKReminder {
                result[id] = reminder.isCompleted
            }
        }
        return result
    }

    func openReminder(id: String) {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        if let url = URL(string: "x-apple-reminderkit://REMCDReminder/\(encoded)"), NSWorkspace.shared.open(url) {
            return
        }
        openReminders()
    }

    /// What "Move unfinished to tomorrow" did. A save failure is not the same as having nothing to move.
    enum RollResult: Equatable {
        case moved(Int)
        case nothingToMove
        case failed
    }

    /// Runs a roll and sorts its outcome: a count above zero moved something, zero moved nothing, a throw failed.
    static func rollResult(_ perform: () throws -> Int) -> RollResult {
        do {
            let moved = try perform()
            return moved > 0 ? .moved(moved) : .nothingToMove
        } catch {
            logger.error("Failed to roll reminders to tomorrow: \(error.localizedDescription, privacy: .public)")
            return .failed
        }
    }

    func rollUnfinishedToTomorrow() -> RollResult {
        guard remindersAccess == .granted else { return .nothingToMove }
        let result = Self.rollResult(rollCandidatesToTomorrow)
        if result == .failed { eventStore.reset() }
        return result
    }

    /// What "Move unfinished to tomorrow" can move: dated, open and not repeating.
    nonisolated static func rollCandidates(_ tasks: [PlannerTask]) -> [PlannerTask] {
        tasks.filter { !$0.isCompleted && $0.due != nil && !$0.isRecurring }
    }

    /// True when a roll would leave a dated, open, repeating reminder where it is.
    nonisolated static func hasRepeatingToStay(_ tasks: [PlannerTask]) -> Bool {
        tasks.contains { !$0.isCompleted && $0.due != nil && $0.isRecurring }
    }

    private func rollCandidatesToTomorrow() throws -> Int {
        let now = Date()
        let calendar = Calendar.current
        let candidates = Self.rollCandidates(tasks)
        guard !candidates.isEmpty else { return 0 }

        var snapshots: [RolledReminderSnapshot] = []
        for task in candidates {
            guard let reminder = eventStore.calendarItem(withIdentifier: task.id) as? EKReminder else { continue }
            guard reminder.recurrenceRules?.isEmpty ?? true else { continue }

            let oldComponents = reminder.dueDateComponents
            let alarmDates = (reminder.alarms ?? []).map(\.absoluteDate)
            snapshots.append(RolledReminderSnapshot(
                id: task.id,
                dueDateComponents: oldComponents,
                alarmDates: alarmDates
            ))

            let newComponents = Self.rolledToTomorrow(oldComponents, now: now, calendar: calendar)
            reminder.dueDateComponents = newComponents

            if let oldDate = oldComponents.flatMap({ calendar.date(from: $0) }),
               let newDate = calendar.date(from: newComponents) {
                let oldDay = calendar.startOfDay(for: oldDate)
                let newDay = calendar.startOfDay(for: newDate)
                let dayDelta = calendar.dateComponents([.day], from: oldDay, to: newDay).day ?? 0
                if dayDelta != 0 {
                    for alarm in reminder.alarms ?? [] {
                        if let absDate = alarm.absoluteDate,
                           let shifted = calendar.date(byAdding: .day, value: dayDelta, to: absDate) {
                            alarm.absoluteDate = shifted
                        }
                    }
                }
            }

            try eventStore.save(reminder, commit: false)
        }

        guard !snapshots.isEmpty else { return 0 }
        try eventStore.commit()
        lastRollSnapshot = snapshots
        scheduleReload()
        return snapshots.count
    }

    func undoRoll() {
        guard !lastRollSnapshot.isEmpty else { return }
        let snapshots = lastRollSnapshot
        do {
            for snapshot in snapshots {
                guard let reminder = eventStore.calendarItem(withIdentifier: snapshot.id) as? EKReminder else { continue }
                reminder.dueDateComponents = snapshot.dueDateComponents
                for (alarm, previousDate) in zip(reminder.alarms ?? [], snapshot.alarmDates) {
                    alarm.absoluteDate = previousDate
                }
                try eventStore.save(reminder, commit: false)
            }
            try eventStore.commit()
            lastRollSnapshot = []
            scheduleReload()
        } catch {
            logger.error("Failed to undo roll to tomorrow: \(error.localizedDescription, privacy: .public)")
            eventStore.reset()
        }
    }

    /// Puts a task back the way it was when its checkbox change couldn't be saved. Returns whether it was saved.
    nonisolated static func settleToggle(
        saved: Bool,
        id: String,
        completing: Bool,
        tasks: inout [PlannerTask],
        completedTasks: inout [String: PlannerTask]
    ) -> Bool {
        guard !saved, let index = tasks.firstIndex(where: { $0.id == id }) else { return saved }
        tasks[index].isCompleted = !completing
        completedTasks[id] = completing ? nil : tasks[index]
        return false
    }

    private func reportToggleFailure() {
        toggleFailed = true
        toggleFailureTask?.cancel()
        toggleFailureTask = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { toggleFailed = false }
        }
    }

    func toggleTask(id: String) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        let completing = !tasks[index].isCompleted
        toggleFailed = false
        tasks[index].isCompleted = completing
        completedTasks[id] = completing ? tasks[index] : nil
        #if DEBUG
        if Self.isDebugSampleEnabled { return }
        #endif
        let store = eventStore
        Task {
            let saved = await Task.detached { Self.setCompleted(completing, id: id, in: store) }.value
            if Self.settleToggle(saved: saved, id: id, completing: completing, tasks: &tasks, completedTasks: &completedTasks) {
                resolveLinkedReminders()
            } else {
                reportToggleFailure()
            }
        }
    }

    private nonisolated static func setCompleted(_ completed: Bool, id: String, in store: EKEventStore) -> Bool {
        guard let reminder = store.calendarItem(withIdentifier: id) as? EKReminder else { return false }
        reminder.isCompleted = completed
        do {
            try store.save(reminder, commit: true)
            return true
        } catch {
            logger.error("Failed to update reminder: \(error.localizedDescription, privacy: .public)")
            return false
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
        reloadTask?.cancel()
        reloadTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await self?.reload()
        }
    }

    private func reload() async {
        #if DEBUG
        if Self.isDebugSampleEnabled {
            calendarAccess = .granted
            remindersAccess = .granted
            let now = Date()
            (events, tomorrowEvents) = TomorrowAgenda.split(events: Self.debugSampleEvents(now: now), now: now)
            tasks = Self.debugSampleTasks(now: now)
            return
        }
        #endif
        calendarAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .event))
        remindersAccess = EventKitAccess(EKEventStore.authorizationStatus(for: .reminder))

        let now = Date()
        let fetched = calendarAccess == .granted ? await Task.detached { Self.fetchEvents(now: now) }.value : []
        (events, tomorrowEvents) = TomorrowAgenda.split(events: fetched, now: now)
        reloads += 1

        resolveLinkedReminders()
        guard remindersAccess == .granted else {
            tasks = []
            return
        }
        let reminders = await withCheckedContinuation { continuation in
            Self.fetchIncompleteReminders(in: eventStore) { continuation.resume(returning: $0) }
        }
        tasks = Self.todayTasks(from: reminders, keeping: Array(completedTasks.values), now: now)
    }

    /// Today and tomorrow, so a just-after-midnight call shows the evening before.
    private nonisolated static func fetchEvents(now: Date) -> [PlannerEvent] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        guard let tomorrowStart = calendar.date(byAdding: .day, value: 1, to: start),
              let end = calendar.date(byAdding: .day, value: 1, to: tomorrowStart) else { return [] }
        return fetchEvents(from: start, to: end) { $0 >= tomorrowStart ? (tomorrowStart, end) : (start, tomorrowStart) }
    }

    /// Everything on the page of `date`'s month, the days of its neighbours included.
    func events(inMonthOf date: Date) async -> [PlannerEvent] {
        #if DEBUG
        if Self.isDebugSampleEnabled { return Self.debugSampleEvents(now: Date()) }
        #endif
        guard calendarAccess == .granted else { return [] }
        return await Task.detached {
            let calendar = Calendar.current, days = MonthGrid.days(of: date)
            guard let first = days.first, let last = days.last, let end = calendar.date(byAdding: .day, value: 1, to: last) else { return [] }
            return Self.fetchEvents(from: first, to: end) { start in
                let day = calendar.startOfDay(for: start)
                return (day, calendar.date(byAdding: .day, value: 1, to: day) ?? end)
            }
        }.value
    }

    /// `day` gives the day an event that starts then is shown on, which decides whether it fills it.
    private nonisolated static func fetchEvents(from start: Date, to end: Date, day: (Date) -> (start: Date, end: Date)) -> [PlannerEvent] {
        let eventStore = EKEventStore()
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: nil)
        let events = eventStore.events(matching: predicate)
            .map { event in
                let identifier = event.calendarItemIdentifier
                let (dayStart, dayEnd) = day(event.startDate)
                let effectivelyAllDay = event.isAllDay || PlannerEvent.isImplicitAllDay(
                    start: event.startDate,
                    end: event.endDate,
                    dayStart: dayStart,
                    dayEnd: dayEnd
                )
                return PlannerEvent(
                    // Recurring occurrences share an identifier, so the start date keeps them distinct.
                    id: "\(identifier)-\(event.startDate.timeIntervalSinceReferenceDate)",
                    calendarItemIdentifier: identifier,
                    title: event.title ?? "",
                    start: event.startDate,
                    end: event.endDate,
                    isAllDay: effectivelyAllDay,
                    color: event.calendar.map { Color(cgColor: $0.cgColor) },
                    joinURL: Self.joinURL(url: event.url, location: event.location, notes: event.notes)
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
        var result: [PlannerEvent] = []
        var indexByKey: [Key: Int] = [:]
        for event in events {
            let key = Key(title: event.title, start: event.start, end: event.end)
            if let existingIndex = indexByKey[key] {
                if result[existingIndex].joinURL == nil, let joinURL = event.joinURL {
                    result[existingIndex].joinURL = joinURL
                }
            } else {
                indexByKey[key] = result.count
                result.append(event)
            }
        }
        return result
    }

    private nonisolated static let linkDetector: NSDataDetector? = {
        try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    }()

    nonisolated static func joinURL(url: URL?, location: String?, notes: String?) -> URL? {
        if let url, isAllowedJoinURL(url) {
            return url
        }
        for field in [location, notes] {
            guard let text = field, !text.isEmpty, let detector = linkDetector else { continue }
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            for match in detector.matches(in: text, options: [], range: range) {
                if let found = match.url, isAllowedJoinURL(found) {
                    return found
                }
            }
        }
        return nil
    }

    private nonisolated static func isAllowedJoinURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased()
        else { return false }

        switch host {
        case "zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "whereby.com", "around.co":
            return true
        default:
            return host.hasSuffix(".zoom.us") || host.hasSuffix(".webex.com")
        }
    }

    nonisolated static func rolledToTomorrow(
        _ components: DateComponents?,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> DateComponents {
        let startOfToday = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
        var result = calendar.dateComponents([.year, .month, .day], from: tomorrow)
        if let components, let hour = components.hour {
            result.hour = hour
            result.minute = components.minute
            if let second = components.second {
                result.second = second
            }
        }
        return result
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
                    isCompleted: false,
                    isRecurring: !(reminder.recurrenceRules?.isEmpty ?? true)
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

    #if DEBUG
    /// `NOTCHDECK_DAY_SAMPLE=1`, or capture mode (`NOTCHDECK_CAPTURE=1`): sample events and reminders, EventKit never read.
    private static var isDebugSampleEnabled: Bool {
        CaptureMode.isOn || ProcessInfo.processInfo.environment["NOTCHDECK_DAY_SAMPLE"] == "1"
    }

    private nonisolated static func debugSampleEvents(now: Date, calendar: Calendar = .current) -> [PlannerEvent] {
        let dayStart = calendar.startOfDay(for: now)
        func time(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: dayStart) ?? dayStart
        }
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(24 * 3600)
        func tomorrow(_ id: String, _ title: String, _ hour: Int, _ minute: Int, minutes: Int) -> PlannerEvent {
            let start = calendar.date(byAdding: .minute, value: hour * 60 + minute, to: dayEnd) ?? dayEnd
            return PlannerEvent(
                id: id, calendarItemIdentifier: id, title: title, start: start,
                end: start.addingTimeInterval(TimeInterval(minutes * 60)), isAllDay: false, color: nil
            )
        }
        let tomorrowEnd = calendar.date(byAdding: .day, value: 1, to: dayEnd) ?? dayEnd.addingTimeInterval(24 * 3600)
        return [
            tomorrow("debug-sample-tomorrow-call", "Call with US team", 0, 0, minutes: 45),
            tomorrow("debug-sample-tomorrow-standup", "Standup", 9, 30, minutes: 30),
            PlannerEvent(
                id: "debug-sample-tomorrow-allday",
                calendarItemIdentifier: "debug-sample-tomorrow-allday",
                title: "Public holiday",
                start: dayEnd,
                end: tomorrowEnd,
                isAllDay: true,
                color: nil
            ),
            PlannerEvent(
                id: "debug-sample-allday",
                calendarItemIdentifier: "debug-sample-allday",
                title: "Team offsite",
                start: dayStart,
                end: dayEnd,
                isAllDay: true,
                color: nil
            ),
            PlannerEvent(
                id: "debug-sample-standup",
                calendarItemIdentifier: "debug-sample-standup",
                title: "Standup",
                start: time(10, 30),
                end: time(11, 15),
                isAllDay: false,
                color: nil
            ),
            PlannerEvent(
                id: "debug-sample-design-review",
                calendarItemIdentifier: "debug-sample-design-review",
                title: "Design review",
                start: time(13, 0),
                end: time(14, 15),
                isAllDay: false,
                color: nil
            ),
            PlannerEvent(
                id: "debug-sample-one-on-one",
                calendarItemIdentifier: "debug-sample-one-on-one",
                title: "1:1",
                start: time(16, 30),
                end: time(17, 15),
                isAllDay: false,
                color: nil
            ),
        ]
    }

    private nonisolated static func debugSampleTasks(now: Date, calendar: Calendar = .current) -> [PlannerTask] {
        let dayStart = calendar.startOfDay(for: now)
        func time(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: dayStart) ?? dayStart
        }
        return [
            PlannerTask(
                id: "debug-sample-task-1",
                title: "Reply to release notes",
                due: time(11, 30),
                dueHasTime: true,
                isCompleted: false
            ),
            PlannerTask(
                id: "debug-sample-task-2",
                title: "Renew the domain",
                due: time(14, 45),
                dueHasTime: true,
                isCompleted: false
            ),
            PlannerTask(
                id: "debug-sample-task-3",
                title: "Book dentist",
                due: dayStart,
                dueHasTime: false,
                isCompleted: false
            ),
            PlannerTask(
                id: "debug-sample-task-4",
                title: "Water the plants",
                due: nil,
                dueHasTime: false,
                isCompleted: false
            ),
        ]
    }
    #endif
}
