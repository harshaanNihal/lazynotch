import AppKit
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
            return ThemeStore(defaults: defaults, environment: [:], increaseContrast: false)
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

    /// Mirrors System Settings > Accessibility > Display > Increase contrast.
    private(set) var increaseContrast: Bool

    private(set) var resolved: ResolvedTheme

    init(
        defaults: UserDefaults = .standard,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        increaseContrast: Bool = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    ) {
        self.defaults = defaults
        self.increaseContrast = increaseContrast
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
        self.resolved = ResolvedTheme.resolve(pack: pack, overrides: storedOverrides, increaseContrast: increaseContrast)
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let enabled = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
                if enabled != self.increaseContrast {
                    self.increaseContrast = enabled
                    self.recompute()
                }
            }
        }
    }

    func radius(_ base: CGFloat) -> CGFloat {
        resolved.corners.radius(base)
    }

    private func recompute() {
        let pack = ThemePack.pack(id: packId) ?? .night
        resolved = ResolvedTheme.resolve(pack: pack, overrides: overrides, increaseContrast: increaseContrast)
    }
}

extension ThemeStore {
    var currentPack: ThemePack { ThemePack.pack(id: packId) ?? .night }

    /// Switches pack and drops per-element customizations; returns whether any were cleared.
    @discardableResult
    func select(_ pack: ThemePack) -> Bool {
        let hadOverrides = !overrides.isEmpty
        overrides = ThemeOverrides()
        packId = pack.id
        return hadOverrides
    }
}

@MainActor
func themedRadius(_ base: CGFloat) -> CGFloat {
    ThemeStore.shared.radius(base)
}
