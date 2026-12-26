import SwiftUI

/// Hands a file to an agent: its path is typed into that agent's prompt and sent. Screens and Shelf both use it.
enum ScreenHandoff {
    /// Where a dropped path goes, or nil when this creature can't take one. Only a known terminal can be typed into,
    /// and never while the agent waits on a question, which the keystrokes would answer.
    static func target(id: AgentID, mood: PetMood, sessionTarget: TerminalTarget?) -> TerminalTarget? {
        guard mood != .needsYou else { return nil }
        if case .herdrPane(let paneId) = id { return .herdr(paneId: paneId) }
        return sessionTarget
    }

    @MainActor
    static func target(for member: FlockMember) -> TerminalTarget? {
        let sessions = SessionStore.shared.sortedSessions
        guard let id = SessionStore.shared.agents.first(where: { $0.id.raw == member.id })?.id else { return nil }
        let session = sessions.first { $0.id == member.id }
        guard session?.pendingQuestions.isEmpty ?? true else { return nil }
        return target(
            id: id,
            mood: member.mood,
            sessionTarget: TerminalBackends.replyTarget(for: session, among: sessions)
        )
    }

    /// The creatures a screenshot can go to now, for the menu that stands in for dragging.
    @MainActor
    static func liveTargets() -> [FlockMember] {
        let defaults = UserDefaults.standard
        let roster = FlockRoster(
            sessionStore: SessionStore.shared,
            showHooklessAgents: defaults.object(forKey: AppSettings.showHooklessAgentsKey) as? Bool ?? true,
            readHooklessAgentActivity: AppSettings.readHooklessAgentActivity()
        )
        return roster.makeFlockMembers(collisions: roster.activeCollisions).filter { target(for: $0) != nil }
    }

    /// Types the path into the creature's prompt and says whether the terminal took it. "Sent" is only true after the send ran.
    @MainActor
    static func give(_ url: URL, to member: FlockMember) async -> Bool {
        await give(url, toAgent: member.id)
    }

    /// The agent is looked up again here: it may have started waiting on a question since it was offered.
    @MainActor
    static func give(
        _ url: URL,
        toAgent id: String,
        targets: @MainActor () -> [FlockMember] = liveTargets,
        resolve: @MainActor (FlockMember) -> TerminalTarget? = target(for:),
        send: (TerminalTarget, String) async -> Bool = { await TerminalBackends.send(to: $0, text: $1) }
    ) async -> Bool {
        let fresh = targets().first { $0.id == id && $0.mood != .needsYou }
        return await give(url, via: fresh.flatMap(resolve), send: send)
    }

    /// The send itself, with the sender passed in so a test can stand in for the terminal.
    static func give(
        _ url: URL,
        via target: TerminalTarget?,
        send: (TerminalTarget, String) async -> Bool = { await TerminalBackends.send(to: $0, text: $1) }
    ) async -> Bool {
        guard url.isFileURL, let target else { return false }
        return await send(target, url.path)
    }
}
