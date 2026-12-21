import SwiftUI

/// Hands a screenshot to an agent: dropped on its creature, the path is typed into that agent's prompt.
enum ScreenHandoff {
    /// Where a dropped path goes, or nil when this creature can't take one. Only a known terminal can be typed into,
    /// and never while the agent waits on a question, which the keystrokes would answer.
    static func target(id: AgentID, mood: PetMood, sessionTarget: TerminalTarget?) -> TerminalTarget? {
        guard mood != .needsYou else { return nil }
        if case .herdrPane(let paneId) = id { return .herdr(paneId: paneId) }
        return sessionTarget
    }

    static func target(for member: FlockMember) -> TerminalTarget? {
        let sessions = SessionStore.shared.sortedSessions
        guard let id = SessionStore.shared.agents.first(where: { $0.id.raw == member.id })?.id else { return nil }
        let session = sessions.first { $0.id == member.id }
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
        await give(url, via: target(for: member))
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

/// Makes a flock creature a drop target for a screenshot. Its name well lights while a drop would land,
/// and the creature hops once when it takes one; Reduce Motion and Still keep the well and drop the hop.
struct ScreenDropTarget: ViewModifier {
    let member: FlockMember
    @Binding var targetId: String?
    @State private var isHopping = false
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .offset(y: isHopping ? -7 * panelScale : 0)
            .dropDestination(for: URL.self) { urls, _ in
                guard ExtensionID.screens.isOn(), let url = urls.first, url.isFileURL, ScreenHandoff.target(for: member) != nil else { return false }
                targetId = nil
                // The creature only hops once the terminal has taken the path.
                Task { @MainActor in
                    if await ScreenHandoff.give(url, to: member) { hop() }
                }
                return true
            } isTargeted: { isOver in
                if isOver, ExtensionID.screens.isOn(), ScreenHandoff.target(for: member) != nil {
                    targetId = member.id
                } else if targetId == member.id {
                    targetId = nil
                }
            }
    }

    private func hop() {
        guard let pop = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) else { return }
        withAnimation(pop) { isHopping = true }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(pop) { isHopping = false }
        }
    }
}
