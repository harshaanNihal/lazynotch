import Foundation

/// The plugins on this Mac, one folder each in Application Support, with what was agreed to when each was added.
struct PluginLibrary {
    struct Installed: Identifiable, Equatable {
        let file: PluginFile
        let code: String
        var receipt: Receipt
        var id: String { file.id }
        /// Off when its files or needs aren't the ones agreed to.
        var isOn: Bool { receipt.isOn }
    }

    struct Receipt: Codable, Equatable {
        static let fileName = ".receipt.json", store = "store"
        var agreed: PluginFile.Needs
        var fingerprints: [String: String]
        var isOn: Bool
        /// `store`, or nil for one from a folder: only the store's are offered its updates.
        var source: String?
    }

    static var defaultFolder: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("lazyNotch/Plugins", isDirectory: true)
    }

    var folder = defaultFolder

    func installed() -> [Installed] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { !$0.hasPrefix(".") }.sorted().compactMap { name in
            let dir = folder.appendingPathComponent(name, isDirectory: true)
            guard let files = try? Self.files(in: dir), let (file, code) = try? PluginFile.read(files), file.id == name,
                  let data = try? Data(contentsOf: dir.appendingPathComponent(Receipt.fileName)), var receipt = try? JSONDecoder().decode(Receipt.self, from: data) else { return nil }
            if receipt.agreed != file.needs || receipt.fingerprints != files.mapValues(ThemeCheck.sha256) { receipt.isOn = false }
            return Installed(file: file, code: code, receipt: receipt)
        }
    }

    /// Only the two files; anything else in the folder is never read.
    static func files(in dir: URL) throws -> [String: Data] {
        var files: [String: Data] = [:]
        for name in [PluginFile.fileName, PluginFile.codeName] {
            let url = dir.appendingPathComponent(name)
            guard let facts = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]), facts.isRegularFile == true else { throw ThemeProblem("There is no \(name).") }
            guard (facts.fileSize ?? 0) <= PluginFile.maxCodeBytes else { throw ThemeProblem("\(name) is too large.") }
            files[name] = try Data(contentsOf: url)
        }
        return files
    }

    /// Newer versions of the plugins that came from the store.
    func updates(in entries: [PluginIndex.Entry]) -> [PluginIndex.Entry] {
        let mine = installed()
        return entries.filter { entry in mine.contains { $0.id == entry.id && $0.receipt.source == Receipt.store && entry.plugin.isNewer(than: $0.file) } }
    }

    /// True when `entry` may do no more than was agreed to for the one here.
    func isAgreed(_ entry: PluginIndex.Entry) -> Bool {
        installed().first { $0.id == entry.id }?.receipt.agreed.covers(entry.plugin.needs) == true
    }

    /// Call it only after someone agreed to the plugin's needs. It is on from here, unless it was here and off.
    @discardableResult
    func add(_ files: [String: Data], source: String? = nil, isUpdate: Bool = false) throws -> PluginFile {
        let (file, _) = try PluginFile.read(files)
        let old = installed().first { $0.id == file.id }
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let staging = folder.appendingPathComponent(".adding-\(UUID().uuidString)", isDirectory: true)
        try manager.createDirectory(at: staging, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: staging) }
        let kept = files.filter { [PluginFile.fileName, PluginFile.codeName].contains($0.key) }
        for (name, data) in kept { try data.write(to: staging.appendingPathComponent(name)) }
        try write(Receipt(agreed: file.needs, fingerprints: kept.mapValues(ThemeCheck.sha256), isOn: !isUpdate || old?.isOn == true, source: source), in: staging)
        let place = folder.appendingPathComponent(file.id, isDirectory: true)
        if manager.fileExists(atPath: place.path) { _ = try manager.replaceItemAt(place, withItemAt: staging) } else { try manager.moveItem(at: staging, to: place) }
        // Another maker's plugin of the same name doesn't get to read what the last one kept.
        if let old, old.receipt.source != source { try? manager.removeItem(at: memoryURL(file.id)) }
        return file
    }

    func set(_ id: String, on: Bool) throws {
        guard let plugin = installed().first(where: { $0.id == id }) else { throw ThemeProblem("\"\(id)\" isn't added.") }
        var receipt = plugin.receipt
        receipt.isOn = on
        let dir = folder.appendingPathComponent(id, isDirectory: true)
        let prints = try Self.files(in: dir).mapValues(ThemeCheck.sha256)
        guard !on || (receipt.agreed == plugin.file.needs && receipt.fingerprints == prints) else {
            throw ThemeProblem("\(plugin.file.name) changed since you added it. Add it again.")
        }
        try write(receipt, in: dir)
    }

    /// With what it remembered.
    func remove(_ id: String) throws {
        guard ThemeCheck.isUsableId(id), installed().contains(where: { $0.id == id }) else { throw ThemeProblem("\"\(id)\" isn't added.") }
        try FileManager.default.removeItem(at: folder.appendingPathComponent(id, isDirectory: true))
        try? FileManager.default.removeItem(at: memoryURL(id))
    }

    private func write(_ receipt: Receipt, in dir: URL) throws {
        try JSONEncoder().encode(receipt).write(to: dir.appendingPathComponent(Receipt.fileName), options: .atomic)
    }

    // MARK: What a plugin remembers

    struct Memory: Codable, Equatable {
        var state = "{}"
        var items: [PluginItem] = []
        var ranAt: Date?
        var again: Double?

        func isDue(_ now: Date) -> Bool {
            guard let ranAt else { return true }
            return again.map { now >= ranAt.addingTimeInterval($0 * 60) } ?? false
        }
    }

    private func memoryURL(_ id: String) -> URL { folder.appendingPathComponent(".memory-\(id).json") }
    func memory(_ id: String) -> Memory { (try? Data(contentsOf: memoryURL(id))).flatMap { try? JSONDecoder().decode(Memory.self, from: $0) } ?? Memory() }
    func remember(_ memory: Memory, for id: String) { try? JSONEncoder().encode(memory).write(to: memoryURL(id), options: .atomic) }
}
