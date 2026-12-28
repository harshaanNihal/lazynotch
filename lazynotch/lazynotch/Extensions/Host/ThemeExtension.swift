import Foundation

/// A theme extension: one or more packs that ship together (a dark/light pair always ships as one).
/// Night and Daylight are core and never listed here. Its shown name comes from its packs' names.
nonisolated struct ThemeExtension: Identifiable, Sendable {
    let id: String
    let packIds: [String]
    /// The project whose look the packs follow, named and linked in the list; lazyNotch is not affiliated with it.
    var inspiration: URL? = nil

    var key: String { "extension.theme.\(id)" }

    func isOn(in defaults: UserDefaults = .standard) -> Bool { defaults.bool(forKey: key) }

    static let corePackIds: Set<String> = ["night", "daylight"]

    static let all: [ThemeExtension] = [
        ThemeExtension(id: "minimal-mono", packIds: ["minimal-mono"]),
        ThemeExtension(id: "neo-mirai", packIds: ["neo-mirai"]),
        ThemeExtension(id: "lab", packIds: ["lab"]),
        ThemeExtension(id: "fern", packIds: ["fern"]),
        ThemeExtension(id: "velvet-linen", packIds: ["velvet", "linen"]),
        ThemeExtension(id: "phosphor", packIds: ["phosphor"]),
        ThemeExtension(id: "constellation", packIds: ["constellation"]),
        ThemeExtension(id: "sticker", packIds: ["sticker"]),
        ThemeExtension(id: "volt", packIds: ["volt-brutal", "volt-paper"]),
        ThemeExtension(id: "swiss", packIds: ["swiss-signal", "swiss-carbon"]),
        ThemeExtension(id: "prism-quartz", packIds: ["prism", "quartz"]),
        ThemeExtension(id: "omarchy", packIds: ["omarchy"], inspiration: URL(string: "https://github.com/GNSB/omarchy-agent-notch")),
        ThemeExtension(id: "clawdius", packIds: ["clawdius", "clawdius-light"], inspiration: URL(string: "https://github.com/cybercivizen/omarchy-clawdius")),
    ]

    static func owning(packId: String) -> ThemeExtension? { all.first { $0.packIds.contains(packId) } }

    /// Whether a pack may show in the gallery: core packs always, extension packs while their extension is on.
    static func isPackOn(_ packId: String, in defaults: UserDefaults = .standard) -> Bool {
        corePackIds.contains(packId) || (owning(packId: packId)?.isOn(in: defaults) ?? false)
    }
}
