import Foundation
import Observation

/// One drawable mascot. Everything under `Extensions/Mascots/` is self-contained so it can become an add-on later.
enum MascotKind: String, CaseIterable, Identifiable, Sendable {
    case claude, codex, devin, gopherPixel, gopher2bit, ferris, bot, owl
    case faceOrb, faceCat, faceDog, faceHamster
    case crab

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
        case .faceOrb: String(localized: "Orb")
        case .faceCat: String(localized: "Cat")
        case .faceDog: String(localized: "Dog")
        case .faceHamster: String(localized: "Hamster")
        case .crab: String(localized: "Crab")
        }
    }

    /// The original project's sheets (see CREDITS.md), which carry their own amber "!" and bob.
    var upstreamFamily: String? {
        switch self {
        case .claude: "claude"
        case .codex: "codex"
        case .devin: "devin"
        default: nil
        }
    }

    var isFace: Bool {
        switch self {
        case .faceOrb, .faceCat, .faceDog, .faceHamster: true
        default: false
        }
    }

    /// The sheets draw their own amber "!" and bob, so the creature adds neither.
    var drawsOwnAlert: Bool { upstreamFamily != nil }
}

/// An agent family that can have its own mascot. Hooked and unhooked agents of one family share a slot.
enum MascotSlot: String, CaseIterable, Identifiable, Sendable {
    case claude, codex, devin, cursor, antigravity

    var id: String { rawValue }

    init(_ provider: AgentProvider) {
        switch provider {
        case .claude: self = .claude
        case .codex: self = .codex
        case .devin: self = .devin
        case .cursor: self = .cursor
        case .antigravity: self = .antigravity
        }
    }

    /// Maps a Herdr kind or a scanned process name; nil for agents without a slot.
    init?(agentName: String) {
        switch agentName.lowercased() {
        case "claude", "claude-code": self = .claude
        case "codex": self = .codex
        case "devin": self = .devin
        case "cursor", "cursor-agent": self = .cursor
        case "agy", "antigravity", "gemini": self = .antigravity
        default: return nil
        }
    }

    var displayName: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .devin: "Devin"
        case .cursor: "Cursor"
        case .antigravity: "Antigravity"
        }
    }

    var defaultKind: MascotKind {
        switch self {
        case .claude: .claude
        case .codex: .codex
        case .devin: .devin
        case .cursor: .bot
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
    /// Off: the 15pt closed-notch ear draws the theme creature, whose mood shows in its shape and colour. The flock and the pop keep mascots.
    static let mascotsInNotchKey = "mascotsInNotch"
    /// Raw `MascotKind`, or `themeCreatureChoice`; absent means the provider's own mascot.
    static func mascotChoiceKey(for slot: MascotSlot) -> String { "mascot.\(slot.rawValue)" }
    static let themeCreatureChoice = "theme"
    /// Raw `MascotAccessory`; absent means none.
    static let mascotAccessoryKey = "mascotAccessory"
}

/// The Appearance › Mascots settings. Observable so a creature redraws the moment the choice changes.
@MainActor
@Observable
final class MascotSettings {
    static let shared = MascotSettings()

    private let defaults: UserDefaults
    private(set) var enabled: Bool
    private(set) var inNotch: Bool
    private(set) var choices: [MascotSlot: String]
    private(set) var accessory: MascotAccessory?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = Self.isEnabled(in: defaults)
        inNotch = defaults.bool(forKey: AppSettings.mascotsInNotchKey)
        accessory = defaults.string(forKey: AppSettings.mascotAccessoryKey).flatMap(MascotAccessory.init)
        choices = Dictionary(uniqueKeysWithValues: MascotSlot.allCases.compactMap { slot in
            defaults.string(forKey: AppSettings.mascotChoiceKey(for: slot)).map { (slot, $0) }
        })
    }

    nonisolated static func isEnabled(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: AppSettings.mascotsEnabledKey) as? Bool ?? false
    }

    func setEnabled(_ value: Bool) {
        enabled = value
        defaults.set(value, forKey: AppSettings.mascotsEnabledKey)
    }

    func setInNotch(_ value: Bool) {
        inNotch = value
        defaults.set(value, forKey: AppSettings.mascotsInNotchKey)
    }

    func setChoice(_ choice: MascotChoice, for slot: MascotSlot) {
        choices[slot] = choice.rawValue
        defaults.set(choice.rawValue, forKey: AppSettings.mascotChoiceKey(for: slot))
    }

    func setAccessory(_ value: MascotAccessory?) {
        accessory = value
        defaults.set(value?.rawValue, forKey: AppSettings.mascotAccessoryKey)
    }

    /// What a face wears now. A theme's own face is bare while Mascots is off, where nobody could take the hat off.
    var worn: MascotAccessory? { enabled ? accessory : nil }

    /// The mascot a slot draws, picked or the theme's own; nil when it draws an avatar.
    func mascot(for slot: MascotSlot?, inNotch ear: Bool = false) -> MascotKind? {
        switch choice(for: slot, inNotch: ear) {
        case .mascot(let kind): kind
        case .theme: ThemeStore.shared.resolved.mascot
        case .avatar: nil
        }
    }

    /// The first face some slot wears; nil when no slot draws a face.
    var chosenFace: MascotKind? {
        MascotSlot.allCases.lazy.compactMap { slot in
            if case .mascot(let kind) = self.choice(for: slot), kind.isFace { kind } else { nil }
        }.first
    }

    /// What a creature of this slot draws; `.theme` when the slot is unknown or mascots are off.
    /// In the closed-notch ear a mascot also needs "Use in the notch"; a picked avatar style is the user's own choice and stays.
    /// A theme that brings its own mascot shows it until the user picks one for the slot.
    func choice(
        for slot: MascotSlot?, inNotch ear: Bool = false, themeMascot: MascotKind? = ThemeStore.shared.resolved.mascot
    ) -> MascotChoice {
        guard enabled, let slot else { return .theme }
        if choices[slot] == nil, themeMascot != nil { return .theme }
        let choice = Self.resolve(choice: choices[slot], slot: slot)
        if ear, !inNotch, case .mascot = choice { return .theme }
        return choice
    }

    nonisolated static func resolve(choice: String?, slot: MascotSlot) -> MascotChoice {
        guard let choice else { return .mascot(slot.defaultKind) }
        return MascotChoice(rawValue: choice) ?? .theme
    }
}
