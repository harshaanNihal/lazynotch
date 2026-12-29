@testable import lazynotch

/// The themes that live in the store, by name. `ThemeLibrary.shared` holds all of them in tests.
@MainActor
extension ThemePack {
    static var neoMirai: ThemePack { pack(id: "neo-mirai")! }
    static var lab: ThemePack { pack(id: "lab")! }
    static var fern: ThemePack { pack(id: "fern")! }
    static var velvet: ThemePack { pack(id: "velvet")! }
    static var linen: ThemePack { pack(id: "linen")! }
    static var phosphor: ThemePack { pack(id: "phosphor")! }
    static var constellation: ThemePack { pack(id: "constellation")! }
    static var sticker: ThemePack { pack(id: "sticker")! }
    static var voltBrutal: ThemePack { pack(id: "volt-brutal")! }
    static var voltPaper: ThemePack { pack(id: "volt-paper")! }
    static var swissSignal: ThemePack { pack(id: "swiss-signal")! }
    static var swissCarbon: ThemePack { pack(id: "swiss-carbon")! }
    static var prism: ThemePack { pack(id: "prism")! }
    static var quartz: ThemePack { pack(id: "quartz")! }
}
