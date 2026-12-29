import AppKit
import CoreText
import Observation

/// The store's list: every theme whole, so it can be shown before it is added, and the fingerprint of each of its files.
struct StoreIndex: Codable, Equatable, Sendable {
    struct FileInfo: Codable, Equatable, Sendable {
        var sha256: String
        var size: Int
    }

    struct Entry: Codable, Equatable, Sendable, Identifiable {
        var theme: ThemeFile
        var files: [String: FileInfo]
        var id: String { theme.id }
    }

    var format = ThemeFile.currentFormat
    var themes: [Entry]

    func entry(_ id: String) -> Entry? { themes.first { $0.id == id || $0.theme.aliases?.contains(id) == true } }

    /// The list as it was when this version was made, so the themes that once came with the app can be added offline.
    static let bundled: StoreIndex = Bundle.main.url(forResource: "store-themes", withExtension: "json")
        .flatMap { try? Data(contentsOf: $0) }
        .flatMap { try? JSONDecoder().decode(StoreIndex.self, from: $0) } ?? StoreIndex(themes: [])
}

/// The themes added on this Mac, one folder each in Application Support.
@Observable
@MainActor
final class ThemeLibrary {
    struct Installed: Identifiable {
        let file: ThemeFile
        let pack: ThemePack
        let receipt: Receipt
        var id: String { file.id }
    }

    /// Where a theme came from. Fonts are only used when the store vouched for them, and only while they still match.
    struct Receipt: Codable, Equatable {
        static let store = "store"
        static let fileName = ".receipt.json"
        var source: String
        var fingerprints: [String: String]
    }

    static let shared: ThemeLibrary = {
        // Tests and captures draw every theme there is, and never touch this Mac's own.
        guard NSClassFromString("XCTestCase") != nil || CaptureMode.isOn else { return ThemeLibrary() }
        let suite = UserDefaults(suiteName: "notchdeck-tests-theme-library") ?? .standard
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-tests-themes-\(ProcessInfo.processInfo.processIdentifier)")
        let library = ThemeLibrary(folder: folder, defaults: suite)
        for entry in StoreIndex.bundled.themes { try? library.addBundled(entry) }
        return library
    }()

