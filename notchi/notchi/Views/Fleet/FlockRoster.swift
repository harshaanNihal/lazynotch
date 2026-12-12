import Foundation

/// A flock creature's id: a hooked session's key, or the pane or process of an agent that has no hooks.
/// `raw` is the string `FlockMember.id` carries.
enum FlockMemberID: Hashable {
    case session(String)
    case herdr(paneId: String)
    case process(pid: pid_t)

    init(_ raw: String) {
        if raw.hasPrefix("herdr:") {
            self = .herdr(paneId: String(raw.dropFirst("herdr:".count)))
        } else if raw.hasPrefix("proc:"), let pid = pid_t(raw.dropFirst("proc:".count)) {
            self = .process(pid: pid)
        } else {
            self = .session(raw)
        }
    }

    var raw: String {
        switch self {
        case .session(let id): id
        case .herdr(let paneId): "herdr:\(paneId)"
        case .process(let pid): "proc:\(pid)"
        }
    }
}

/// Who is in the flock right now, built once per panel render from the three inputs the members depend on.
@MainActor
struct FlockRoster {
    let sessionStore: SessionStore
    let showHooklessAgents: Bool
    let readHooklessAgentActivity: Bool

    var activeCollisions: [MergeGuard.Collision] {
        activeCollisions(rootsByCwd: nil)
    }

    func activeCollisions(rootsByCwd: [String: GitRoots]?) -> [MergeGuard.Collision] {
        let snapshots: [MergeGuard.SessionSnapshot] = sessionStore.sortedSessions.map { session in
            let roots = rootsByCwd.map { $0[session.cwd] } ?? GitBranchReader.roots(forRepositoryAt: session.cwd)
            return (
                id: session.id,
                repoRoot: roots?.repoRoot,
                worktreeRoot: roots?.worktreeRoot,
                touched: session.touchedFiles
            )
        }
        return MergeGuard.collisions(sessions: snapshots, now: Date())
    }

    func collisionCaption(for sessionId: String, in collisions: [MergeGuard.Collision]) -> (long: String, short: String)? {
        if collisions.contains(where: { $0.severity == .file && $0.sessionIds.contains(sessionId) }) {
            return (String(localized: "same file"), String(localized: "file", comment: "Short form of 'same file' for a narrow column."))
        }
        if collisions.contains(where: { $0.severity == .tree && $0.sessionIds.contains(sessionId) }) {
            return (String(localized: "same tree"), String(localized: "tree", comment: "Short form of 'same tree' for a narrow column."))
        }
        return nil
    }

    /// Needs-you agents first, then hooked sessions, Herdr-only agents, and discovered processes.
    func makeFlockMembers(collisions: [MergeGuard.Collision]) -> [FlockMember] {
        let hookedPanes = Set(sessionStore.sortedSessions.compactMap(\.herdrPaneId))
        let sessions = sessionStore.stableSessions.map { session in
            FlockMember(
                id: session.id,
                title: sessionStore.shortLabel(for: session),
                mood: PetMood(task: session.state.task, isProcessing: session.isProcessing),
                startedAt: session.sessionStartTime,
                waitingSince: session.waitingSince,
                mascotSlot: MascotSlot(session.provider),
                emotion: session.mascotEmotion,
                compacting: session.task == .compacting,
                collision: collisionCaption(for: session.id, in: collisions)?.long,
                collisionShort: collisionCaption(for: session.id, in: collisions)?.short,
                helperCount: session.runningHelpers.count,
                planFraction: session.planProgress?.fraction,
                plan: session.planProgress
            )
        }
        let herdrOnly = ExpandedPanelView.herdrFlockMembers(
            agents: HerdrService.shared.unhookedAgents,
            hookedPanes: hookedPanes,
            showHooklessAgents: showHooklessAgents,
            activityForAgent: { agent in
                readHooklessAgentActivity ? ProcessDiscoveryService.shared.activity(for: agent) : nil
            }
        )
        let discovered: [FlockMember] = showHooklessAgents
            ? ProcessDiscoveryService.shared.agents.map { agent in
                ExpandedPanelView.discoveredFlockMember(
                    agent: agent,
                    activity: readHooklessAgentActivity ? agent.activity : nil
                )
            }
            : []
        return ExpandedPanelView.ordered(Self.numberingSharedTitles(sessions + herdrOnly + discovered))
    }

    /// `shortLabel` only sees hooked sessions, so a hookless agent sharing a name still needs its number.
    static func numberingSharedTitles(_ members: [FlockMember]) -> [FlockMember] {
        let counts = Dictionary(grouping: members, by: \.title).mapValues(\.count)
        var seen: [String: Int] = [:]
        return members.map { member in
            guard counts[member.title, default: 0] > 1 else { return member }
            seen[member.title, default: 0] += 1
            var numbered = member
            numbered.title += " #\(seen[member.title, default: 1])"
            return numbered
        }
    }

