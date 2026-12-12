import Foundation

/// The one rule set that decides which Herdr panes and scanned processes are really hooked sessions or each other.
/// Pure: callers pass snapshots.
nonisolated enum AgentRoster {
    struct HookedClaim: Hashable, Sendable {
        let provider: AgentProvider
        let cwd: String
        let pid: pid_t?
        let herdrPaneId: String?
    }

    private struct CwdKind: Hashable {
        let cwd: String
        let kind: String
    }

    /// The pid, pane, and cwd+kind rules: the ones that need no transcript read, so discovery can skip
    /// the costly activity read for these.
    static func claimedWithoutActivity(
        _ agent: DiscoveredAgent,
        hooked: [HookedClaim],
        herdr: [HerdrAgent],
        hookedKinds: Set<String>
    ) -> Bool {
        let hookedPids = Set(hooked.compactMap(\.pid))
        if hookedPids.contains(agent.pid) || agent.ancestors.contains(where: hookedPids.contains) { return true }
        return herdrCwdKinds(hooked: hooked, herdr: herdr, hookedKinds: hookedKinds)
            .contains(CwdKind(cwd: normalizePath(agent.cwd), kind: agent.name))
    }

    /// - Herdr agents: drops hooked panes; a pane whose kind has hooks shows only with activity.
    /// - Processes: drops a hooked pid or hooked ancestor, an unhooked Herdr agent's cwd+kind or session id, then lets each
    ///   hooked session whose process we can't see (`pid` nil or not in `livePids`) claim one agent of its provider,
    ///   first in the same folder, then in a parent or child folder. One-to-one, so a second hookless agent in the same repo still shows.
    static func claim(
        hooked: [HookedClaim],
        herdr: [HerdrAgent],
        herdrActivity: (HerdrAgent) -> HooklessActivity?,
        discovered: [DiscoveredAgent],
        hookedKinds: Set<String>,
        livePids: Set<pid_t> = []
    ) -> (herdr: [(HerdrAgent, HooklessActivity?)], processes: [DiscoveredAgent]) {
        let active = unhookedHerdr(hooked: hooked, herdr: herdr)
        let herdrOut = active.compactMap { agent -> (HerdrAgent, HooklessActivity?)? in
            let activity = herdrActivity(agent)
            if hookedKinds.contains(agent.kind), activity == nil { return nil }
            return (agent, activity)
        }

        let sessionIds = Set(active.compactMap(\.sessionId))
        var remaining = discovered
            .filter { !claimedWithoutActivity($0, hooked: hooked, herdr: herdr, hookedKinds: hookedKinds) }
            .filter { $0.activity?.sessionId.map(sessionIds.contains) != true }
            .map { (agent: $0, cwd: normalizePath($0.cwd)) }

        // ponytail: deduped as before, so identical claims (same provider, folder, pid) still claim only one agent.
        struct Open: Hashable { let provider: AgentProvider; let cwd: String; let pid: pid_t? }
        var open = Array(Set(hooked.compactMap { claim -> Open? in
            let cwd = normalizePath(claim.cwd)
            guard !cwd.isEmpty, claim.pid.map({ !livePids.contains($0) }) ?? true else { return nil }
            return Open(provider: claim.provider, cwd: cwd, pid: claim.pid)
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
        return herdr.filter { !panes.contains($0.paneId) }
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