    static var defaultFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("lazyNotch/Themes", isDirectory: true)
    }

    nonisolated deinit {}

    let folder: URL
    private(set) var installed: [Installed] = []
    var packs: [ThemePack] { installed.map(\.pack) }

    init(folder: URL = ThemeLibrary.defaultFolder, defaults: UserDefaults = .standard) {
        self.folder = folder
        reload()
        keepThemesInUse(defaults)
    }

    /// 0.35 moved fourteen themes out of the app. Whoever used one, or saved a theme made from one, keeps it without going online.
    private func keepThemesInUse(_ defaults: UserDefaults) {
        guard !defaults.bool(forKey: AppSettings.themesMovedKey) else { return }
        let picked = defaults.decoded(String.self, forKey: AppSettings.themePackIdKey) ?? defaults.string(forKey: AppSettings.themePackIdKey)
        let mixed = (defaults.decoded([ThemeMix].self, forKey: AppSettings.themeMixesKey) ?? []).map(\.packId)
        var failed = false
        for id in Set([picked].compactMap(\.self) + mixed) {
            guard let entry = StoreIndex.bundled.entry(id.lowercased()) else { continue }
            for entry in [entry] + [entry.theme.twin.flatMap(StoreIndex.bundled.entry)].compactMap(\.self) where !installed.contains(where: { $0.id == entry.id }) {
                do { try addBundled(entry) } catch { failed = true }
            }
        }
        // Tried again at the next start if the disk refused.
        if !failed { defaults.set(true, forKey: AppSettings.themesMovedKey) }
    }

    func reload() {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        installed = names.filter { !$0.hasPrefix(".") }.sorted().compactMap { name in
            guard let theme = try? read(folder.appendingPathComponent(name)), theme.id == name else { return nil }
            return theme
        }
    }

    private func read(_ dir: URL) throws -> Installed {
        let receipt = (try? Data(contentsOf: dir.appendingPathComponent(Receipt.fileName))).flatMap { try? JSONDecoder().decode(Receipt.self, from: $0) }
            ?? Receipt(source: "", fingerprints: [:])
        let files = try Self.files(in: dir)
        let (file, pack) = try ThemeCheck.pack(files)
        if receipt.source == Receipt.store {
            for name in file.fonts ?? [] {
                guard let data = files[name], receipt.fingerprints[name] == ThemeCheck.sha256(data) else { continue }
                CTFontManagerRegisterFontsForURL(dir.appendingPathComponent(name) as CFURL, .process, nil)
            }
        }
        return Installed(file: file, pack: pack, receipt: receipt)
    }

    /// The files a theme folder may hold; anything else in it (a preview, a readme) is left where it is.
    static func files(in dir: URL) throws -> [String: Data] {
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        var files: [String: Data] = [:]
        for name in names where !name.hasPrefix(".") {
            guard let limit = ThemeCheck.limit(for: name) else { continue }
            let url = dir.appendingPathComponent(name)
            let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values.isRegularFile == true else { continue }
            guard (values.fileSize ?? 0) <= limit else { throw ThemeProblem("\(name) is too large: \(limit / 1024) KB at most.") }
            files[name] = try Data(contentsOf: url)
        }
        return files.filter { name, _ in name == ThemeFile.fileName || Self.isUsed(name, by: files) }
    }

    /// Only what `theme.json` names, and licence texts, belong to the theme.
    private static func isUsed(_ name: String, by files: [String: Data]) -> Bool {
        guard let data = files[ThemeFile.fileName], let file = try? ThemeFile.decode(data) else { return false }
        return name == file.image || file.fonts?.contains(name) == true || name.hasSuffix(".txt")
    }

    // MARK: Adding and removing

    /// Puts a theme in its folder in one step, so a half-written one is never seen. Returns what was added.
    @discardableResult
    func add(_ files: [String: Data], source: String) throws -> ThemeFile {
        var files = files
        let (file, _) = try ThemeCheck.pack(files)
        if let clash = installed.first(where: { other in
            other.id != file.id && ([other.id] + other.pack.aliases).contains { ([file.id] + (file.aliases ?? [])).contains($0) }
        }) { throw ThemeProblem("\(clash.file.name) already uses that id.") }
        // A broken font file can harm the app that opens it, so only the store's reviewed ones are kept.
        if source != Receipt.store { for name in files.keys where ["ttf", "otf"].contains((name as NSString).pathExtension.lowercased()) { files[name] = nil } }

        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let staging = folder.appendingPathComponent(".adding-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: staging) }
        for (name, data) in files { try data.write(to: staging.appendingPathComponent(name)) }
        let receipt = Receipt(source: source, fingerprints: files.mapValues(ThemeCheck.sha256))
        try JSONEncoder().encode(receipt).write(to: staging.appendingPathComponent(Receipt.fileName))
        let place = folder.appendingPathComponent(file.id, isDirectory: true)
        if manager.fileExists(atPath: place.path) {
            _ = try manager.replaceItemAt(place, withItemAt: staging)
        } else {
            try manager.moveItem(at: staging, to: place)
        }
        reload()
        return file
    }

    /// Adds a theme from the store's list with files already fetched, each checked against its fingerprint first.
    @discardableResult
    func add(_ entry: StoreIndex.Entry, files: [String: Data]) throws -> ThemeFile {
        guard Set(files.keys) == Set(entry.files.keys) else { throw ThemeProblem("\(entry.theme.name): a file is missing.") }
        for (name, data) in files where data.count != entry.files[name]?.size || ThemeCheck.sha256(data) != entry.files[name]?.sha256 {
            throw ThemeProblem("\(entry.theme.name): \(name) isn't the file the store reviewed, so nothing was added.")
        }
        guard let data = files[ThemeFile.fileName], try ThemeFile.decode(data) == entry.theme else {
            throw ThemeProblem("\(entry.theme.name): the theme isn't the one in the store's list.")
        }
        return try add(files, source: Receipt.store)
    }

    /// Adds a theme that came with the app. It has no files besides `theme.json`.
    @discardableResult
    func addBundled(_ entry: StoreIndex.Entry) throws -> ThemeFile {
        try add([ThemeFile.fileName: entry.theme.encoded], source: Receipt.store)
    }

    func remove(_ id: String) throws {
        guard let theme = installed.first(where: { $0.id == id }) else { throw ThemeProblem("\"\(id)\" isn't added.") }
        try FileManager.default.removeItem(at: folder.appendingPathComponent(theme.id, isDirectory: true))
        reload()
    }

    /// The store's themes on this Mac that have a newer version in `index`.
    func updates(in index: StoreIndex) -> [StoreIndex.Entry] {
        installed.compactMap { theme in
            guard theme.receipt.source == Receipt.store, let entry = index.entry(theme.id), entry.id == theme.id,
                  entry.theme.version.compare(theme.file.version, options: .numeric) == .orderedDescending else { return nil }
            return entry
        }
    }
}
