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

    /// nil is "Theme creature".
    func setChoice(_ kind: MascotKind?, for slot: MascotSlot) {
        let raw = kind?.rawValue ?? AppSettings.themeCreatureChoice
        choices[slot] = raw
        defaults.set(raw, forKey: AppSettings.mascotChoiceKey(for: slot))
    }

    /// The mascot a creature of this slot draws, or nil for the theme's own avatar.
    func kind(for slot: MascotSlot?) -> MascotKind? {
        guard enabled, let slot else { return nil }
        return Self.resolve(choice: choices[slot], slot: slot)
    }

    nonisolated static func resolve(choice: String?, slot: MascotSlot) -> MascotKind? {
        guard let choice else { return slot.defaultKind }
        return MascotKind(rawValue: choice)
    }
}

/// Attribution the licences require; shown under "Credits" in Settings and repeated in the README.
enum MascotCredits {
    static let line = "Go gopher designed by Renee French, CC BY 4.0. Pixel gophers by Egon Elbre, CC0. Ferris the Rustacean by Karen Rustad Tölva, CC0. Claude, Codex and Devin mascots from Notchi by sk-ruban, GPL-3.0."
}
