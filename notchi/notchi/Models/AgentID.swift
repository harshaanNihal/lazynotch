import Foundation

/// Who an agent is: a hooked session, the pane of a Herdr-only agent, or a process the scan found.
nonisolated enum AgentID: Hashable, Sendable {
    case session(ProviderSessionKey)
    case herdrPane(String)
    case process(pid_t)

    /// The string `FlockMember.id` and the panel route carry. Never parsed back: callers look the entry up by it.
    var raw: String {
        switch self {
        case .session(let key): key.stableId
        case .herdrPane(let paneId): "herdr:\(paneId)"
        case .process(let pid): "proc:\(pid)"
        }
    }
}