    static func needsYouIds(_ members: [FlockMember]) -> [String] {
        members.filter { $0.mood == .needsYou }.map(\.id).sorted()
    }

    /// Guide words for the tab row: what the flock is doing right now.
    func flockSummary(_ members: [FlockMember]) -> String? {
        let moods = members.map(\.mood)
        let needing = moods.filter { $0 == .needsYou }.count
        let busy = moods.filter { $0 == .working }.count
        let parts = [
            needing > 0 ? String(localized: "\(needing) needs you") : nil,
            busy > 0 ? String(localized: "\(busy) busy") : nil,
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The detail view's subject for a creature with no hooks, or nil when it is hooked, gone, or its activity is unread.
    func hooklessTarget(for id: FlockMemberID) -> HooklessAgentTarget? {
        guard showHooklessAgents, readHooklessAgentActivity else { return nil }
        switch id {
        case .session:
            return nil
        case .herdr(let paneId):
            let hookedPanes = Set(sessionStore.sortedSessions.compactMap(\.herdrPaneId))
            guard !hookedPanes.contains(paneId),
                  let agent = HerdrService.shared.unhookedAgents.first(where: { $0.paneId == paneId }),
                  let activity = ProcessDiscoveryService.shared.activity(for: agent) else {
                return nil
            }
            return .herdr(
                paneId: agent.paneId,
                kind: agent.kind,
                cwd: agent.cwd,
                mood: activity.mood ?? agent.mood,
                activity: activity
            )
        case .process(let pid):
            guard let agent = ProcessDiscoveryService.shared.agents.first(where: { $0.pid == pid }),
                  let activity = agent.activity else {
                return nil
            }
            return .process(
                pid: agent.pid,
                name: agent.name,
                cwd: agent.cwd,
                mood: activity.mood ?? agent.mood,
                activity: activity
            )
        }
    }
}

extension ExpandedPanelView {
    static func herdrFlockMembers(
        agents: [HerdrAgent],
        hookedPanes: Set<String>,
        showHooklessAgents: Bool,
        activityForAgent: (HerdrAgent) -> HooklessActivity? = { _ in nil }
    ) -> [FlockMember] {
        guard showHooklessAgents else { return [] }
        let hooked = hookedPanes.map { AgentRoster.HookedClaim(provider: .claude, cwd: "", pid: nil, herdrPaneId: $0) }
        return AgentRoster.claim(
            hooked: hooked,
            herdr: agents,
            herdrActivity: activityForAgent,
            discovered: [],
            hookedKinds: HerdrService.hookedKinds
        ).herdr.map { herdrFlockMember(agent: $0.0, activity: $0.1) }
    }

    static func herdrFlockMember(agent: HerdrAgent, activity: HooklessActivity?) -> FlockMember {
        let mood = activity?.mood ?? agent.mood
        // The creature already shows the mood, so the caption names the model or agent: it fits a 75pt column.
        let caption = activity?.shortModelName ?? MascotSlot(agentName: agent.kind)?.displayName ?? agent.kind
        return FlockMember(
            id: FlockMemberID.herdr(paneId: agent.paneId).raw,
            title: hooklessFlockTitle(activity: activity, cwd: agent.cwd, fallback: agent.kind),
            mood: mood,
            startedAt: activity?.startedAt,
            mascotSlot: MascotSlot(agentName: agent.kind),
            caption: caption,
            isUnhooked: true
        )
    }

    static func discoveredFlockMember(agent: DiscoveredAgent, activity: HooklessActivity?) -> FlockMember {
        let mood = activity?.mood ?? agent.mood
        let caption = activity?.shortModelName ?? MascotSlot(agentName: agent.name)?.displayName ?? agent.name
        return FlockMember(
            id: FlockMemberID.process(pid: agent.pid).raw,
            title: hooklessFlockTitle(activity: activity, cwd: agent.cwd, fallback: agent.name),
            mood: mood,
            startedAt: activity?.startedAt,
            mascotSlot: MascotSlot(agentName: agent.name),
            caption: caption,
            isUnhooked: true
        )
    }

    private static func hooklessFlockTitle(activity: HooklessActivity?, cwd: String, fallback: String) -> String {
        if let name = activity?.sessionName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        return folderName(cwd, fallback: fallback)
    }

    static func ordered(_ members: [FlockMember]) -> [FlockMember] {
        let needing = members.filter { $0.mood == .needsYou }
        let rest = members.filter { $0.mood != .needsYou }
        return needing + rest
    }

    /// A creature's label is its folder; the agent's name goes in the caption so labels fit.
    static func folderName(_ cwd: String, fallback: String) -> String {
        let folder = (cwd as NSString).lastPathComponent
        return folder.isEmpty || folder == "/" ? fallback : folder
    }
}
