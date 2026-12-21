import XCTest
@testable import lazynotch

@MainActor
final class ThemeMixTests: XCTestCase {
    private func makeStore() -> (ThemeMixStore, UserDefaults) {
        let suite = "notchdeck-tests-theme-mix"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (ThemeMixStore(defaults: defaults), defaults)
    }

    func testSaveNamesAndDeduplicates() {
        let (store, _) = makeStore()
        XCTAssertNil(store.save(pack: .night, overrides: ThemeOverrides()))
        let first = store.save(pack: .night, overrides: ThemeOverrides(corners: .square))
        XCTAssertEqual(first?.name, "My Night")
        XCTAssertNil(store.save(pack: .night, overrides: ThemeOverrides(corners: .square)))
        XCTAssertEqual(store.save(pack: .night, overrides: ThemeOverrides(fontDesign: .serif))?.name, "My Night 2")
        XCTAssertEqual(store.mixes.count, 2)
    }

    func testApplyShowsTheMix() throws {
        let suite = "notchdeck-tests-theme-mix-apply"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let theme = ThemeStore(defaults: defaults, environment: [:], increaseContrast: false, systemIsDark: true)
        let (store, _) = makeStore()
        let mix = try XCTUnwrap(store.save(pack: .daylight, overrides: ThemeOverrides(fontDesign: .serif)))
        theme.apply(mix.selection)
        XCTAssertEqual(theme.currentPack.id, ThemePack.daylight.id)
        XCTAssertEqual(theme.overrides, mix.overrides)
        XCTAssertTrue(store.contains(pack: theme.currentPack, overrides: theme.overrides))
    }

    /// The gallery marks one card selected (the saved mix the shown theme equals) and the Customize header reads its name.
    func testActiveMixIsFoundByShownPackAndOverrides() throws {
        let (store, _) = makeStore()
        let mix = try XCTUnwrap(store.save(pack: .night, overrides: ThemeOverrides(corners: .square)))
        XCTAssertEqual(store.mix(pack: .night, overrides: mix.overrides)?.name, "My Night")
        XCTAssertNil(store.mix(pack: .night, overrides: ThemeOverrides()), "plain Night is no mix")
        XCTAssertNil(store.mix(pack: .lab, overrides: mix.overrides))
        store.delete(id: mix.id)
        XCTAssertNil(store.mix(pack: .night, overrides: mix.overrides))
    }

    func testDeleteAndReload() {
        let (store, defaults) = makeStore()
        let a = store.save(pack: .night, overrides: ThemeOverrides(corners: .square))!
        _ = store.save(pack: .lab, overrides: ThemeOverrides(motion: .still))
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes.count, 2)
        store.delete(id: a.id)
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes.map(\.packId), [ThemePack.lab.id])
        store.delete(id: store.mixes[0].id)
        XCTAssertNil(defaults.data(forKey: AppSettings.themeMixesKey))
    }

    func testDeleteCanBeUndoneInPlace() throws {
        let (store, defaults) = makeStore()
        let a = try XCTUnwrap(store.save(pack: .night, overrides: ThemeOverrides(corners: .square)))
        let b = try XCTUnwrap(store.save(pack: .lab, overrides: ThemeOverrides(motion: .still)))
        let gone = try XCTUnwrap(store.delete(id: a.id))
        XCTAssertEqual(store.mixes, [b])
        XCTAssertNil(store.delete(id: a.id), "a second delete finds nothing")
        store.restore(gone.mix, at: gone.index)
        XCTAssertEqual(store.mixes, [a, b])
        XCTAssertEqual(store.mix(pack: .night, overrides: a.overrides), a, "the selection matches the card again")
        store.restore(gone.mix, at: gone.index)
        XCTAssertEqual(store.mixes.count, 2, "restoring twice adds nothing")
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes, [a, b])
    }

    func testUnknownPackIsDroppedOnLoad() {
        let (store, defaults) = makeStore()
        defaults.setEncoded([
            ThemeMix(id: "1", name: "Gone", packId: "no-such-pack", overrides: ThemeOverrides(corners: .square)),
            ThemeMix(id: "2", name: "Kept", packId: "night", overrides: ThemeOverrides(corners: .square)),
        ], forKey: AppSettings.themeMixesKey)
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes.map(\.name), ["Kept"])
        _ = store
    }

    func testRowBodyHeightCoversMixIds() {
        let ids = ThemePack.allPacks.map(\.id) + ["mix-a"]
        let heights = [ids[ids.count - 1]: CGFloat(40), ids[ids.count - 2]: 30]
        XCTAssertEqual(ThemesSettingsView.rowBodyHeight(index: ids.count - 1, ids: ids, heights: heights), 40)
    }
}
