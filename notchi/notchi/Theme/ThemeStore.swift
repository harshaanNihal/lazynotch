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
    /// Whether a pack's extension is on; the gallery and Match system appearance only use packs that are.
    /// `ThemePack.pack(id:)` still resolves every compiled pack, so a pick whose extension is off keeps rendering.
    let isPackOn: (String) -> Bool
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

    /// The overrides of the pack that is shown: the pick's, or the twin's own slot while "Match system appearance" shows the twin.
    var overrides: ThemeOverrides {
        get { showsTwin ? twinOverrides : selection.overrides }
        set {
            if showsTwin {
                twinSlot = newValue.normalized(for: currentPack)
            } else {
                selection.overrides = newValue.normalized(for: currentPack)
            }
        }
    }

    /// The pick and the twin's own slot, so Undo can bring both back.
    struct Snapshot: Equatable {
        var selection: ThemeSelection
        var twin: ThemeOverrides?
    }

    var snapshot: Snapshot { Snapshot(selection: selection, twin: twinSlot) }

    func restore(_ s: Snapshot) {
        apply(s.selection)
        if let t = s.twin { twinSlot = t }
    }

    func apply(_ selection: ThemeSelection) {
        isApplying = true
        twinSlot = nil
        self.selection = selection
        isApplying = false
        recompute()
    }
    private var isApplying = false

    /// Whether the shown pack follows the system's light/dark appearance.
    private(set) var followsSystem: Bool
    private(set) var systemIsDark: Bool
    /// The twin's own overrides; nil until the twin is first shown, when it is seeded from the pick.
    private var twinSlot: ThemeOverrides? {
        didSet {
            if persists, twinSlot != oldValue { defaults.setEncoded(twinSlot, forKey: AppSettings.themeTwinOverridesKey) }
            recompute()
        }
    }
    /// False while `NOTCHDECK_THEME` pins the pack.
    private var canFollow: Bool { persists }

    func setFollowsSystem(_ on: Bool) {
        guard canFollow, on != followsSystem else { return }
        if !on, let twin = shownTwin {
            // Off keeps what is on screen: the shown twin becomes the pick, and the old pick keeps its edits in the slot.
            let shown = ThemeSelection(packId: twin.id, overrides: twinOverrides), hidden = selection.overrides
            isApplying = true
            selection = shown
            twinSlot = hidden
            isApplying = false
        }
        followsSystem = on
        defaults.set(on, forKey: AppSettings.themeFollowsSystemKey)
        recompute()
    }

    func systemAppearanceChanged(isDark: Bool) {
        guard isDark != systemIsDark else { return }
        systemIsDark = isDark
        recompute()
    }

    static var currentSystemIsDark: Bool {
        NSApplication.shared.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    @ObservationIgnored private var appearanceObservation: NSKeyValueObservation?

    /// Mirrors System Settings > Accessibility > Display > Increase contrast.
    private(set) var increaseContrast: Bool

    private(set) var resolved: ResolvedTheme

    init(
        defaults: UserDefaults = .standard,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        increaseContrast: Bool = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast,
        systemIsDark: Bool = ThemeStore.currentSystemIsDark,
        observesSystemAppearance: Bool = true,
        isPackOn: @escaping (String) -> Bool = { ThemeExtension.isPackOn($0) }
    ) {
        self.defaults = defaults
        self.isPackOn = isPackOn
        self.increaseContrast = increaseContrast
        self.systemIsDark = systemIsDark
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
        self.followsSystem = persists && defaults.bool(forKey: AppSettings.themeFollowsSystemKey)
        self.twinSlot = persists ? defaults.decoded(ThemeOverrides.self, forKey: AppSettings.themeTwinOverridesKey) : nil
        self.resolved = .resolve(pack: .night, overrides: ThemeOverrides(), increaseContrast: increaseContrast)
        recompute()
        if observesSystemAppearance {
            // The app's own effective appearance is the one source: nothing sets NSApp.appearance, so it is the system's.
            appearanceObservation = NSApplication.shared.observe(\.effectiveAppearance) { [weak self] app, _ in
                let isDark = app.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                DispatchQueue.main.async { MainActor.assumeIsolated { self?.systemAppearanceChanged(isDark: isDark) } }
            }
        }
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
        // The twin is seeded once, the first time it shows, so a later edit of the pick never reaches it.
        if !isApplying, twinSlot == nil, showsTwin { twinSlot = twinOverrides; return }
        resolved = ResolvedTheme.resolve(pack: currentPack, overrides: overrides, increaseContrast: increaseContrast)
    }
}

extension ThemeStore {
    /// The pack the person picked; `currentPack` is the one shown, which differs only while following the system.
    var pickedPack: ThemePack { ThemePack.pack(id: packId) ?? .night }

    /// The packs the gallery offers: Night, Daylight and every pack whose extension is on.
    var galleryPacks: [ThemePack] { ThemePack.allPacks.filter { isPackOn($0.id) } }

    /// Saved mixes show only while their pack is on; the rest stay stored.
    func galleryMixes(_ mixes: [ThemeMix]) -> [ThemeMix] { mixes.filter { isPackOn($0.packId) } }

    /// The pick's twin when following the system, a twin exists and the pick's lightness differs from the system's.
    var showsTwin: Bool { shownTwin != nil }

    private var shownTwin: ThemePack? {
        guard followsSystem, let twin = ThemeTwins.twin(of: pickedPack), isPackOn(twin.id),
              ThemeTwins.isLight(pickedPack) == systemIsDark else { return nil }
        return twin
    }

    var currentPack: ThemePack { shownTwin ?? pickedPack }

    /// The twin's overrides: its own slot, or, until it is first edited, the pick's without colours.
    var twinOverrides: ThemeOverrides {
        guard let twin = shownTwin else { return selection.overrides }
        if let twinSlot { return twinSlot }
        var seed = selection.overrides
        seed.colours = nil
        return seed.normalized(for: twin)
    }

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
