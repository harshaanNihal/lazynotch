import Foundation

enum NotchSlotContent: String, CaseIterable, Identifiable {
    case latest
    case ring
    case line
    case agenda
    case claude
    case codex
    case devin
    case others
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
        case .others: String(localized: "Other agents", comment: "A choice for one side of the closed notch: up to four small creatures.")
        case .nothing: String(localized: "Nothing")
        }
    }

    var spriteProvider: AgentProvider? {
        switch self {
        case .claude: .claude
        case .codex: .codex
        case .devin: .devin
        case .nothing, .ring, .line, .agenda, .latest, .others: nil
        }
    }

    var isSprite: Bool {
        switch self {
        case .latest, .claude, .codex, .devin: true
        case .nothing, .ring, .line, .agenda, .others: false
        }
    }

    /// What the right side shows: the stored choice, else the theme's own (the focus-card layout puts the other agents on the right).
    static func right(_ raw: String?, layout: PanelLayout) -> NotchSlotContent {
        raw.flatMap(Self.init(rawValue:)) ?? (layout == .focusCard ? .others : .ring)
    }

    @MainActor
    static func right(_ raw: String?) -> NotchSlotContent { right(raw, layout: ThemeStore.shared.resolved.layout) }

    static func conflict(_ a: NotchSlotContent, _ b: NotchSlotContent) -> Bool {
        guard a != .nothing, b != .nothing else { return false }
        return a == b || (a.isSprite && b.isSprite && (a == .latest || b == .latest))
    }
}
