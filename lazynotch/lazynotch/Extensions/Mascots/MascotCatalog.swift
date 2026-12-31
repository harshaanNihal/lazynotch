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
    case claude, codex, devin, cursor, opencode, copilot, antigravity

    var id: String { rawValue }

    init(_ provider: AgentProvider) {
        switch provider {
        case .claude: self = .claude
        case .codex: self = .codex
        case .devin: self = .devin
        case .cursor: self = .cursor
        case .opencode: self = .opencode
        case .copilot: self = .copilot
        case .gemini, .antigravity: self = .antigravity
        }
    }

    /// Maps a Herdr kind or a scanned process name; nil for agents without a slot.
    init?(agentName: String) {
        switch agentName.lowercased() {
        case "claude", "claude-code": self = .claude
        case "codex": self = .codex
        case "devin": self = .devin
        case "cursor", "cursor-agent": self = .cursor
        case "opencode": self = .opencode
        case "copilot": self = .copilot
        case "agy", "antigravity", "gemini": self = .antigravity
        default: return nil
        }
    }

    /// What to call a Herdr kind or a scanned process. Agents that share a creature or have none keep their own name.
    static func displayName(forAgent name: String) -> String {
        switch name.lowercased() {
        case "gemini": "Gemini CLI"
        case "copilot": "Copilot CLI"
        default: Self(agentName: name)?.displayName ?? name
        }
    }

    var displayName: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .devin: "Devin"
        case .cursor: "Cursor"
        case .opencode: "OpenCode"
        case .copilot: "Copilot"
        case .antigravity: "Antigravity"
        }
    }

    var defaultKind: MascotKind {
        switch self {
        case .claude: .claude
        case .codex: .codex
        case .devin: .devin
        case .cursor, .opencode, .copilot: .bot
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
    static let keepMascotsKey = "themeKeepsMascots"
}

/// The Mascots part of Theme › Mix your own. Observable so a creature redraws the moment the choice changes.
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
        joinNewSlots()
    }

    /// Agents added since the choices were saved join a choice that was made for everyone.
    private func joinNewSlots() {
        let added: [MascotSlot] = [.opencode, .copilot]
        let saved = MascotSlot.allCases.filter { !added.contains($0) }.map { choices[$0] }
        guard let first = saved[0], saved.allSatisfy({ $0 == first }) else { return }
        for slot in added where choices[slot] == nil { choices[slot] = first }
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

    var worn: MascotAccessory? { accessory }

    /// Picking another preset leaves the mascots as they are.
    var keepsOnPreset: Bool {
        get { access(keyPath: \.keepsOnPreset); return defaults.object(forKey: AppSettings.keepMascotsKey) as? Bool ?? true }
        set { withMutation(keyPath: \.keepsOnPreset) { defaults.set(newValue, forKey: AppSettings.keepMascotsKey) } }
    }

    /// One agent's creature. The first pick leaves the other agents on the theme's creature, where they were.
    func pick(_ choice: MascotChoice, for slot: MascotSlot) {
        turnOn()
        setChoice(choice, for: slot)
    }

    /// The same creature for every agent; the theme's own hands the choice back to the theme.
    func pickForEveryone(_ choice: MascotChoice) {
        guard choice != .theme else { return restore(ThemeMascots(accessory: accessory?.rawValue)) }
        turnOn()
        MascotSlot.allCases.forEach { setChoice(choice, for: $0) }
    }

    /// Claude's mascot for Claude, Codex's for Codex, and so on.
    func pickEachItsOwn() {
        turnOn()
        MascotSlot.allCases.forEach { setChoice(.mascot($0.defaultKind), for: $0) }
    }

    private func turnOn() {
        guard !enabled else { return }
        MascotSlot.allCases.forEach { setChoice(.theme, for: $0) }
        setEnabled(true)
        if defaults.object(forKey: AppSettings.mascotsInNotchKey) == nil { setInNotch(true) }
    }

    /// What every agent draws when they all draw the same; nil when they differ.
    var everyone: MascotChoice? {
        let all = MascotSlot.allCases.map { choice(for: $0) }
        return all.allSatisfy { $0 == all[0] } ? all[0] : nil
    }

    var isEachItsOwn: Bool { MascotSlot.allCases.allSatisfy { choice(for: $0) == .mascot($0.defaultKind) } }

    /// What a saved theme keeps: the stored picks as they are.
    var snapshot: ThemeMascots {
        let isTheme = MascotSlot.allCases.allSatisfy { choices[$0] == MascotChoice.theme.rawValue }
        guard enabled, !isTheme else { return ThemeMascots(accessory: accessory?.rawValue) }
        return ThemeMascots(isOn: true, choices: Dictionary(uniqueKeysWithValues: choices.map { ($0.key.rawValue, $0.value) }), accessory: accessory?.rawValue)
    }

    func restore(_ saved: ThemeMascots) {
        for slot in MascotSlot.allCases {
            choices[slot] = saved.choices[slot.rawValue]
            defaults.set(saved.choices[slot.rawValue], forKey: AppSettings.mascotChoiceKey(for: slot))
        }
        joinNewSlots()
        setEnabled(saved.isOn)
        setAccessory(saved.accessory.flatMap(MascotAccessory.init))
    }

    /// `theme` drawing what `slot` draws, for a preview that isn't the live theme.
    func applied(to theme: ResolvedTheme, slot: MascotSlot) -> ResolvedTheme {
        switch choice(for: slot, themeMascot: theme.mascot) {
        case .theme: return theme
        case .avatar(let style): return theme.withAvatar(style)
        case .mascot(let kind):
            var theme = theme
            theme.creature = nil
            theme.mascot = kind
            return theme
        }
    }

    /// The mascot a slot draws, picked or the theme's own; nil when it draws an avatar.
    func mascot(for slot: MascotSlot?, inNotch ear: Bool = false) -> MascotKind? {
        switch choice(for: slot, inNotch: ear) {
        case .mascot(let kind): kind
        case .theme: ThemeStore.shared.resolved.mascot
        case .avatar: nil
        }
    }

    /// The first face some slot draws, picked or the theme's own; nil when none does.
    var chosenFace: MascotKind? {
        MascotSlot.allCases.lazy.compactMap { self.mascot(for: $0) }.first { $0.isFace }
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
