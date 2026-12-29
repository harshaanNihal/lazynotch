import Foundation

/// The store's plugins: `plugins.json`, beside its list of themes.
nonisolated struct PluginIndex: Codable, Equatable, Sendable {
    static let fileName = "plugins.json"

    struct Entry: Codable, Equatable, Sendable, Identifiable {
        var plugin: PluginFile
        /// The fingerprint of each file, as reviewed.
        var sha256: [String: String]
        var id: String { plugin.id }
    }

    var format = PluginFile.currentFormat
    var plugins: [Entry]

    /// For the store's own repository: checks every plugin in `folder`, against the list as it was.
    static func make(of folder: URL, before: PluginIndex?) throws -> PluginIndex {
        let manager = FileManager.default
        let entries = try manager.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }.sorted().map { name in
            let dir = folder.appendingPathComponent(name, isDirectory: true)
            if let extra = try manager.contentsOfDirectory(atPath: dir.path).sorted().first(where: { ![PluginFile.fileName, PluginFile.codeName, "README.md"].contains($0) }) {
                throw ThemeProblem("\(name): a plugin can't have \(extra). Take it out.")
            }
            let files: [String: Data], plugin: PluginFile
            do {
                files = try PluginLibrary.files(in: dir)
                plugin = try PluginFile.read(files).file
            } catch { throw ThemeProblem("\(name): \(error.localizedDescription)") }
            guard plugin.id == name else { throw ThemeProblem("\(name): the folder must be named \(plugin.id).") }
            let entry = Entry(plugin: plugin, sha256: files.mapValues(ThemeCheck.sha256))
            // Without a new number nobody who has the plugin would be offered the change.
            if let old = before?.plugins.first(where: { $0.id == name }), old.sha256 != entry.sha256, !plugin.isNewer(than: old.plugin) {
                throw ThemeProblem("\(name) changed: give it a version above \(old.plugin.version).")
            }
            return entry
        }
        return PluginIndex(plugins: entries)
    }
}

extension ThemeStoreClient {
    /// The plugins this version can run. One it can't is left out, not an error.
    func plugins() async throws -> [PluginIndex.Entry] {
        let data = try await Self.fetch(base.appendingPathComponent(PluginIndex.fileName), limit: Self.maxIndexBytes)
        guard let index = try? JSONDecoder().decode(PluginIndex.self, from: data) else { throw ThemeProblem("The store's list can't be read. It may need a newer lazyNotch.") }
        var seen = Set<String>()
        return index.plugins.filter { (try? $0.plugin.check()) != nil && seen.insert($0.id).inserted }
    }

    /// Its two files, only if they are the reviewed ones and ask for what the list said.
    func files(of entry: PluginIndex.Entry) async throws -> [String: Data] {
        var files: [String: Data] = [:]
        for name in [PluginFile.fileName, PluginFile.codeName] {
            let data = try await Self.fetch(base.appendingPathComponent("plugins/\(entry.id)/\(name)"), limit: PluginFile.maxCodeBytes)
            guard ThemeCheck.sha256(data) == entry.sha256[name] else { throw ThemeProblem("\(name) isn't the file the store reviewed. Nothing was added.") }
            files[name] = data
        }
        guard try PluginFile.read(files).file == entry.plugin else { throw ThemeProblem("\(entry.plugin.name) isn't what the store's list says. Nothing was added.") }
        return files
    }
}
