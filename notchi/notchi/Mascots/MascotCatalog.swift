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

    static func defaultKind(for provider: AgentProvider) -> MascotKind {
        switch provider {
        case .claude: .claude
        case .codex: .codex
        case .devin: .devin
        }
    }
}

extension AppSettings {
    static let mascotsEnabledKey = "mascotsEnabled"
    /// Raw `MascotKind`, or `themeCreatureChoice`; absent means the provider's own mascot.
    static func mascotChoiceKey(for provider: AgentProvider) -> String { "mascot.\(provider.rawValue)" }
    static let themeCreatureChoice = "theme"
}

/// The Appearance › Mascots settings. Observable so a creature redraws the moment the choice changes.
@MainActor
@Observable
final class MascotSettings {
    static let shared = MascotSettings()

    private let defaults: UserDefaults
    private(set) var enabled: Bool
    private(set) var choices: [AgentProvider: String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = Self.isEnabled(in: defaults)
        choices = Dictionary(uniqueKeysWithValues: AgentProvider.allCases.compactMap { provider in
            defaults.string(forKey: AppSettings.mascotChoiceKey(for: provider)).map { (provider, $0) }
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
    func setChoice(_ kind: MascotKind?, for provider: AgentProvider) {
        let raw = kind?.rawValue ?? AppSettings.themeCreatureChoice
        choices[provider] = raw
        defaults.set(raw, forKey: AppSettings.mascotChoiceKey(for: provider))
    }

    /// The mascot a creature of this provider draws, or nil for the theme's own avatar.
    func kind(for provider: AgentProvider?) -> MascotKind? {
        guard enabled, let provider else { return nil }
        return Self.resolve(choice: choices[provider], provider: provider)
    }

    nonisolated static func resolve(choice: String?, provider: AgentProvider) -> MascotKind? {
        guard let choice else { return .defaultKind(for: provider) }
        return MascotKind(rawValue: choice)
    }
}

/// Attribution the licences require; shown under "Credits" in Settings and repeated in the README.
enum MascotCredits {
    static let line = "Go gopher designed by Renee French, CC BY 4.0. Pixel gophers by Egon Elbre, CC0. Ferris the Rustacean by Karen Rustad Tölva, CC0. Claude, Codex and Devin mascots from Notchi by sk-ruban, GPL-3.0."
}
