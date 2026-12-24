import AppKit
import Darwin

/// The agent a spoken message is for, frozen when the hold starts.
nonisolated struct VoiceAgent: Equatable, Sendable {
    let key: ProviderSessionKey
    let name: String
    let isFinished: Bool
    let target: TerminalTarget
    let processId: Int?
    let processStartedAt: TimeInterval?
}

nonisolated enum VoiceAgentChoice: Equatable, Sendable {
    case agent(VoiceAgent)
    /// Why nothing can be sent, as shown to the user.
    case none(String)
}

/// Who can be spoken to. Sending presses Return, which in a permission prompt approves it, so only a Claude agent
/// that is sitting at its input box counts.
@MainActor
struct VoiceAgents {
    var all: [SessionData]
    var fleet: [SessionData]
    var selected: SessionData?
    var isPanelOpen: Bool
    var openHookless: String?
    var name: (SessionData) -> String
    var typesIntoITerm: Bool
    var tabsEnabled: Bool

    static var live: Self {
        let store = SessionStore.shared
        return Self(
            all: store.sortedSessions,
            fleet: store.fleetSessions,
            selected: store.selectedSession,
            isPanelOpen: NotchPanelManager.shared.isExpanded,
            openHookless: store.openHooklessAgent,
            name: { store.displaySessionLabel(for: $0) },
            typesIntoITerm: UserDefaults.standard.bool(forKey: VoiceStore.iTermKey),
            tabsEnabled: AppSettings.controlsTerminalTabs
        )
    }

    /// The agent open in the panel, and no other; with the panel closed, the first that can take text.
    func choose() -> VoiceAgentChoice {
        if isPanelOpen {
            if let openHookless { return .none(Self.cannot(openHookless)) }
            if let selected { return check(selected) }
        }
        let choices = fleet.lazy.map(check)
        return choices.first { if case .agent = $0 { true } else { false } }
            ?? choices.first
            ?? .none(String(localized: "No agent to send to"))
    }

    /// The same question about a session already chosen, asked again before anything is written.
    func check(key: ProviderSessionKey) -> VoiceAgentChoice {
        all.first { $0.sessionKey == key }.map(check) ?? .none(String(localized: "No agent to send to"))
    }

    func check(_ session: SessionData) -> VoiceAgentChoice {
        let name = name(session)
        let lifecycle = session.lifecycle
        guard session.isInteractive, session.capabilities.permissionPrompts else { return .none(Self.cannot(name)) }
        guard !lifecycle.isWaitingOnUser else {
            return .none(String(localized: "\(name) is waiting for an answer first"))
        }
        // A background helper can raise a permission prompt while its parent looks idle.
        guard !session.isProcessing, session.task == .idle || session.task == .sleeping, lifecycle.helpers.isEmpty else {
            return .none(String(localized: "\(name) is still working"))
        }
        guard !lifecycle.isUnconfirmed else {
            return .none(String(localized: "lazyNotch just started. Type to \(name) in its terminal once first"))
        }

        var target = TerminalBackends.replyTarget(for: session, among: all)
        if target == nil {
            // The iTerm2 route exists here only: `supportsReply`, the reply field and Screens don't have it.
            let resolve = { (other: SessionData) in
                TerminalBackends.target(herdrPaneId: other.herdrPaneId, terminal: other.terminal, tabsEnabled: tabsEnabled)
            }
            let resolved = resolve(session)
            switch resolved {
            case .iterm:
                guard typesIntoITerm else { return .none(String(localized: "Turn on iTerm2 in Voice typing settings")) }
                guard all.filter({ resolve($0) == resolved }).count == 1 else { return .none(Self.cannot(name)) }
                target = resolved
            case .herdr, .tmux, .wezterm:
                // A pane shared by several sessions.
                return .none(Self.cannot(name))
            case .kitty, .appleTerminal, .appOnly:
                return .none(String(localized: "Can't send to \(name). Works in Herdr, tmux and WezTerm"))
            }
        }
        guard let target else { return .none(Self.cannot(name)) }
        return .agent(VoiceAgent(
            key: session.sessionKey, name: name, isFinished: session.unseen != nil, target: target,
            processId: session.hostProcessId, processStartedAt: lifecycle.runtime.processStartedAt
        ))
    }

    private static func cannot(_ name: String) -> String {
        String(localized: "Can't send to \(name)")
    }
}
