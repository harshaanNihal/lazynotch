import Foundation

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
        var sessions: [FlockMember] = []
        var hookless: [FlockMember] = []
        // T3 Code delegates sit in their chat's feed and count toward its helpers, like its own helpers do.
        let delegatesByParent = sessionStore.t3DelegatesByParentSession
        let groupedDelegates = sessionStore.groupedT3DelegateIds
        for entry in sessionStore.agents {
            switch entry.source {
            case .hooked(let session):
                if groupedDelegates.contains(session.id) { continue }
                let runningDelegates = (delegatesByParent[session.id] ?? []).filter { $0.task != .idle && $0.task != .sleeping }
                sessions.append(FlockMember(
                    id: entry.id.raw,
                    title: sessionStore.shortLabel(for: session),
                    mood: PetMood(task: session.state.task, isProcessing: session.isProcessing),
                    startedAt: session.sessionStartTime,
                    waitingSince: session.waitingSince,
                    mascotSlot: MascotSlot(session.provider),
                    emotion: session.mascotEmotion,
                    compacting: session.task == .compacting,
                    // A Devin cloud session runs on Devin's servers; the caption says so when nothing louder is due.
                    caption: QuietWatch.shared.words[session.id]
                        ?? (session.devinCloudSession != nil ? String(localized: "cloud", comment: "Caption under a creature whose agent runs on Devin's servers.") : nil),
                    collision: collisionCaption(for: session.id, in: collisions)?.long,
                    collisionShort: collisionCaption(for: session.id, in: collisions)?.short,
                    helperCount: session.runningHelpers.count + runningDelegates.count,
                    planFraction: session.planProgress?.fraction,
                    plan: session.planProgress,
                    unseen: session.unseen
                ))
            case .herdr(let agent, let activity):
                guard showHooklessAgents else { continue }
                hookless.append(ExpandedPanelView.herdrFlockMember(agent: agent, activity: readHooklessAgentActivity ? activity : nil))
            case .process(let agent):
                guard showHooklessAgents else { continue }
                hookless.append(ExpandedPanelView.discoveredFlockMember(agent: agent, activity: readHooklessAgentActivity ? agent.activity : nil))
            }
        }
        return ExpandedPanelView.ordered(Self.numberingSharedTitles(sessions + hookless))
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
    func hooklessTarget(forMemberId memberId: String) -> HooklessAgentTarget? {
        guard showHooklessAgents, readHooklessAgentActivity,
              let entry = sessionStore.agents.first(where: { $0.id.raw == memberId }) else { return nil }
        switch entry.source {
        case .hooked:
            return nil
        case .herdr(let agent, let activity):
            guard let activity else { return nil }
            return .herdr(
                paneId: agent.paneId,
                kind: agent.kind,
                cwd: agent.cwd,
                mood: activity.mood ?? agent.mood,
                activity: activity
            )
        case .process(let agent):
            guard let activity = agent.activity else { return nil }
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
    static func herdrFlockMember(agent: HerdrAgent, activity: HooklessActivity?) -> FlockMember {
        let mood = activity?.mood ?? agent.mood
        // The creature already shows the mood, so the caption names the model or agent: it fits a 75pt column.
        let caption = activity?.shortModelName ?? MascotSlot(agentName: agent.kind)?.displayName ?? agent.kind
        return FlockMember(
            id: AgentID.herdrPane(agent.paneId).raw,
            title: hooklessFlockTitle(activity: activity, cwd: agent.cwd, fallback: agent.kind),
            mood: mood,
            startedAt: activity?.startedAt,
            mascotSlot: MascotSlot(agentName: agent.kind),
            caption: caption,
            isUnhooked: true,
            unseen: agent.unseen ? .finished : nil
        )
    }

    static func discoveredFlockMember(agent: DiscoveredAgent, activity: HooklessActivity?) -> FlockMember {
        let mood = activity?.mood ?? agent.mood
        let caption = activity?.shortModelName ?? MascotSlot(agentName: agent.name)?.displayName ?? agent.name
        return FlockMember(
            id: AgentID.process(agent.pid).raw,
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
        let unseen = members.filter { $0.mood != .needsYou && $0.unseen != nil }
        let rest = members.filter { $0.mood != .needsYou && $0.unseen == nil }
        return needing + unseen + rest
    }

    /// A creature's label is its folder; the agent's name goes in the caption so labels fit.
    static func folderName(_ cwd: String, fallback: String) -> String {
        let folder = (cwd as NSString).lastPathComponent
        return folder.isEmpty || folder == "/" ? fallback : folder
    }
}
