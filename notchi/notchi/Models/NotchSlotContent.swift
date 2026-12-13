import Foundation

enum NotchSlotContent: String, CaseIterable, Identifiable {
    case latest
    case ring
    case line
    case agenda
    case claude
    case codex
    case devin
    case nothing

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .latest: String(localized: "Latest agent")
        case .ring: String(localized: "Usage ring")
        case .line: String(localized: "Usage line")
        case .agenda: String(localized: "Focus & next meeting")
        case .claude: String(localized: "Claude")
        case .codex: String(localized: "Codex")
        case .devin: String(localized: "Devin")
        case .nothing: String(localized: "Nothing")
        }
    }

    var spriteProvider: AgentProvider? {
        switch self {
        case .claude: .claude
        case .codex: .codex
        case .devin: .devin
        case .nothing, .ring, .line, .agenda, .latest: nil
        }
    }

    var isSprite: Bool {
        switch self {
        case .latest, .claude, .codex, .devin: true
        case .nothing, .ring, .line, .agenda: false
        }
    }

    /// Whether the closed notch has any creature to show that an agent needs you.
    static func showsAgent(left: NotchSlotContent, right: NotchSlotContent) -> Bool {
        left.isSprite || right.isSprite
    }

    static func conflict(_ a: NotchSlotContent, _ b: NotchSlotContent) -> Bool {
        guard a != .nothing, b != .nothing else { return false }
        return a == b || (a.isSprite && b.isSprite && (a == .latest || b == .latest))
    }
}
