import Foundation

/// What the store merges with its hooked sessions: Herdr's agents and the process scan's.
struct HooklessInputs {
    var herdr: [HerdrAgent] = []
    var discovered: [DiscoveredAgent] = []
    /// Transcript activity by session id, as the scan published it.
    var activities: [String: HooklessActivity] = [:]

    @MainActor static var live: HooklessInputs {
        HooklessInputs(
            herdr: HerdrService.shared.unhookedAgents,
            discovered: ProcessDiscoveryService.shared.agents,
            activities: ProcessDiscoveryService.shared.herdrActivities
        )
    }
}

struct RosterKey: Equatable {
    let hooked: Set<AgentRoster.HookedClaim>
    let inputs: [HerdrAgent]
    let discovered: [DiscoveredAgent]
    let activities: [String: HooklessActivity]
}

struct ClaimedRoster {
    let herdr: [(HerdrAgent, HooklessActivity?)]
    let processes: [DiscoveredAgent]
}

extension SessionStore {
    /// Hooked sessions, then Herdr-only agents, then discovered processes, deduped at read time: a hook that arrives for
    /// a discovered process removes its hookless creature at once. The claim is cached until its inputs change, so view bodies can read this.
    var agents: [AgentEntry] {
        let sessions = stableSessions
        let found = hooklessInputs()
        let key = RosterKey(
            hooked: Set(sessions.map {
                AgentRoster.HookedClaim(
                    provider: $0.provider,
                    cwd: $0.cwd,
                    pid: $0.hostProcessId.flatMap { pid_t(exactly: $0) },
                    herdrPaneId: $0.herdrPaneId,
                    sessionId: $0.rawSessionId
                )
            }),
            inputs: found.herdr,
            discovered: found.discovered,
            activities: found.activities
        )
        let claimed: ClaimedRoster
        if let cached = rosterCache, cached.key == key {
            claimed = cached.claimed
        } else {
            let result = AgentRoster.claim(
                hooked: Array(key.hooked),
                herdr: key.inputs,
                herdrActivity: { agent in agent.sessionId.flatMap { key.activities[$0] } },
                discovered: key.discovered,
                hookedKinds: HerdrService.hookedKinds
            )
            claimed = ClaimedRoster(herdr: result.herdr, processes: result.processes)
            rosterCache = (key, claimed)
        }
        return sessions.map { AgentEntry(id: .session($0.sessionKey), source: .hooked($0)) }
            + claimed.herdr.map { AgentEntry(id: .herdrPane($0.0.paneId), source: .herdr($0.0, activity: $0.1)) }
            + claimed.processes.map { AgentEntry(id: .process($0.pid), source: .process($0)) }
    }
}
