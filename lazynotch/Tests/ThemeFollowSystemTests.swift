import XCTest
@testable import lazynotch

@MainActor
final class ThemeFollowSystemTests: XCTestCase {
    private func makeStore(dark: Bool = true, env: [String: String] = [:]) -> (ThemeStore, UserDefaults) {
        let suite = "notchdeck-tests-theme-follow-system"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (ThemeStore(defaults: defaults, environment: env, increaseContrast: false, systemIsDark: dark, observesSystemAppearance: false), defaults)
    }

    func testTwinTableResolvesBothWaysWithOppositeLightness() {
        XCTAssertEqual(ThemeTwins.twin(of: .night)?.id, ThemePack.daylight.id)
    }

    func testFlipShowsTwinAndKeepsThePick() {
        let (store, _) = makeStore()
        store.setFollowsSystem(true)
        XCTAssertEqual(store.currentPack.id, ThemePack.night.id)
        store.systemAppearanceChanged(isDark: false)
        XCTAssertEqual(store.currentPack.id, ThemePack.daylight.id)
        XCTAssertEqual(store.packId, ThemePack.night.id)
        XCTAssertEqual(store.resolved.packId, ThemePack.daylight.id)
        store.systemAppearanceChanged(isDark: true)
        XCTAssertEqual(store.resolved.packId, ThemePack.night.id)
    }

    func testOffNeverFollows() {
        let (store, _) = makeStore()
        store.systemAppearanceChanged(isDark: false)
        XCTAssertEqual(store.currentPack.id, ThemePack.night.id)
    }

    func testTwinIsSeededWithoutColoursAndRoundTripKeepsBothSides() {
        let (store, _) = makeStore()
        var picked = ThemeOverrides(fontDesign: .serif)
        picked.setColour(.alive, "#ff00aa")
        store.overrides = picked
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)
        XCTAssertEqual(store.overrides.fontDesign, .serif)
        XCTAssertNil(store.overrides.colours)

        store.overrides.corners = .square
        store.overrides.accent = .lilac
        store.systemAppearanceChanged(isDark: true)
        XCTAssertEqual(store.overrides, picked)
        XCTAssertTrue(store.overrides.hasCustomAlive)

        store.systemAppearanceChanged(isDark: false)
        XCTAssertEqual(store.overrides.corners, .square)
        XCTAssertEqual(store.overrides.accent, .lilac)
    }

    func testResetOnTwinStaysEmptyAndDoesNotReseed() {
        let (store, _) = makeStore()
        store.overrides = ThemeOverrides(fontDesign: .serif)
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)
        store.overrides = ThemeOverrides()
        XCTAssertTrue(store.overrides.isEmpty)
    }

    func testSelectDiscardsTwinSlot() {
        let (store, _) = makeStore()
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)
        store.overrides.accent = .lilac
        store.select(.night)
        store.systemAppearanceChanged(isDark: true)
        store.systemAppearanceChanged(isDark: false)
        XCTAssertNil(store.overrides.accent)
    }

    func testSwitchingOffersUndoForEditsOnTheHalfThatIsHidden() {
        let (store, _) = makeStore()
        store.overrides = ThemeOverrides(colours: ["background": "#101010"])
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)   // Daylight shown, and colours don't cross over
        XCTAssertTrue(store.overrides.isEmpty)
        XCTAssertTrue(store.select(.lab))
    }

    func testRestoreBringsTheTwinsEditBack() {
        let (store, _) = makeStore()
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)   // Night picked, Daylight shown
        store.overrides.accent = .lilac
        let before = store.snapshot
        store.select(.lab)
        store.restore(before)
        XCTAssertEqual(store.packId, ThemePack.night.id)
        XCTAssertEqual(store.currentPack.id, ThemePack.daylight.id)
        XCTAssertEqual(store.overrides.accent, .lilac)
    }

    func testTurningFollowOffKeepsTheShownPack() {
        let (store, _) = makeStore()
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)
        store.overrides.accent = .lilac
        store.setFollowsSystem(false)
        XCTAssertEqual(store.packId, ThemePack.daylight.id)
        XCTAssertEqual(store.currentPack.id, ThemePack.daylight.id)
        XCTAssertEqual(store.overrides.accent, .lilac)
        // The old pick's edits wait on the other side.
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: true)
        XCTAssertEqual(store.currentPack.id, ThemePack.night.id)
    }

    func testPackWithoutTwinStaysPut() {
        let (store, _) = makeStore()
        store.select(.lab)
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)
        XCTAssertEqual(store.currentPack.id, ThemePack.lab.id)
        XCTAssertFalse(store.showsTwin)
    }

    func testEnvironmentPinDoesNotFollow() {
        let (store, _) = makeStore(env: ["NOTCHDECK_THEME": "night"])
        store.setFollowsSystem(true)
        store.systemAppearanceChanged(isDark: false)
        #if DEBUG
        XCTAssertFalse(store.followsSystem)
        XCTAssertEqual(store.currentPack.id, ThemePack.night.id)
        #endif
    }

    func testReloadKeepsToggleAndTwinSlot() {
        let (store, defaults) = makeStore(dark: false)
        store.setFollowsSystem(true)
        store.overrides.corners = .square
        let reloaded = ThemeStore(defaults: defaults, environment: [:], increaseContrast: false, systemIsDark: false)
        XCTAssertTrue(reloaded.followsSystem)
        XCTAssertEqual(reloaded.currentPack.id, ThemePack.daylight.id)
        XCTAssertEqual(reloaded.overrides.corners, .square)
        XCTAssertTrue(reloaded.selection.overrides.isEmpty)
    }
}
