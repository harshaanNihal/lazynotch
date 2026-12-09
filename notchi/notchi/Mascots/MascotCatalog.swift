import Foundation
import Observation

/// One drawable mascot. Everything under `Mascots/` is self-contained so it can become an add-on later.
enum MascotKind: String, CaseIterable, Identifiable, Sendable {
    case claude, codex, devin, gopherPixel, gopher2bit, ferris, bot, owl

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claude: String(localized: "Claude mascot")
        case .codex: String(localized: "Codex mascot")
        case .devin: String(localized: "Devin mascot")
        case .gopherPixel: String(localized: "Go gopher, pixel")
        case .gopher2bit: String(localized: "Go gopher, 2-bit")
        case .ferris: String(localized: "Ferris the crab")
        case .bot: String(localized: "Bot")
        case .owl: String(localized: "Owl")
        }
    }

    /// The upstream Notchi sheets, which carry their own amber "!" and bob.
    var upstreamFamily: String? {
        switch self {
        case .claude: "claude"
        case .codex: "codex"
        case .devin: "devin"
        default: nil
        }
    }
}

/// An agent family that can have its own mascot. Hooked and unhooked agents of one family share a slot.
enum MascotSlot: String, CaseIterable, Identifiable, Sendable {
    case claude, codex, devin, antigravity

    var id: String { rawValue }

    init(_ provider: AgentProvider) {
        switch provider {
        case .claude: self = .claude
        case .codex: self = .codex
        case .devin: self = .devin
        }
    }

    /// Maps a Herdr kind or a scanned process name; nil for agents without a slot.
    init?(agentName: String) {
        switch agentName.lowercased() {
        case "claude", "claude-code": self = .claude
        case "codex": self = .codex
        case "devin": self = .devin
        case "agy", "antigravity", "gemini": self = .antigravity
        default: return nil
        }
    }

    var displayName: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .devin: "Devin"
        case .antigravity: "Antigravity"
        }
    }

    var defaultKind: MascotKind {
        switch self {
        case .claude: .claude
        case .codex: .codex
        case .devin: .devin
        case .antigravity: .gopherPixel
        }
    }
}

/// What a slot's creature draws: an agent mascot, one of the theme avatar styles in the live palette, or the theme's own.
/// Stored as a raw string under the per-slot key: a `MascotKind` raw value, "avatar.<style>", or "theme".
enum MascotChoice: Equatable, Sendable {
    case mascot(MascotKind)
    case avatar(AvatarStyle)
    case theme

    private static let avatarPrefix = "avatar."

    init?(rawValue: String) {
        if rawValue == AppSettings.themeCreatureChoice {
            self = .theme
        } else if let kind = MascotKind(rawValue: rawValue) {
            self = .mascot(kind)
        } else if rawValue.hasPrefix(Self.avatarPrefix), let style = AvatarStyle(rawValue: String(rawValue.dropFirst(Self.avatarPrefix.count))) {
            self = .avatar(style)
        } else {
            return nil
        }
    }

    var rawValue: String {
        switch self {
        case .mascot(let kind): kind.rawValue
        case .avatar(let style): Self.avatarPrefix + style.rawValue
        case .theme: AppSettings.themeCreatureChoice
        }
    }
}

extension AppSettings {
    static let mascotsEnabledKey = "mascotsEnabled"
    /// Raw `MascotKind`, or `themeCreatureChoice`; absent means the provider's own mascot.
    static func mascotChoiceKey(for slot: MascotSlot) -> String { "mascot.\(slot.rawValue)" }
    static let themeCreatureChoice = "theme"
}

/// The Appearance › Mascots settings. Observable so a creature redraws the moment the choice changes.
@MainActor
@Observable
final class MascotSettings {
    static let shared = MascotSettings()

    private let defaults: UserDefaults
    private(set) var enabled: Bool
    private(set) var choices: [MascotSlot: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = Self.isEnabled(in: defaults)
        choices = Dictionary(uniqueKeysWithValues: MascotSlot.allCases.compactMap { slot in
            defaults.string(forKey: AppSettings.mascotChoiceKey(for: slot)).map { (slot, $0) }
        })
    }

    nonisolated static func isEnabled(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: AppSettings.mascotsEnabledKey) as? Bool ?? true
    }

    func setEnabled(_ value: Bool) {
        enabled = value
        defaults.set(value, forKey: AppSettings.mascotsEnabledKey)
    }

    func setChoice(_ choice: MascotChoice, for slot: MascotSlot) {
        choices[slot] = choice.rawValue
        defaults.set(choice.rawValue, forKey: AppSettings.mascotChoiceKey(for: slot))
    }

    func choice(for slot: MascotSlot) -> MascotChoice {
        guard enabled else { return .theme }
        return Self.resolve(choice: choices[slot], slot: slot)
    }

    /// The mascot a creature of this slot draws, or nil for an avatar.
    func kind(for slot: MascotSlot?) -> MascotKind? {
        guard let slot, case .mascot(let kind) = choice(for: slot) else { return nil }
        return kind
    }

    /// The theme avatar style this slot picked, or nil for a mascot or "Theme creature".
    func avatar(for slot: MascotSlot?) -> AvatarStyle? {
        guard let slot, case .avatar(let style) = choice(for: slot) else { return nil }
        return style
    }

    nonisolated static func resolve(choice: String?, slot: MascotSlot) -> MascotChoice {
        guard let choice else { return .mascot(slot.defaultKind) }
        return MascotChoice(rawValue: choice) ?? .theme
    }
}
