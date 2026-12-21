import XCTest
@testable import lazynotch

@MainActor
final class ExtensionPresetTests: XCTestCase {
    private func run(_ preset: ExtensionPreset, dispatchAvailable: Bool = true) -> (features: [ExtensionID: Bool], themes: [String: Bool]) {
        var features: [ExtensionID: Bool] = [:]
        var themes: [String: Bool] = [:]
        let catalog = ExtensionID.allCases.map { id in
            FeatureExtension(id: id, name: "", summary: "", symbol: "", isAvailable: { id != .dispatch || dispatchAvailable })
        }
        preset.apply(catalog: catalog, setFeature: { features[$0] = $1 }, setTheme: { themes[$0.id] = $1 })
        return (features, themes)
    }

    func testEverythingTurnsEveryExtensionOn() {
        let result = run(.everything)
        XCTAssertEqual(result.features.count, ExtensionID.allCases.count)
        XCTAssertTrue(result.features.values.allSatisfy { $0 })
        XCTAssertEqual(result.themes.count, ThemeExtension.all.count)
        XCTAssertTrue(result.themes.values.allSatisfy { $0 })
    }

    func testEverythingLeavesDispatchOffWhereItCannotRun() {
        XCTAssertEqual(run(.everything, dispatchAvailable: false).features[.dispatch], false)
    }

    func testMinimalTurnsEveryExtensionOff() {
        let result = run(.minimal)
        XCTAssertEqual(result.features.count, ExtensionID.allCases.count)
        XCTAssertTrue(result.features.values.allSatisfy { !$0 })
        XCTAssertTrue(result.themes.values.allSatisfy { !$0 })
    }

    func testPresetsWriteOnlyExtensionKeys() {
        let suite = "com.lazynotch.app.tests.preset.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: AppSettings.showLyricsKey)
        ExtensionPreset.everything.apply(
            catalog: Extensions.all.map { var f = $0; f.activate = {}; f.deactivate = {}; return f },
            setFeature: { Extensions.set($0, on: $1, in: defaults, catalog: []) },
            setTheme: { defaults.set($1, forKey: $0.key) }
        )
        XCTAssertFalse(defaults.bool(forKey: AppSettings.showLyricsKey))
        let written = Set(defaults.persistentDomain(forName: suite)?.keys.map { $0 } ?? []).subtracting([AppSettings.showLyricsKey])
        let expected = Set(ExtensionID.allCases.map(\.key)).union(ThemeExtension.all.map(\.key))
        XCTAssertTrue(written.isSubset(of: expected))
    }
}
