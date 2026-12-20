import Foundation
import Observation

/// A pack plus a set of Customize picks, saved as a card in the Theme gallery ("My Night").
struct ThemeMix: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var packId: String
    var overrides: ThemeOverrides

    var selection: ThemeSelection { ThemeSelection(packId: packId, overrides: overrides) }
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
    private(set) var mixes: [ThemeMix]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // A mix whose pack is gone (a removed or renamed pack) can't be drawn, so it is dropped.
        self.mixes = (defaults.decoded([ThemeMix].self, forKey: AppSettings.themeMixesKey) ?? [])
            .filter { ThemePack.pack(id: $0.packId) != nil }
    }

    func mix(pack: ThemePack, overrides: ThemeOverrides) -> ThemeMix? {
        mixes.first { $0.packId == pack.id && $0.overrides == overrides }
    }

    func contains(pack: ThemePack, overrides: ThemeOverrides) -> Bool {
        mix(pack: pack, overrides: overrides) != nil
    }

    /// Saves the mix as "My Night", then "My Night 2". Returns nil when there is nothing to save or it is already saved.
    @discardableResult
    func save(pack: ThemePack, overrides: ThemeOverrides) -> ThemeMix? {
        let overrides = overrides.normalized(for: pack)
        guard !overrides.isEmpty, !contains(pack: pack, overrides: overrides) else { return nil }
        let base = String(localized: "My \(pack.displayName)")
        var name = base
        var n = 2
        while mixes.contains(where: { $0.name == name }) {
            name = "\(base) \(n)"
            n += 1
        }
        let mix = ThemeMix(id: UUID().uuidString, name: name, packId: pack.id, overrides: overrides)
        mixes.append(mix)
        persist()
        return mix
    }

    /// Removes the mix and returns it with its place, so an Undo can put it back.
    @discardableResult
    func delete(id: String) -> (mix: ThemeMix, index: Int)? {
        guard let index = mixes.firstIndex(where: { $0.id == id }) else { return nil }
        let mix = mixes.remove(at: index)
        persist()
        return (mix, index)
    }

    /// Puts a deleted mix back where it was. A mix that is already there is left alone.
    func restore(_ mix: ThemeMix, at index: Int) {
        guard !mixes.contains(where: { $0.id == mix.id }) else { return }
        mixes.insert(mix, at: min(index, mixes.count))
        persist()
    }

    private func persist() { defaults.setEncoded(mixes.isEmpty ? nil : mixes, forKey: AppSettings.themeMixesKey) }
}
