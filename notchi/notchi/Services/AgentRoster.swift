import Foundation

/// One creature's source: a hooked session, a Herdr-only agent, or a process the scan found.
struct AgentEntry: Identifiable {
    enum Source {
        case hooked(SessionData)
        case herdr(HerdrAgent, activity: HooklessActivity?)
        case process(DiscoveredAgent)
    }

    let id: AgentID
    let source: Source
}

/// The one rule set that decides which Herdr panes and scanned processes are really hooked sessions or each other.
/// Pure: callers pass snapshots.
nonisolated enum AgentRoster {
    struct HookedClaim: Hashable, Sendable {
        let provider: AgentProvider
        let cwd: String
        let pid: pid_t?
        let herdrPaneId: String?
        let sessionId: String
    }

    private struct CwdKind: Hashable {
        let cwd: String
        let kind: String
    }

    /// - Herdr agents: drops panes of a hooked pane id or session id; a pane whose kind has hooks shows only with activity.
    /// - Processes: drops a hooked pid or hooked ancestor, an unhooked Herdr agent's cwd+kind or session id, then lets each
    ///   hooked session with no pid claim one agent of its provider, first in the same folder, then in a parent or child folder.
    ///   One-to-one, so a second hookless agent in the same repo still shows.
    static func claim(
        hooked: [HookedClaim],
        herdr: [HerdrAgent],
        herdrActivity: (HerdrAgent) -> HooklessActivity?,
        discovered: [DiscoveredAgent],
        hookedKinds: Set<String>
    ) -> (herdr: [(HerdrAgent, HooklessActivity?)], processes: [DiscoveredAgent]) {
        let active = unhookedHerdr(hooked: hooked, herdr: herdr)
        let herdrOut = active.compactMap { agent -> (HerdrAgent, HooklessActivity?)? in
            let activity = herdrActivity(agent)
            if hookedKinds.contains(agent.kind), activity == nil { return nil }
            return (agent, activity)
        }

        let sessionIds = Set(active.compactMap(\.sessionId))
        let hookedPids = Set(hooked.compactMap(\.pid))
        let herdrKinds = herdrCwdKinds(hooked: hooked, herdr: herdr, hookedKinds: hookedKinds)
        var remaining = discovered
            .filter { agent in
                !hookedPids.contains(agent.pid)
                    && !agent.ancestors.contains(where: hookedPids.contains)
                    && !herdrKinds.contains(CwdKind(cwd: normalizePath(agent.cwd), kind: agent.name))
                    && agent.sessionId.map(sessionIds.contains) != true
            }
            .map { (agent: $0, cwd: normalizePath($0.cwd)) }

        // ponytail: deduped as before, so identical claims (same provider, folder) still claim only one agent.
        struct Open: Hashable { let provider: AgentProvider; let cwd: String }
        var open = Array(Set(hooked.compactMap { claim -> Open? in
            let cwd = normalizePath(claim.cwd)
            guard claim.pid == nil, !cwd.isEmpty else { return nil }
            return Open(provider: claim.provider, cwd: cwd)
        }))
        let isRelated: (String, String) -> Bool = { a, b in
            a.hasPrefix(b.hasSuffix("/") ? b : b + "/") || b.hasPrefix(a.hasSuffix("/") ? a : a + "/")
        }
        for matches in [{ (a: String, b: String) in a == b }, isRelated] {
            open.removeAll { session in
                guard let index = remaining.firstIndex(where: {
                    !$0.cwd.isEmpty && AgentProvider(rawValue: $0.agent.name) == session.provider && matches($0.cwd, session.cwd)
                }) else { return false }
                remaining.remove(at: index)
                return true
            }
        }
        return (herdrOut, remaining.map(\.agent))
    }

    static func normalizePath(_ path: String) -> String {
        guard !path.isEmpty else { return "" }
        return URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().path
    }

    private static func unhookedHerdr(hooked: [HookedClaim], herdr: [HerdrAgent]) -> [HerdrAgent] {
        let panes = Set(hooked.compactMap(\.herdrPaneId))
        let sessions = Set(hooked.map(\.sessionId))
        return herdr.filter { !panes.contains($0.paneId) && $0.sessionId.map(sessions.contains) != true }
    }

    private static func herdrCwdKinds(hooked: [HookedClaim], herdr: [HerdrAgent], hookedKinds: Set<String>) -> Set<CwdKind> {
        Set(unhookedHerdr(hooked: hooked, herdr: herdr)
            .filter { !hookedKinds.contains($0.kind) }
            .compactMap { agent in
                let cwd = normalizePath(agent.cwd)
                return cwd.isEmpty ? nil : CwdKind(cwd: cwd, kind: agent.kind)
            })
    }
}
