import Foundation
import Observation

/// Which creature each agent draws and what faces wear, as saved with a theme. Off is the theme's own creature for everyone.
/// On without a choice for a slot is that agent's own mascot, except where the theme brings one, as it was before mascots
/// were a part of the theme.
struct ThemeMascots: Codable, Equatable, Sendable {
    var isOn = false
    var choices: [String: String] = [:]
    var accessory: String?
}

/// A pack plus the parts that were swapped, saved as a card in the Theme gallery ("My Night").
struct ThemeMix: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var packId: String
    var overrides: ThemeOverrides
    /// nil in themes saved before mascots were a part: applying one leaves the mascots alone.
    var mascots: ThemeMascots?
    /// nil in themes saved before sizes: applying one leaves the size alone.
    var size: PanelSize?

    var selection: ThemeSelection { ThemeSelection(packId: packId, overrides: overrides) }

    /// Whether a panel of this size is the saved one. A theme saved without a size, or a caller without one, doesn't ask.
    func fits(_ shown: PanelSize?) -> Bool { size == nil || shown == nil || size == shown }
}

@Observable
@MainActor
final class ThemeMixStore {
    static let shared: ThemeMixStore = {
        if NSClassFromString("XCTestCase") != nil {
            let suiteName = "notchdeck-tests-theme-mixes"
            let defaults = UserDefaults(suiteName: suiteName) ?? .standard
            defaults.removePersistentDomain(forName: suiteName)
            return ThemeMixStore(defaults: defaults)
        }
        return ThemeMixStore()
    }()

    nonisolated deinit {}

    private let defaults: UserDefaults
    private var stored: [ThemeMix]
    /// The ones that can be drawn: a mix whose theme was removed comes back when the theme does.
    var mixes: [ThemeMix] { stored.filter { ThemePack.pack(id: $0.packId) != nil } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.stored = (defaults.decoded([ThemeMix].self, forKey: AppSettings.themeMixesKey) ?? [])
            .map { mix in
                guard let pack = ThemePack.pack(id: mix.packId) else { return mix }
                var mix = mix
                // A pack's own window can change in an update, and what equals it now is no longer an edit.
                mix.overrides = mix.overrides.normalized(for: pack)
                return mix
            }
    }

    func mix(pack: ThemePack, overrides: ThemeOverrides, mascots: ThemeMascots? = nil, size: PanelSize? = nil) -> ThemeMix? {
        let same = mixes.filter { $0.packId == pack.id && $0.overrides == overrides && $0.fits(size) }
        guard let mascots else { return same.first }
        return same.first { $0.mascots == mascots } ?? same.first { $0.mascots == nil }
    }

    /// The saved theme that already holds all of this. One saved without mascots doesn't hold a picked mascot.
    func saved(pack: ThemePack, overrides: ThemeOverrides, mascots: ThemeMascots?, size: PanelSize? = nil) -> ThemeMix? {
        mixes.first {
            $0.packId == pack.id && $0.overrides == overrides && ($0.mascots ?? ThemeMascots()) == (mascots ?? ThemeMascots())
                && $0.fits(size)
        }
    }

    /// Saves the mix as "My Night", then "My Night 2". Returns nil when there is nothing to save or it is already saved.
    @discardableResult
    func save(pack: ThemePack, overrides: ThemeOverrides, mascots: ThemeMascots? = nil, size: PanelSize? = nil) -> ThemeMix? {
        let overrides = overrides.normalized(for: pack)
        guard !overrides.isEmpty || (mascots ?? ThemeMascots()) != ThemeMascots(),
              saved(pack: pack, overrides: overrides, mascots: mascots, size: size) == nil else { return nil }
        let base = String(localized: "My \(pack.displayName)")
        var name = base
        var n = 2
        while stored.contains(where: { $0.name == name }) {
            name = "\(base) \(n)"
            n += 1
        }
        let mix = ThemeMix(id: UUID().uuidString, name: name, packId: pack.id, overrides: overrides, mascots: mascots, size: size)
        stored.append(mix)
        persist()
        return mix
    }

    /// Removes the mix and returns it with its place, so an Undo can put it back.
    @discardableResult
    func delete(id: String) -> (mix: ThemeMix, index: Int)? {
        guard let index = stored.firstIndex(where: { $0.id == id }) else { return nil }
        let mix = stored.remove(at: index)
        persist()
        return (mix, index)
    }

    /// Puts a deleted mix back where it was. A mix that is already there is left alone.
    func restore(_ mix: ThemeMix, at index: Int) {
        guard !stored.contains(where: { $0.id == mix.id }) else { return }
        stored.insert(mix, at: min(index, stored.count))
        persist()
    }

    private func persist() { defaults.setEncoded(stored.isEmpty ? nil : stored, forKey: AppSettings.themeMixesKey) }
}
