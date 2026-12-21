import XCTest
@testable import lazynotch

@MainActor
final class ThemesGalleryTests: XCTestCase {
    private func makeStore() -> (ThemeStore, UserDefaults) {
        let suite = "notchdeck-tests-themes-gallery"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return (ThemeStore(defaults: defaults, environment: [:]), defaults)
    }

    func testBackActionPopsFromThemes() {
        XCTAssertEqual(SettingsScreen.backAction(for: [.appearance, .themes]), .popScreen)
    }

    func testSelectingPackPersistsAndClearsOverrides() {
        let (store, defaults) = makeStore()
        store.overrides = ThemeOverrides(accent: .lilac)
        XCTAssertTrue(store.select(.daylight))
        XCTAssertEqual(store.packId, ThemePack.daylight.id)
        XCTAssertTrue(store.overrides.isEmpty)
        XCTAssertEqual(store.resolved.packId, ThemePack.daylight.id)

        let reloaded = ThemeStore(defaults: defaults, environment: [:])
        XCTAssertEqual(reloaded.packId, ThemePack.daylight.id)
        XCTAssertTrue(reloaded.overrides.isEmpty)
        XCTAssertFalse(store.select(.night))
    }

    func testSwitchingPacksKeepsPersonalOverridesAndResetsPackBoundOnes() {
        let (store, _) = makeStore()
        store.select(.daylight)
        store.overrides = ThemeOverrides(avatar: .monogram, accent: .lilac, fontDesign: .serif, corners: .square, motion: .still, glow: .bright)
        XCTAssertTrue(store.select(.night))
        XCTAssertNil(store.overrides.avatar)
        XCTAssertNil(store.overrides.accent)
        XCTAssertEqual(store.overrides.fontDesign, .serif)
        XCTAssertEqual(store.overrides.corners, .square)
        XCTAssertEqual(store.overrides.motion, .still)
        XCTAssertEqual(store.overrides.glow, .bright)
        // Nothing pack-bound left to clear: no Undo prompt.
        XCTAssertFalse(store.select(.fern))
    }

    func testAnOverrideEqualToThePackValueIsStoredAsDefault() {
        let (store, _) = makeStore()
        store.overrides = ThemeOverrides(avatar: .glow, motion: .calm)
        XCTAssertNil(store.overrides.avatar)
        XCTAssertEqual(store.overrides.motion, .calm)
        store.overrides = ThemeOverrides(corners: .round)
        XCTAssertTrue(store.overrides.isEmpty)
    }

    func testPreviewColorsComeFromPassedPackNotGlobalStore() {
        for pack in ThemePack.allPacks {
            XCTAssertEqual(PetMood.working.color(in: pack.palette), pack.palette.aliveFill)
            XCTAssertEqual(PetMood.needsYou.color(in: pack.palette), pack.palette.needsYouFill)
        }
        XCTAssertNotEqual(
            PetMood.working.color(in: ThemePack.night.palette),
            PetMood.working.color(in: ThemePack.neoMirai.palette)
        )
    }
}
