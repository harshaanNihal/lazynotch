import Foundation

/// A helper (subagent) working inside a session, keyed by the id its provider gave it.
/// It belongs to its parent: it never becomes a session of its own in the flock or on the ears.
struct Subagent: Identifiable {
    let id: String
    var type: String?
    var description: String?
    var task: LazyNotchTask = .working
    var startedAt: Date
    /// Its last event; a helper silent for `SessionLifecycle.staleHelperInterval` is dropped when the parent stops.
    var lastSeen: Date
    var finishedAt: Date?
    /// The parent's Agent call that started it; the helper's own row replaces that call's in the feed.
    var spawnToolUseId: String?
    /// Its own tool calls, kept apart from the parent's feed.
    var events: [SessionEvent] = []

    init(id: String, type: String? = nil, description: String? = nil, task: LazyNotchTask = .working, now: Date) {
        self.id = id
        self.type = type
        self.description = description
        self.task = task
        self.startedAt = now
        self.lastSeen = now
    }

    /// Its type and description, e.g. "Explore · Find auth handlers".
    var label: String {
        let parts = [type, description].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? String(localized: "Helper") : parts.joined(separator: " · ")
    }

    var title: String {
        if let description, !description.isEmpty { return description }
        return label
    }

    /// What it is doing now; once finished, just its type.
    var subtitle: String? {
        guard finishedAt == nil else { return type }
        guard let event = events.last else { return type }
        return event.description ?? event.tool ?? event.type
    }

    mutating func adopt(_ spawn: SubagentSpawn) {
        type = spawn.type ?? type
        description = spawn.description ?? description
        spawnToolUseId = spawn.toolUseId ?? spawnToolUseId
    }
}

/// A parent's Agent (or Task) tool call: what the helper it starts should be called.
struct SubagentSpawn: Equatable {
    let toolUseId: String?
    let type: String?
    let description: String?
}

/// A helper Claude still lists as running when its parent stops (the Stop hook's `background_tasks`).
nonisolated struct RunningSubagent: Decodable, Equatable, Sendable {
    let id: String
    let agentType: String?
    let description: String?

    init(id: String, agentType: String? = nil, description: String? = nil) {
        self.id = id
        self.agentType = agentType
        self.description = description
    }

    enum CodingKeys: String, CodingKey {
        case id
        case agentType = "agent_type"
        case description
    }
}

/// The helper an event came from, as the hook or transcript reports it.
nonisolated struct HelperRef: Equatable, Sendable {
    let id: String
    let type: String?
    /// A name the source gives the helper itself (Codex names its helpers); nil when only the parent's call names it.
    var description: String? = nil
}
