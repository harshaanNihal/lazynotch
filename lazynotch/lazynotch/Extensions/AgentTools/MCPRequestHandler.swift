import Foundation

nonisolated struct MCPRequest: Equatable, Sendable {
    let tool: String
    let argumentsData: Data

    enum Classification: Equatable, Sendable {
        case notMCP
        case valid(MCPRequest)
        case invalid
    }

    static func classify(_ data: Data) -> Classification {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let mcpRaw = root["mcp"] else {
            return .notMCP
        }
        guard let mcp = mcpRaw as? [String: Any],
              let tool = mcp["tool"] as? String else {
            return .invalid
        }
        let argumentsObject: [String: Any]
        if let rawArgs = mcp["arguments"], !(rawArgs is NSNull) {
            guard let dict = rawArgs as? [String: Any] else {
                return .invalid
            }
            argumentsObject = dict
        } else {
            argumentsObject = [:]
        }
        guard let argumentsData = try? JSONSerialization.data(withJSONObject: argumentsObject) else {
            return .invalid
        }
        return .valid(MCPRequest(tool: tool, argumentsData: argumentsData))
    }
}

@MainActor
final class MCPRequestHandler {
    static let shared = MCPRequestHandler()

    nonisolated static let rateLimitPerMinute = 10
    nonisolated static let rateLimitWindow: TimeInterval = 60
    nonisolated static let maxAddTaskTitleLength = 200

    /// The planner tools read Day's calendar, reminders and focus timer, so they answer only while Day is on.
    nonisolated static let plannerTools: Set<String> = ["add_task", "today", "focus_status"]

    private let isEnabled: () -> Bool
    private let isDayOn: () -> Bool
    private let now: () -> Date
    private let receiveSignal: (Signal) -> Bool
    private let addTask: (String) -> TaskPhrase?
    private let reloadPlanner: () async -> Void
    private let todaySummary: () -> String
    private let focusState: (Date) -> (phase: FocusPhase, remaining: TimeInterval)
    private let fleetEntries: () -> [AgentEntry]
    private let showHooklessAgents: () -> Bool
    private let excludedAccountKeys: () -> Set<String>
    private let questions: ScriptQuestionStore

    private var rateLimitTimestamps: [String: [Date]] = [:]

    init(
        isEnabled: @escaping () -> Bool = { AppSettings.agentToolsEnabled() },
        isDayOn: @escaping () -> Bool = { ExtensionID.day.isOn() },
        now: @escaping () -> Date = Date.init,
        receiveSignal: @escaping (Signal) -> Bool = { SignalStore.shared.receive($0) },
        addTask: @escaping (String) -> TaskPhrase? = { PlannerStore.shared.addTask(title: $0) },
        reloadPlanner: @escaping () async -> Void = { await PlannerStore.shared.reloadInBackground() },
        todaySummary: @escaping () -> String = {
            IntentText.todaySummary(events: PlannerStore.shared.events, tasks: PlannerStore.shared.tasks)
        },
        focusState: @escaping (Date) -> (phase: FocusPhase, remaining: TimeInterval) = { date in
            let timer = FocusTimer.shared
            return (timer.phase, timer.remaining(at: date))
        },
        fleetEntries: @escaping () -> [AgentEntry] = { SessionStore.shared.agents },
        showHooklessAgents: @escaping () -> Bool = { AppSettings.showHooklessAgents() },
        excludedAccountKeys: @escaping () -> Set<String> = { ClaudeAccountStore.excludedKeys() },
        questions: ScriptQuestionStore = .shared
    ) {
        self.isEnabled = isEnabled
        self.isDayOn = isDayOn
        self.now = now
        self.receiveSignal = receiveSignal
        self.addTask = addTask
        self.reloadPlanner = reloadPlanner
        self.todaySummary = todaySummary
        self.focusState = focusState
        self.fleetEntries = fleetEntries
        self.showHooklessAgents = showHooklessAgents
        self.excludedAccountKeys = excludedAccountKeys
        self.questions = questions
    }

    func handle(_ request: MCPRequest) async -> Data {
        let arguments = (try? JSONSerialization.jsonObject(with: request.argumentsData) as? [String: Any]) ?? [:]
        return await handle(tool: request.tool, arguments: arguments)
    }

