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
        XCTAssertNotNil(store.mix(pack: theme.currentPack, overrides: theme.overrides))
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

    func testWindowAndBackgroundAreParts() {
        let mixed = ThemeOverrides(layout: .moment, backdrop: .stars)
        let theme = ResolvedTheme.resolve(pack: .night, overrides: mixed)
        XCTAssertEqual(theme.layout, .moment)
        XCTAssertNotNil(theme.backdrop)
        XCTAssertNil(ResolvedTheme.resolve(pack: .fern, overrides: ThemeOverrides(backdrop: .plain)).backdrop)
        XCTAssertNil(ResolvedTheme.resolve(pack: .night, overrides: mixed, increaseContrast: true).backdrop)

        XCTAssertTrue(ThemeOverrides(layout: .focusCard, backdrop: .plain).normalized(for: .night).isEmpty, "the preset's own parts are no change")
        // A look belongs to the Moments window, whichever theme it is in.
        XCTAssertEqual(ThemeOverrides(look: .dense, layout: .moment).normalized(for: .night).look, .dense)
        XCTAssertNil(ThemeOverrides(look: .dense, layout: .standard).normalized(for: .clawdius).look)
    }

    func testThemesSavedBeforeThePartsExistedStillLoad() throws {
        let old = Data(#"[{"id":"1","name":"My Night","packId":"night","overrides":{"corners":"square"}}]"#.utf8)
        let mix = try XCTUnwrap(JSONDecoder().decode([ThemeMix].self, from: old).first)
        XCTAssertEqual(mix.overrides, ThemeOverrides(corners: .square))
        XCTAssertNil(mix.mascots)
    }

    func testMascotsAreSavedWithTheTheme() throws {
        let (store, defaults) = makeStore()
        let cats = ThemeMascots(isOn: true, choices: ["claude": "faceCat"], accessory: "crown")
        XCTAssertNil(store.save(pack: .night, overrides: ThemeOverrides(), mascots: ThemeMascots()), "nothing was mixed")
        let mix = try XCTUnwrap(store.save(pack: .night, overrides: ThemeOverrides(), mascots: cats))
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes, [mix])
        XCTAssertEqual(store.mix(pack: .night, overrides: ThemeOverrides(), mascots: cats), mix)
        XCTAssertNil(store.mix(pack: .night, overrides: ThemeOverrides(), mascots: ThemeMascots()))
        XCTAssertNotNil(store.save(pack: .night, overrides: ThemeOverrides(), mascots: ThemeMascots(accessory: "crown")), "a hat alone is worth saving")
    }

    func testAnOldSavedThemeDoesNotBlockSavingItsMascots() {
        let (store, _) = makeStore()
        let square = ThemeOverrides(corners: .square), owls = ThemeMascots(isOn: true, choices: ["claude": "owl"])
        let old = store.save(pack: .night, overrides: square)
        XCTAssertNil(store.save(pack: .night, overrides: square, mascots: ThemeMascots()), "the same look")
        XCTAssertEqual(store.mix(pack: .night, overrides: square, mascots: owls), old, "it says nothing about mascots, so it still reads as in use")
        let new = store.save(pack: .night, overrides: square, mascots: owls)
        XCTAssertEqual(new?.name, "My Night 2")
        XCTAssertEqual(store.mix(pack: .night, overrides: square, mascots: owls), new)
    }

    func testRowBodyHeightCoversMixIds() {
        let ids = ThemePack.allPacks.map(\.id) + ["mix-a"]
        let heights = [ids[ids.count - 1]: CGFloat(40), ids[ids.count - 2]: 30]
        XCTAssertEqual(ThemesSettingsView.rowBodyHeight(index: ids.count - 1, ids: ids, heights: heights), 40)
    }

    func testAnotherSizeIsNotTheSavedTheme() throws {
        let square = ThemeOverrides(corners: .square)
        let (store, _) = makeStore()
        let large = try XCTUnwrap(store.save(pack: .night, overrides: square, size: .large))
        XCTAssertEqual(store.saved(pack: .night, overrides: square, mascots: nil, size: .large), large)
        XCTAssertNil(store.mix(pack: .night, overrides: square, size: .normal))
        XCTAssertEqual(store.save(pack: .night, overrides: square, size: .normal)?.name, "My Night 2")
    }

    /// Night's own window became the focus card, so a saved pick of it is no edit any more.
    func testAStoredPickOfWhatIsNowTheThemesOwnIsNoEdit() {
        let (_, defaults) = makeStore()
        defaults.setEncoded(ThemeOverrides(layout: .focusCard), forKey: AppSettings.themeOverridesKey)
        defaults.setEncoded([ThemeMix(id: "a", name: "My Night", packId: "night", overrides: ThemeOverrides(corners: .square, layout: .focusCard))], forKey: AppSettings.themeMixesKey)
        XCTAssertTrue(ThemeStore(defaults: defaults, environment: [:], observesSystemAppearance: false).overrides.isEmpty)
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes.first?.overrides, ThemeOverrides(corners: .square))
    }
}
