import Foundation

struct PlanProgress: Equatable {
    let total: Int
    let completed: Int
    let current: String?

    var isComplete: Bool { total > 0 && completed == total }

    /// "2/4" for the flock caption.
    var fraction: String { "\(completed)/\(total)" }

    /// Parses a TodoWrite `todos` array, or a Codex `update_plan` `plan` array; nil when empty or malformed.
    static func from(todos: Any?) -> PlanProgress? {
        guard let items = PlanTracker.items(from: todos) else { return nil }
        return PlanTracker(items: items).progress
    }
}

/// A session's plan: replaced wholesale by TodoWrite / update_plan, built up by TaskCreate / TaskUpdate.
struct PlanTracker: Equatable {
    struct Item: Equatable {
        var text: String
        var activeText: String?
        var status: String
    }

    var items: [Item] = []

    var progress: PlanProgress? {
        let live = items.filter { $0.status != "deleted" }
        guard !live.isEmpty else { return nil }
        let active = live.first { $0.status == "in_progress" }
        return PlanProgress(
            total: live.count,
            completed: live.filter { $0.status == "completed" }.count,
            current: (active?.activeText ?? active?.text)
        )
    }

    mutating func apply(tool: String?, input: [String: Any]?) {
        guard let input else { return }
        switch tool {
        case "TodoWrite":
            if let parsed = Self.items(from: input["todos"]) { items = parsed }
        case "update_plan":
            if let parsed = Self.items(from: input["plan"]) { items = parsed }
        case "TaskCreate":
            guard let subject = Self.string(input["subject"]) else { return }
            items.append(Item(text: subject, activeText: Self.string(input["activeForm"]), status: "pending"))
        case "TaskUpdate":
            // The tool result assigns ids; they run "1", "2", ... in creation order.
            guard let id = Self.string(input["taskId"]).flatMap({ Int($0) }), items.indices.contains(id - 1) else { return }
            if let status = Self.string(input["status"]) { items[id - 1].status = status }
            if let subject = Self.string(input["subject"]) { items[id - 1].text = subject }
            if let active = Self.string(input["activeForm"]) { items[id - 1].activeText = active }
        default:
            break
        }
    }

    static func items(from raw: Any?) -> [Item]? {
        guard let array = raw as? [[String: Any]], !array.isEmpty else { return nil }
        var parsed: [Item] = []
        for entry in array {
            guard let text = string(entry["content"]) ?? string(entry["step"]),
                  let status = string(entry["status"]) else { return nil }
            parsed.append(Item(text: text, activeText: string(entry["activeForm"]), status: status))
        }
        return parsed
    }

    private static func string(_ value: Any?) -> String? {
        guard let text = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
        return text
    }
}
