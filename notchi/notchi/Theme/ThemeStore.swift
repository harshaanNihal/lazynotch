import Foundation
import Observation

@Observable
@MainActor
final class ThemeStore {
    static let shared: ThemeStore = {
        if NSClassFromString("XCTestCase") != nil {
            let suiteName = "notchdeck-tests-theme"
            let defaults = UserDefaults(suiteName: suiteName) ?? .standard
            defaults.removePersistentDomain(forName: suiteName)
            return ThemeStore(defaults: defaults, environment: [:])
        }
        return ThemeStore()
    }()

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    private let defaults: UserDefaults

    var packId: String {
        didSet {
            defaults.setEncoded(packId, forKey: AppSettings.themePackIdKey)
            recompute()
        }
    }

    var overrides: ThemeOverrides {
        didSet {
            defaults.setEncoded(overrides.isEmpty ? nil : overrides, forKey: AppSettings.themeOverridesKey)
            recompute()
        }
    }

    private(set) var resolved: ResolvedTheme

    init(
        defaults: UserDefaults = .standard,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        self.defaults = defaults
        let storedPackId = defaults.decoded(String.self, forKey: AppSettings.themePackIdKey)
            ?? defaults.string(forKey: AppSettings.themePackIdKey)
            ?? ThemePack.night.id
        let storedOverrides = defaults.decoded(ThemeOverrides.self, forKey: AppSettings.themeOverridesKey)
            ?? ThemeOverrides()

        let effectivePackId: String
        #if DEBUG
        if let envPackId = environment["NOTCHDECK_THEME"], !envPackId.isEmpty,
           let envPack = ThemePack.pack(id: envPackId) {
            effectivePackId = envPack.id
        } else {
            effectivePackId = storedPackId
        }
        #else
        effectivePackId = storedPackId
        #endif

        self.packId = effectivePackId
        self.overrides = storedOverrides
        let pack = ThemePack.pack(id: effectivePackId) ?? .night
        self.resolved = ResolvedTheme.resolve(pack: pack, overrides: storedOverrides)
    }

    func radius(_ base: CGFloat) -> CGFloat {
        resolved.corners.radius(base)
    }

    private func recompute() {
        let pack = ThemePack.pack(id: packId) ?? .night
        resolved = ResolvedTheme.resolve(pack: pack, overrides: overrides)
    }
}

@MainActor
func themedRadius(_ base: CGFloat) -> CGFloat {
    ThemeStore.shared.radius(base)
}
