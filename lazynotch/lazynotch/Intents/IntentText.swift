import Foundation

nonisolated enum IntentText {
    static let maxSummaryEvents = 3
    static let defaultFocusMinutes = 25
    static let focusMinutesRange = 1...180

    static func upcomingEvents(
        from events: [PlannerEvent],
        now: Date,
        limit: Int = maxSummaryEvents
    ) -> [PlannerEvent] {
        events
            .filter { !$0.isAllDay && $0.end > now }
            .sorted { $0.start < $1.start }
            .prefix(limit)
            .map { $0 }
    }

    static func openDueTaskCount(from tasks: [PlannerTask]) -> Int {
        tasks.filter { !$0.isCompleted && $0.due != nil }.count
    }

    static func resolvedFocusMinutes(
        requested: Int?,
        storedDefault: Int
    ) -> Int {
        let base = requested ?? (storedDefault > 0 ? storedDefault : defaultFocusMinutes)
        return min(max(base, focusMinutesRange.lowerBound), focusMinutesRange.upperBound)
    }

    static func todaySummary(
        events: [PlannerEvent],
        tasks: [PlannerTask],
        now: Date = Date(),
        locale: Locale = .current,
        timeZone: TimeZone = .current,
        isQuiet: Bool = false
    ) -> String {
        todaySummary(
            events: events,
            openTaskCount: openDueTaskCount(from: tasks),
            now: now,
            locale: locale,
            timeZone: timeZone,
            isQuiet: isQuiet
        )
    }

    static func todaySummary(
        events: [PlannerEvent],
        openTaskCount: Int,
        now: Date = Date(),
        locale: Locale = .current,
        timeZone: TimeZone = .current,
        isQuiet: Bool = false
    ) -> String {
        // While quiet, Siri and Shortcuts get counts only: no meeting title is spoken or shown.
        if isQuiet {
            let events = upcomingEvents(from: events, now: now, limit: .max).count
            return String(localized: "Upcoming events: \(events). Open tasks due today or overdue: \(max(0, openTaskCount)).")
        }
        let upcoming = upcomingEvents(from: events, now: now)
        let eventsPart: String
        if upcoming.isEmpty {
            eventsPart = "No upcoming events."
        } else {
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.timeZone = timeZone
            formatter.dateStyle = .none
            formatter.timeStyle = .short

            let items = upcoming.map { event in
                let trimmedTitle = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let title = trimmedTitle.isEmpty ? "Untitled event" : trimmedTitle
                return "\(formatter.string(from: event.start)) \(title)"
            }
            eventsPart = "Next: \(items.joined(separator: ", "))."
        }

        let count = max(0, openTaskCount)
        let tasksPart: String
        switch count {
        case 0:
            tasksPart = "No open tasks due today or overdue."
        case 1:
            tasksPart = "1 open task due today or overdue."
        default:
            tasksPart = "\(count) open tasks due today or overdue."
        }

        return "\(eventsPart) \(tasksPart)"
    }

    static func agentsNeedingYou(titles: [String], isQuiet: Bool = false) -> String {
        if isQuiet { return String(localized: "Agents that need you: \(titles.count)") }
        return switch titles.count {
        case 0:
            "No agent needs you."
        case 1:
            "1 agent needs you: \(titles[0])"
        default:
            "\(titles.count) agents need you: \(titles.joined(separator: ", "))"
        }
    }

    /// One `fleet_status` row. Carries only a folder name and enums: never a prompt, command, tool input, path or message.
    nonisolated struct FleetRow: Equatable, Sendable {
        let project: String
        let provider: String
        let state: String
        let minutesWaiting: Int?
    }

    nonisolated static func fleetState(_ mood: PetMood) -> String {
        switch mood {
        case .needsYou: "needs-you"
        case .working: "working"
        case .idle: "idle"
        case .asleep: "sleeping"
        }
    }

    /// The last path component only. A T3 scratch folder is named "scratch": its own name is prompt words.
    nonisolated static func folderName(_ directory: String) -> String {
        SessionData.isT3ScratchDirectory(directory) ? "scratch" : (directory as NSString).lastPathComponent
    }

    /// Hookless entries are dropped unless `showHookless`. Hooked sessions from excluded Claude accounts are dropped always.
    @MainActor
    static func fleetRows(
        entries: [AgentEntry],
        showHookless: Bool,
        excludedAccountKeys: Set<String>,
        now: Date
    ) -> [FleetRow] {
        entries.compactMap { entry -> FleetRow? in
            switch entry.source {
            case .hooked(let session):
                if session.provider == .claude,
                   let configDirectory = session.claudeConfigDirectory,
                   excludedAccountKeys.contains(ClaudeAccountStore.key(for: configDirectory)) {
                    return nil
                }
                let mood = PetMood(task: session.task, isProcessing: session.isProcessing)
                let minutes = mood == .needsYou ? session.waitingSince.map { Int(now.timeIntervalSince($0) / 60) } : nil
                return FleetRow(
                    project: folderName(session.cwd),
                    provider: session.provider.rawValue,
                    state: fleetState(mood),
                    minutesWaiting: minutes.map { max(0, $0) }
                )
            case .herdr(let agent, _):
                guard showHookless else { return nil }
                return FleetRow(project: folderName(agent.cwd), provider: agent.kind, state: fleetState(agent.mood), minutesWaiting: nil)
            case .process(let agent):
                guard showHookless else { return nil }
                return FleetRow(project: folderName(agent.cwd), provider: agent.name, state: fleetState(agent.mood), minutesWaiting: nil)
            }
        }
    }

    @MainActor
    static func waitingAgentTitles(
        from sessions: [SessionData],
        excludedAccountKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        label: (SessionData) -> String
    ) -> [String] {
        sessions.compactMap { session in
            guard session.state.task == .waiting else { return nil }
            if session.provider == .claude,
               let configDirectory = session.claudeConfigDirectory,
               excludedAccountKeys.contains(ClaudeAccountStore.key(for: configDirectory)) {
                return nil
            }
            return label(session)
        }
    }
}