    func handle(tool: String, arguments: [String: Any]) async -> Data {
        guard isEnabled() else {
            return Self.errorData("Agent tools are disabled in lazyNotch Settings > Extensions")
        }

        guard MCPTools.knownToolNames.contains(tool) || MCPTools.scriptToolNames.contains(tool) else {
            return Self.errorData("Unknown tool: \(tool)")
        }

        if Self.plannerTools.contains(tool), !isDayOn() {
            return Self.errorData("Day is off. Turn on Day in lazyNotch Extensions")
        }

        let currentNow = now()

        switch tool {
        case "notify":
            return handleNotify(arguments: arguments, now: currentNow)
        case "add_task":
            return handleAddTask(arguments: arguments, now: currentNow)
        case "today":
            await reloadPlanner()
            let summary = todaySummary()
            return Self.jsonData(["summary": summary])
        case "focus_status":
            return handleFocusStatus(now: currentNow)
        case "fleet_status":
            return handleFleetStatus(now: currentNow)
        case "ask":
            guard let question = ScriptQuestion.make(
                text: arguments["question"] as? String, yes: arguments["yes"] as? String, no: arguments["no"] as? String, now: currentNow
            ) else { return Self.errorData("The question is empty") }
            guard let id = questions.ask(question, now: currentNow) else {
                return Self.errorData("Too many questions (\(ScriptQuestionStore.maxOpen) open, \(ScriptQuestionStore.maxPerMinute) a minute)")
            }
            return Self.jsonData(["id": id])
        case "ask_answer":
            guard let id = arguments["id"] as? String else { return Self.errorData("Invalid ask_answer arguments: id is required") }
            if arguments["close"] as? Bool == true { questions.answer(id, .closed, now: currentNow) }
            return Self.jsonData(questions.collect(id, now: currentNow).map { ["answer": $0.rawValue] } ?? [:])
        default:
            return Self.errorData("Unknown tool: \(tool)")
        }
    }

    private func handleNotify(arguments: [String: Any], now: Date) -> Data {
        let wrapped: [String: Any] = ["signal": arguments]
        guard JSONSerialization.isValidJSONObject(wrapped),
              let wrappedData = try? JSONSerialization.data(withJSONObject: wrapped),
              let signal = Signal.decode(wrappedData, now: now) else {
            return Self.errorData("Invalid notify arguments: non-empty title is required")
        }

        // SignalStore holds the limit, shared with signals sent straight to the socket.
        guard receiveSignal(signal) else {
            return Self.errorData("Rate limit exceeded for notify (max \(SignalStore.rateLimitPerMinute) per minute)")
        }

        var response: [String: Any] = [
            "ok": true,
            "title": signal.title,
            "level": signal.level.rawValue,
        ]
        if let url = signal.url {
            response["url"] = url.absoluteString
        }
        return Self.jsonData(response)
    }

    private func handleAddTask(arguments: [String: Any], now: Date) -> Data {
        guard let rawTitle = arguments["title"] as? String else {
            return Self.errorData("Invalid add_task arguments: title is required")
        }
        let trimmed = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return Self.errorData("Task title cannot be empty")
        }
        guard trimmed.count <= Self.maxAddTaskTitleLength else {
            return Self.errorData("Task title exceeds 200 characters")
        }

        guard checkAndRecordRateLimit(tool: "add_task", now: now) else {
            return Self.errorData("Rate limit exceeded for add_task (max 10 per minute)")
        }

        guard let phrase = addTask(trimmed) else {
            return Self.errorData("Could not add task (check Reminders access in System Settings)")
        }

        var response: [String: Any] = [
            "ok": true,
            "title": phrase.title,
        ]
        if let dueString = Self.formattedDue(phrase.due, hasTime: phrase.hasTime) {
            response["due"] = dueString
            response["hasTime"] = phrase.hasTime
        }
        return Self.jsonData(response)
    }

    private func handleFocusStatus(now: Date) -> Data {
        let (phase, remaining) = focusState(now)
        let inFocus: Bool
        let minutesLeft: Int?
        if case .running(kind: .focus, endsAt: _) = phase {
            inFocus = true
            minutesLeft = remaining > 0 ? max(1, Int((remaining / 60).rounded(.up))) : 0
        } else {
            inFocus = false
            minutesLeft = nil
        }

        var response: [String: Any] = ["inFocus": inFocus]
        response["minutesLeft"] = minutesLeft ?? NSNull()
        return Self.jsonData(response)
    }

    private func handleFleetStatus(now: Date) -> Data {
        let rows = IntentText.fleetRows(
            entries: fleetEntries(),
            showHookless: showHooklessAgents(),
            excludedAccountKeys: excludedAccountKeys(),
            now: now
        )
        let agents: [[String: Any]] = rows.map { row in
            [
                "project": row.project,
                "provider": row.provider,
                "state": row.state,
                "minutesWaiting": row.minutesWaiting ?? NSNull(),
            ]
        }
        return Self.jsonData(["agents": agents])
    }

    private func checkAndRecordRateLimit(tool: String, now: Date) -> Bool {
        let recent = (rateLimitTimestamps[tool] ?? []).filter {
            now.timeIntervalSince($0) < Self.rateLimitWindow
        }
        guard recent.count < Self.rateLimitPerMinute else {
            rateLimitTimestamps[tool] = recent
            return false
        }
        rateLimitTimestamps[tool] = recent + [now]
        return true
    }

    nonisolated static func formattedDue(
        _ due: DateComponents?,
        hasTime: Bool,
        calendar: Calendar = .current
    ) -> String? {
        guard let due, let date = calendar.date(from: due) else { return nil }
        if hasTime {
            let formatter = ISO8601DateFormatter()
            formatter.timeZone = calendar.timeZone
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.string(from: date)
        }
        let year = due.year ?? calendar.component(.year, from: date)
        let month = due.month ?? calendar.component(.month, from: date)
        let day = due.day ?? calendar.component(.day, from: date)
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    nonisolated static func errorData(_ message: String) -> Data {
        jsonData(["error": message])
    }

    nonisolated static func jsonData(_ object: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data("{}".utf8)
    }
}
