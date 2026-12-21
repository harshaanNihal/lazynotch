import XCTest
@testable import lazynotch

@MainActor
final class ThemeExtensionsTests: XCTestCase {
    private var defaults: UserDefaults!
    private var mixes: ThemeMixStore!

    override func setUp() {
        let suite = "notchdeck-tests-theme-extensions"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        mixes = ThemeMixStore(defaults: defaults)
    }

    private func makeStore(on: Set<String>? = nil, dark: Bool = true) -> ThemeStore {
        let isOn: (String) -> Bool = { [defaults] id in on?.contains(id) ?? ThemeExtension.isPackOn(id, in: defaults!) }
        return ThemeStore(defaults: defaults, environment: [:], increaseContrast: false, systemIsDark: dark,
                          observesSystemAppearance: false, isPackOn: isOn)
    }

    private var velvetLinen: ThemeExtension { ThemeExtension.owning(packId: "velvet")! }

    func testGalleryShowsOnlyPacksThatAreOn() {
        XCTAssertEqual(makeStore(on: ["night", "daylight"]).galleryPacks.map(\.id), ["night", "daylight"])
        XCTAssertEqual(makeStore(on: ["night", "daylight", "lab"]).galleryPacks.map(\.id), ["night", "daylight", "lab"])
        let store = makeStore()
        XCTAssertEqual(store.galleryPacks.map(\.id), ["night", "daylight"])
        ThemeExtensions.setOn(velvetLinen, true, defaults: defaults, store: store, mixes: mixes)
        XCTAssertEqual(store.galleryPacks.map(\.id), ["night", "daylight", "velvet", "linen"])
    }

    func testMixesHideWhileTheirPackIsOffAndReturnWhenOn() {
        mixes.save(pack: .lab, overrides: ThemeOverrides(fontDesign: .serif))
        mixes.save(pack: .night, overrides: ThemeOverrides(corners: .square))
        XCTAssertEqual(makeStore(on: ["night", "daylight"]).galleryMixes(mixes.mixes).map(\.packId), ["night"])
        XCTAssertEqual(makeStore(on: ["night", "lab"]).galleryMixes(mixes.mixes).map(\.packId), ["lab", "night"])
    }

    func testStoredMixOfAnOffPackIsNotDroppedOnLoad() {
        mixes.save(pack: .lab, overrides: ThemeOverrides(fontDesign: .serif))
        XCTAssertEqual(ThemeMixStore(defaults: defaults).mixes.map(\.packId), ["lab"])
    }

    func testTurningOffThePickKeepsItsEditsAsAMixAndSelectsNight() {
        let lab = ThemeExtension.owning(packId: "lab")!
        ThemeExtensions.setOn(lab, true, defaults: defaults, store: makeStore(), mixes: mixes)
        let store = makeStore()
        store.select(.lab)
        store.overrides = ThemeOverrides(fontDesign: .serif)
        ThemeExtensions.setOn(lab, false, defaults: defaults, store: store, mixes: mixes)
        XCTAssertEqual(store.packId, "night")
        XCTAssertTrue(store.overrides.fontDesign == .serif)
        XCTAssertEqual(mixes.mixes.map(\.name), ["My Lab"])
        XCTAssertFalse(lab.isOn(in: defaults))
        // Off again with the same edits does not duplicate the mix.
        store.select(.lab)
        store.overrides = ThemeOverrides(fontDesign: .serif)
        ThemeExtensions.setOn(lab, false, defaults: defaults, store: store, mixes: mixes)
        XCTAssertEqual(mixes.mixes.count, 1)
    }

    func testTurningOffALightPickSelectsDaylight() {
        let store = makeStore(on: ["night", "daylight", "linen", "velvet"])
        store.select(.linen)
        ThemeExtensions.setOn(velvetLinen, false, defaults: defaults, store: store, mixes: mixes)
        XCTAssertEqual(store.packId, "daylight")
        XCTAssertTrue(mixes.mixes.isEmpty, "no edits, no mix")
    }

    func testTurningOffAnotherExtensionLeavesThePick() {
        let store = makeStore(on: ["night", "daylight", "lab", "fern"])
        store.select(.lab)
        ThemeExtensions.setOn(ThemeExtension.owning(packId: "fern")!, false, defaults: defaults, store: store, mixes: mixes)
        XCTAssertEqual(store.packId, "lab")
    }

    func testAPickWhoseExtensionIsOffStillRendersAndTheGalleryShowsNoSelection() {
        defaults.setEncoded("lab", forKey: AppSettings.themePackIdKey)
        let store = makeStore()
        XCTAssertEqual(store.currentPack.id, "lab")
        XCTAssertFalse(store.galleryPacks.contains { $0.id == store.currentPack.id })
    }

    func testFollowSystemNeverSwapsToAPackThatIsOff() {
        let store = makeStore(on: ["night", "velvet"], dark: false)
        store.select(.velvet)
        store.setFollowsSystem(true)
        XCTAssertFalse(store.showsTwin)
        XCTAssertEqual(store.currentPack.id, "velvet")
    }

    func testEveryExtensionShipsItsTwinsAndCoreArePaired() {
        for ext in ThemeExtension.all {
            for id in ext.packIds {
                let pack = ThemePack.pack(id: id)!
                if let twin = pack.twinId { XCTAssertTrue(ext.packIds.contains(twin), "\(id) twin \(twin) is outside \(ext.id)") }
            }
        }
        XCTAssertEqual(ThemePack.night.twinId, "daylight")
        XCTAssertEqual(ThemePack.daylight.twinId, "night")
        XCTAssertEqual(Set(ThemeExtension.all.flatMap(\.packIds)).union(ThemeExtension.corePackIds), Set(ThemePack.allPacks.map(\.id)))
    }
}
