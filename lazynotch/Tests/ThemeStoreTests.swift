import ImageIO
import SwiftUI
import XCTest
@testable import lazynotch

/// Adding, using, updating and removing themes, and everything that must be refused. Works in temporary folders only.
@MainActor
final class ThemeStoreTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private var suite = ""
    private var library: ThemeLibrary!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("theme-store-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        suite = "theme-store-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
        library = ThemeLibrary(folder: root.appendingPathComponent("Themes"), defaults: defaults)
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: root)
    }

    private func theme(_ id: String = "my-own", version: String = "1.0.0", _ change: (inout ThemeFile) -> Void = { _ in }) -> ThemeFile {
        var file = ThemeFile(id: id, name: "My Own", version: version, author: "Someone", licence: "MIT", scheme: .dark,
                             colours: ["ground": "#101418", "ink": "#e8edf2", "alive": "#7cc7e8"])
        change(&file)
        return file
    }

    /// A store on this Mac, holding `themes`.
    private func makeStore(_ themes: [ThemeFile]) throws {
        let store = root.appendingPathComponent("store")
        for theme in themes {
            let dir = store.appendingPathComponent("themes/\(theme.id)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try theme.encoded.write(to: dir.appendingPathComponent("theme.json"))
        }
        let index = try ThemeCommand.index(of: store.appendingPathComponent("themes"))
        try JSONEncoder().encode(index).write(to: store.appendingPathComponent("index.json"))
        defaults.set(store.absoluteString, forKey: AppSettings.themeStoreURLKey)
    }

    @discardableResult
    private func command(_ words: String...) async throws -> String {
        var lines: [String] = []
        try await ThemeCommand.run(words, library: library, defaults: defaults) { lines.append($0) }
        return lines.joined(separator: "\n")
    }

    private func assertRefused(_ words: String..., saying part: String, line: UInt = #line) async {
        do {
            try await ThemeCommand.run(words, library: library, defaults: defaults) { _ in }
            XCTFail("not refused", line: line)
        } catch { XCTAssertTrue(error.localizedDescription.contains(part), error.localizedDescription, line: line) }
    }

    func testAddUseUpdateRemoveWithTheCommand() async throws {
        try makeStore([theme()])
        let found = try await command("search", "own")
        XCTAssertTrue(found.contains("my-own"))
        try await command("add", "my-own")
        XCTAssertEqual(library.installed.map(\.id), ["my-own"])
        try await command("use", "my-own")
        XCTAssertEqual(defaults.decoded(String.self, forKey: AppSettings.themePackIdKey), "my-own")
        try makeStore([theme(version: "1.10.0")])
        let updated = try await command("update")
        XCTAssertTrue(updated.contains("1.10.0"), updated)
        let again = try await command("update")
        XCTAssertEqual(again, "Everything is up to date.")
        try await command("remove", "my-own")
        XCTAssertTrue(library.installed.isEmpty)
        XCTAssertEqual(defaults.decoded(String.self, forKey: AppSettings.themePackIdKey), "night")
        await assertRefused("remove", "night", saying: "comes with lazyNotch")
        await assertRefused("add", "nothing", saying: "isn't in the store")
    }

    func testTheMovedThemesCanBeAddedWithoutTheStore() async throws {
        defaults.set(root.appendingPathComponent("nowhere").absoluteString, forKey: AppSettings.themeStoreURLKey)
        let added = try await command("add", "velvet")
        XCTAssertTrue(added.contains("can't be reached"), added)
        XCTAssertEqual(library.installed.map(\.id), ["linen", "velvet"])
        await assertRefused("add", "my-own", saying: "can't be reached")
        await assertRefused("update", saying: "can't be reached")
    }

    func testAddingBringsTheTwin() async throws {
        let light = theme("my-light") { $0.scheme = .light; $0.twin = "my-own"; $0.colours = ["ground": "#f4f4f0", "ink": "#1a1a18", "alive": "#2d6a4f"] }
        try makeStore([theme { $0.twin = "my-light" }, light])
        try await command("add", "my-own")
        XCTAssertEqual(library.installed.map(\.id), ["my-light", "my-own"])
    }

    func testChangedOversizedAndBrokenFilesAreRefused() async throws {
        try makeStore([theme()])
        let place = root.appendingPathComponent("store/themes/my-own/theme.json")
        try theme { $0.name = "Not Reviewed" }.encoded.write(to: place)
        await assertRefused("add", "my-own", saying: "isn't the file the store reviewed")
        try Data(count: ThemeCheck.maxThemeBytes + 1).write(to: place)
        await assertRefused("add", "my-own", saying: "too large")
        try FileManager.default.removeItem(at: place)
        await assertRefused("add", "my-own", saying: "isn't there")
        XCTAssertTrue(library.installed.isEmpty)
        XCTAssertEqual((try? FileManager.default.contentsOfDirectory(atPath: library.folder.path)) ?? [], [], "nothing half-written is left")

        XCTAssertThrowsError(try library.add([ThemeFile.fileName: Data("{".utf8)], source: "folder"))
        for (part, file) in [
            ("comes with lazyNotch", theme("night")), ("usable id", theme("../evil")), ("usable id", theme("Upper")),
            ("isn't a colour a theme can set", theme { $0.colours["needsYou"] = "#ffffff" }), ("must look like", theme { $0.colours["ink"] = "white" }),
            ("version", theme(version: "one")), ("creature", theme { $0.creature = "dragon" }), ("newer lazyNotch", theme { $0.format = 99 }),
            ("isn't a picture", theme { $0.image = "wall.png" }),
        ] {
            XCTAssertThrowsError(try library.add([ThemeFile.fileName: file.encoded], source: "folder"), part) {
                XCTAssertTrue($0.localizedDescription.contains(part), $0.localizedDescription)
            }
        }
        XCTAssertThrowsError(try library.add([ThemeFile.fileName: theme().encoded, "run.sh": Data()], source: "folder"))
        XCTAssertNil(ThemeCheck.limit(for: "../theme.json"))
        XCTAssertNil(ThemeCheck.limit(for: ".receipt.json"))
    }

    func testTheStoresListRefusesUnusedFilesAndChangesWithoutANewVersion() async throws {
        try makeStore([theme()])
        let store = root.appendingPathComponent("store"), dir = store.appendingPathComponent("themes/my-own")
        try await command("index", store.path)
        try theme { $0.colours["alive"] = "#8fd18f" }.encoded.write(to: dir.appendingPathComponent("theme.json"))
        await assertRefused("index", store.path, saying: "version above 1.0.0")
        try theme(version: "1.0.1") { $0.colours["alive"] = "#8fd18f" }.encoded.write(to: dir.appendingPathComponent("theme.json"))
        try await command("index", store.path)
        try Data("hi".utf8).write(to: dir.appendingPathComponent("run.sh"))
        await assertRefused("index", store.path, saying: "run.sh")
    }

    func testFontsFromOutsideTheStoreAreLeftOut() throws {
        let file = theme { $0.fonts = ["Face.ttf"] }
        let files = [ThemeFile.fileName: file.encoded, "Face.ttf": try Data(contentsOf: XCTUnwrap(Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil)?.first))]
        try library.add(files, source: "folder")
        let font = library.folder.appendingPathComponent("my-own/Face.ttf")
        XCTAssertFalse(FileManager.default.fileExists(atPath: font.path))
        try library.add(files, source: ThemeLibrary.Receipt.store)
        XCTAssertTrue(FileManager.default.fileExists(atPath: font.path))
    }

    func testAHugePictureAndAFakeFontAreRefused() throws {
        // 20,000 × 20,000 px of nothing: a small file that would unpack to more than a gigabyte.
        let data = NSMutableData()
        let context = try XCTUnwrap(CGContext(data: nil, width: 20_000, height: 20_000, bitsPerComponent: 8, bytesPerRow: 20_000, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0))
        let target = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(target, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(target))
        XCTAssertLessThan(data.length, ThemeCheck.maxImageBytes)
        XCTAssertNil(ThemeCheck.picture(data as Data))
        XCTAssertThrowsError(try library.add([ThemeFile.fileName: theme { $0.fonts = ["Face.ttf"] }.encoded, "Face.ttf": Data([1, 2, 3])], source: ThemeLibrary.Receipt.store))
    }

    func testAStoreCantLeadOutsideItsFolder() async throws {
        try makeStore([theme()])
        let list = root.appendingPathComponent("store/index.json")
        let text = try String(contentsOf: list, encoding: .utf8).replacingOccurrences(of: "\"my-own\"", with: "\"../../secret\"")
        try text.write(to: list, atomically: true, encoding: .utf8)
        let found = try await command("search")
        XCTAssertEqual(found, "Nothing found.")
    }

    func testAddingOfflineNeverGoesBackAVersion() async throws {
        try makeStore([theme("velvet", version: "1.2.0")])
        try await command("add", "velvet")
        defaults.set(root.appendingPathComponent("nowhere").absoluteString, forKey: AppSettings.themeStoreURLKey)
        try await command("add", "velvet")
        XCTAssertEqual(library.installed.first { $0.id == "velvet" }?.file.version, "1.2.0")
    }

    func testTheCheckNamesWhatIsHardToRead() throws {
        XCTAssertEqual(try ThemeCheck.problems([ThemeFile.fileName: theme().encoded]), [])
        let dim = try ThemeCheck.problems([ThemeFile.fileName: theme { $0.colours["inkSecondary"] = "#30363c" }.encoded])
        XCTAssertTrue(dim.contains { $0.hasPrefix("inkSecondary is hard to read") }, "\(dim)")
        for role in ["alive", "aliveInk", "bandAlive"] {
            XCTAssertThrowsError(try ThemeCheck.problems([ThemeFile.fileName: theme { $0.colours[role] = ThemePalette.needsYouAmber.hexString }.encoded]), role) {
                XCTAssertTrue($0.localizedDescription.contains("amber"), role)
            }
        }
    }

    func testANewThemePassesItsOwnCheck() throws {
        for scheme in [ThemeFile.Scheme.dark, .light] {
            let file = theme {
                $0.scheme = scheme
                if scheme == .light { $0.colours = ["ground": "#f4f4f0", "ink": "#1a1a18", "alive": "#2d6a4f"] }
            }
            for backdrop in ThemeBackdrop.allCases {
                let worst = ThemeCheck.worstContrast(.resolve(pack: try file.pack(), overrides: ThemeOverrides(backdrop: backdrop)))
                XCTAssertGreaterThanOrEqual(worst.ratio, 4.5, "\(scheme) \(backdrop) \(worst.ink)")
            }
        }
    }

    // MARK: Updating from 0.34

    func testAMovedThemeInUseIsKeptOffline() throws {
        defaults.removeObject(forKey: AppSettings.themesMovedKey)
        defaults.setEncoded("velvet", forKey: AppSettings.themePackIdKey)
        defaults.setEncoded([ThemeMix(id: "mix-1", name: "Mine", packId: "fern", overrides: ThemeOverrides())], forKey: AppSettings.themeMixesKey)
        let kept = ThemeLibrary(folder: root.appendingPathComponent("Kept"), defaults: defaults)
        XCTAssertEqual(kept.installed.map(\.id), ["fern", "linen", "velvet"])
        try kept.remove("fern")
        let next = ThemeLibrary(folder: kept.folder, defaults: defaults)
        XCTAssertEqual(next.installed.map(\.id), ["linen", "velvet"], "a removed theme doesn't come back at the next start")
        XCTAssertTrue(library.installed.isEmpty, "whoever used none of them gets none")
    }

    func testAllFourteenMovedThemesAreBundledAndPassTheStoresCheck() throws {
        XCTAssertEqual(StoreIndex.bundled.themes.count, 14)
        for entry in StoreIndex.bundled.themes {
            let data = entry.theme.encoded
            XCTAssertEqual(ThemeCheck.sha256(data), entry.files[ThemeFile.fileName]?.sha256, entry.id)
            XCTAssertEqual(try ThemeCheck.problems([ThemeFile.fileName: data]), [], entry.id)
        }
    }

    // MARK: Links and the command

    func testALinkMeansAFolder() throws {
        func folder(_ link: String) throws -> String { try ThemeStoreClient.folder(for: XCTUnwrap(URL(string: link))).absoluteString }
        XCTAssertEqual(try folder("https://github.com/someone/themes/tree/main/fern"), "https://raw.githubusercontent.com/someone/themes/main/fern/")
        XCTAssertEqual(try folder("https://github.com/someone/fern"), "https://raw.githubusercontent.com/someone/fern/HEAD/")
        XCTAssertEqual(try folder("https://example.com/fern/theme.json"), "https://example.com/fern/")
        XCTAssertThrowsError(try folder("http://example.com/fern"))
    }

    func testTheCommandIsInstalledWithoutReplacingSomeoneElses() throws {
        let bin = root.appendingPathComponent("bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        let place = try CommandLineTool.install(program: URL(fileURLWithPath: "/Applications/It's Here.app/x"), in: [bin])
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: place.path))
        XCTAssertTrue(try String(contentsOf: place, encoding: .utf8).contains("'/Applications/It'\\''s Here.app/x' \"$@\""))
        XCTAssertEqual(CommandLineTool.installed(in: [bin]), place)
        try CommandLineTool.install(program: URL(fileURLWithPath: "/new"), in: [bin])
        try "#!/bin/sh\necho mine\n".write(to: place, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try CommandLineTool.install(program: URL(fileURLWithPath: "/new"), in: [bin]))
        XCTAssertNil(CommandLineTool.installed(in: [bin]))
    }
}
