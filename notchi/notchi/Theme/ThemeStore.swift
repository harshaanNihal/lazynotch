import AppKit
import Foundation
import Observation

struct ThemeSelection: Equatable, Sendable {
    var packId: String
    var overrides: ThemeOverrides
}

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
    /// False when `NOTCHDECK_THEME` drove the selection (DEBUG captures), so nothing is written back to defaults.
    private let persists: Bool

    /// The pack and its overrides change together, so `resolved` never holds a theme the user did not choose.
    private(set) var selection: ThemeSelection {
        didSet {
            if persists, selection.packId != oldValue.packId {
                defaults.setEncoded(selection.packId, forKey: AppSettings.themePackIdKey)
            }
            if persists, selection.overrides != oldValue.overrides {
                defaults.setEncoded(selection.overrides.isEmpty ? nil : selection.overrides, forKey: AppSettings.themeOverridesKey)
            }
            recompute()
        }
    }

    var packId: String {
        get { selection.packId }
        set { selection.packId = newValue }
    }

    var overrides: ThemeOverrides {
        get { selection.overrides }
        set { selection.overrides = newValue.normalized(for: currentPack) }
    }

    func apply(_ selection: ThemeSelection) { self.selection = selection }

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
        let effectiveOverrides: ThemeOverrides
        #if DEBUG
        if let envPackId = environment["NOTCHDECK_THEME"], !envPackId.isEmpty,
           let envPack = ThemePack.pack(id: envPackId) {
            effectivePackId = envPack.id
            // Captures set their own overrides with `NOTCHDECK_THEME_OVERRIDES` (JSON); stored ones never apply.
            effectiveOverrides = environment["NOTCHDECK_THEME_OVERRIDES"]
                .flatMap { try? JSONDecoder().decode(ThemeOverrides.self, from: Data($0.utf8)) }
                ?? ThemeOverrides()
            self.persists = false
        } else {
            effectivePackId = storedPackId
            effectiveOverrides = storedOverrides
            self.persists = true
        }
        #else
        effectivePackId = storedPackId
        effectiveOverrides = storedOverrides
        self.persists = true
        #endif

        self.selection = ThemeSelection(packId: effectivePackId, overrides: effectiveOverrides)
        let pack = ThemePack.pack(id: effectivePackId) ?? .night
        self.resolved = ResolvedTheme.resolve(pack: pack, overrides: effectiveOverrides, increaseContrast: increaseContrast)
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
        resolved = ResolvedTheme.resolve(pack: currentPack, overrides: overrides, increaseContrast: increaseContrast)
    }
}

extension ThemeStore {
    var currentPack: ThemePack { ThemePack.pack(id: packId) ?? .night }

    /// Switches pack. Font, Motion, Glow and Corners are about the person, so they stay; the Avatar, Accent and
    /// colour picks are tuned to one pack and reset. Returns whether any of those were cleared.
    @discardableResult
    func select(_ pack: ThemePack) -> Bool {
        var kept = ThemeOverrides()
        kept.fontDesign = overrides.fontDesign
        kept.motion = overrides.motion
        kept.glow = overrides.glow
        kept.corners = overrides.corners
        let clearedPackBound = overrides.avatar != nil || overrides.accent != nil || !(overrides.colours?.isEmpty ?? true)
        apply(ThemeSelection(packId: pack.id, overrides: kept.normalized(for: pack)))
        return clearedPackBound
    }
}

@MainActor
func themedRadius(_ base: CGFloat) -> CGFloat {
    ThemeStore.shared.radius(base)
}
