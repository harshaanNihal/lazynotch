import AppKit

/// `lazynotch theme …` in a terminal. It works on the theme folder itself, then tells the running app to look again.
/// Its words are English only, like the rest of the command line.
@MainActor
enum ThemeCommand {
    static let help = """
        Usage: lazynotch theme <command>

          list                 themes on this Mac
          search [words]       themes in the store
          add <id>             add one from the store
          add <folder | link>  add one from a folder or an https link (without its fonts)
          use <id>             switch to it
          update [id]          update the store's themes on this Mac
          remove <id>          take it off this Mac
          new <id>             start your own, in a new folder here
          check <folder>       check yours, as the store does
        """

    /// Sent to the running app after the folder changed. The object is the theme to switch to, or empty.
    static let changed = Notification.Name("com.lazynotch.themes.changed")

    static func run(_ arguments: [String]) async -> Int32 {
        do {
            try await run(arguments, library: .shared, defaults: .standard)
            return 0
        } catch {
            FileHandle.standardError.write(Data("lazynotch: \(error.localizedDescription)\n".utf8))
            return 1
        }
    }

    static func run(_ arguments: [String], library: ThemeLibrary, defaults: UserDefaults, output: (String) -> Void = { print($0) }) async throws {
        let command = arguments.first ?? "help"
        let words = Array(arguments.dropFirst())
        func one(_ what: String) throws -> String {
            guard words.count == 1 else { throw ThemeProblem("Say which \(what): lazynotch theme \(command) <\(what)>") }
            return words[0]
        }
        let client = ThemeStoreClient(defaults: defaults)
        switch command {
        case "list":
            let using = current(defaults)
            for pack in ThemePack.builtIn { output(line(pack.id, pack.displayName, "comes with lazyNotch", isUsed: pack.id == using)) }
            for theme in library.installed { output(line(theme.id, theme.file.name, "\(theme.file.version), \(origin(theme.receipt))", isUsed: theme.id == using)) }
        case "search":
            let catalogue = await ThemeCatalogue.load(client)
            note(catalogue, output)
            let found = catalogue.index.themes.filter { entry in
                let text = [entry.id, entry.theme.name, entry.theme.about ?? "", entry.theme.author, entry.theme.scheme.rawValue].joined(separator: " ")
                return words.allSatisfy { text.localizedCaseInsensitiveContains($0) }
            }
            for entry in found {
                let isAdded = library.installed.contains { $0.id == entry.id }
                output(line(entry.id, entry.theme.name, [entry.theme.scheme.rawValue, entry.theme.about, isAdded ? "added" : nil].compactMap(\.self).joined(separator: ", "), isUsed: false))
            }
            if found.isEmpty { output("Nothing found.") }
        case "add":
            let what = try one("theme")
            if let link = URL(string: what), let scheme = link.scheme, scheme.hasPrefix("http") {
                let files = try await ThemeStoreClient.files(from: link)
                try report(files, output)
                let theme = try library.add(files, source: link.absoluteString)
                added(theme, fontsLeftOut: true, output)
            } else if what.contains("/") || what == "." || what == ".." {
                let files = try ThemeLibrary.files(in: URL(fileURLWithPath: what, isDirectory: true))
                try report(files, output)
                added(try library.add(files, source: "folder"), fontsLeftOut: true, output)
            } else {
                let catalogue = await ThemeCatalogue.load(client)
                let missing = try catalogue.pair(what).filter { !isCurrent($0, in: library) }
                if missing.isEmpty { output("Already added.") } else { note(catalogue, output) }
                for entry in missing { added(try await catalogue.add(entry, to: library), fontsLeftOut: false, output) }
            }
            tellApp()
        case "use":
            let id = try one("theme").lowercased()
            guard let pack = (ThemePack.builtIn + library.packs).first(where: { $0.id == id || $0.aliases.contains(id) }) else {
                throw ThemeProblem("\"\(id)\" isn't on this Mac. Add it first: lazynotch theme add \(id)")
            }
            try await use(pack, defaults)
            output("Using \(pack.displayName).")
        case "update":
            guard words.count <= 1 else { throw ThemeProblem("Say one theme, or none for all of them.") }
            let catalogue = await ThemeCatalogue.load(client)
            if let reason = catalogue.unreachable { throw ThemeProblem("The store can't be reached. \(reason)") }
            let updates = library.updates(in: catalogue.index).filter { words.isEmpty || $0.id == words[0] }
            for entry in updates {
                let theme = try await catalogue.add(entry, to: library)
                output("Updated \(theme.name) to \(theme.version).")
            }
            if updates.isEmpty { output("Everything is up to date.") } else { tellApp() }
        case "remove":
            var id = try one("theme").lowercased()
            if let pack = (ThemePack.builtIn + library.packs).first(where: { $0.id == id || $0.aliases.contains(id) }) { id = pack.id }
            if ThemePack.builtIn.contains(where: { $0.id == id }) { throw ThemeProblem("\"\(id)\" comes with lazyNotch and can't be removed.") }
            guard library.installed.contains(where: { $0.id == id }) else { throw ThemeProblem("\"\(id)\" isn't added.") }
            // Night first, so nothing is ever left using a theme that is gone.
            let wasUsed = current(defaults) == id
            if wasUsed { try await use(.night, defaults) }
            try library.remove(id)
            tellApp()
            output(wasUsed ? "Removed. Using Night now." : "Removed.")
        case "new":
            let id = try one("id")
            let folder = URL(fileURLWithPath: id, isDirectory: true)
            guard !id.contains("/"), !FileManager.default.fileExists(atPath: folder.path) else { throw ThemeProblem("Choose an id that isn't a file or folder here yet.") }
            let files = [ThemeFile.fileName: template(id: id).encoded]
            _ = try ThemeCheck.pack(files)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            try files[ThemeFile.fileName]!.write(to: folder.appendingPathComponent(ThemeFile.fileName))
            output("Made \(id)/theme.json. Change its colours, then:\n  lazynotch theme check \(id)\n  lazynotch theme add ./\(id)\n  lazynotch theme use \(id)")
        case "check":
            let problems = try ThemeCheck.problems(ThemeLibrary.files(in: URL(fileURLWithPath: try one("folder"), isDirectory: true)))
            guard problems.isEmpty else { throw ThemeProblem("\(problems.count) to fix:\n" + problems.map { "  - \($0)" }.joined(separator: "\n")) }
            output("Good to go.")
        case "index":
            // For the store's own repository: checks every theme in `themes/` and writes the list.
            let root = URL(fileURLWithPath: try one("folder"), isDirectory: true)
            let index = try index(of: root.appendingPathComponent("themes", isDirectory: true))
            let list = root.appendingPathComponent("index.json")
            if let old = (try? Data(contentsOf: list)).flatMap({ try? JSONDecoder().decode(StoreIndex.self, from: $0) }) {
                for entry in index.themes {
                    guard let before = old.themes.first(where: { $0.id == entry.id }), before.files != entry.files else { continue }
                    // Without a new number nobody who has the theme would be offered the change.
                    guard entry.theme.version.compare(before.theme.version, options: .numeric) == .orderedDescending else {
                        throw ThemeProblem("\(entry.id) changed: give it a version above \(before.theme.version).")
                    }
                }
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try (encoder.encode(index) + Data("\n".utf8)).write(to: list)
            output("\(index.themes.count) themes.")
        case "help", "--help", "-h":
            output(help)
        default:
            throw ThemeProblem("There is no \"\(command)\".\n\n\(help)")
        }
    }

    static func index(of folder: URL) throws -> StoreIndex {
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }.sorted()
        var claimed: [String: String] = [:]
        let entries = try names.map { name in
            let dir = folder.appendingPathComponent(name, isDirectory: true)
            let files = try ThemeLibrary.files(in: dir)
            for extra in try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted() where files[extra] == nil && extra != "README.md" {
                throw ThemeProblem("\(name): theme.json doesn't use \(extra). Take it out.")
            }
            let problems: [String]
            do { problems = try ThemeCheck.problems(files) } catch { throw ThemeProblem("\(name): \(error.localizedDescription)") }
            guard problems.isEmpty else { throw ThemeProblem("\(name):\n" + problems.map { "  - \($0)" }.joined(separator: "\n")) }
            let theme = try ThemeFile.decode(files[ThemeFile.fileName]!)
            guard theme.id == name else { throw ThemeProblem("\(name): the folder must be named \(theme.id).") }
            for key in [theme.id] + (theme.aliases ?? []) {
                if let other = claimed[key] { throw ThemeProblem("\(name): \(other) already uses \"\(key)\".") }
                claimed[key] = name
            }
            return StoreIndex.Entry(theme: theme, files: files.mapValues { .init(sha256: ThemeCheck.sha256($0), size: $0.count) })
        }
        for entry in entries {
            guard let twin = entry.theme.twin else { continue }
            guard let other = entries.first(where: { $0.id == twin }), other.theme.twin == entry.id, other.theme.scheme != entry.theme.scheme else {
                throw ThemeProblem("\(entry.id): its twin \(twin) must be in the store, name it back and have the other scheme.")
            }
        }
        return StoreIndex(themes: entries)
    }

    private static func template(id: String) -> ThemeFile {
        ThemeFile(
            id: id, name: id.split(separator: "-").map(\.capitalized).joined(separator: " "), version: "1.0.0", author: NSFullUserName(), licence: "MIT",
            about: "One line about it", scheme: .dark, colours: ["ground": "#101418", "ink": "#e8edf2", "alive": "#7cc7e8"],
            font: .init(design: .system), corners: .round, motion: .calm, glow: .soft, background: .plain, cards: .soft
        )
    }

    // MARK: Talking to the app

    private static func current(_ defaults: UserDefaults) -> String {
        if defaults === UserDefaults.standard { CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication) }
        return defaults.decoded(String.self, forKey: AppSettings.themePackIdKey) ?? defaults.string(forKey: AppSettings.themePackIdKey) ?? ThemePack.night.id
    }

    private static func tellApp(use id: String = "") {
        DistributedNotificationCenter.default().postNotificationName(changed, object: id, userInfo: nil, deliverImmediately: true)
    }

    /// The running app switches itself, since it holds the choice; without one, the next start reads it.
    private static func use(_ pack: ThemePack, _ defaults: UserDefaults) async throws {
        guard let bundle = Bundle.main.bundleIdentifier, defaults === UserDefaults.standard,
              NSRunningApplication.runningApplications(withBundleIdentifier: bundle).contains(where: { $0.processIdentifier != getpid() && $0.activationPolicy != .prohibited }) else {
            defaults.setEncoded(pack.id, forKey: AppSettings.themePackIdKey)
            defaults.setEncoded(ThemeOverrides?.none, forKey: AppSettings.themeOverridesKey)
            defaults.setEncoded(ThemeOverrides?.none, forKey: AppSettings.themeTwinOverridesKey)
            return
        }
        tellApp(use: pack.id)
        for _ in 0..<20 {
            try await Task.sleep(for: .milliseconds(100))
            if current(defaults) == pack.id { return }
        }
        throw ThemeProblem("lazyNotch is running but didn't answer. Restart it and try again.")
    }

    /// In the app: look at the folder again, and switch when the command asked for it.
    static func listen() {
        DistributedNotificationCenter.default().addObserver(forName: changed, object: nil, queue: .main) { note in
            let id = note.object as? String ?? ""
            MainActor.assumeIsolated {
                ThemeLibrary.shared.reload()
                if let pack = ThemePack.pack(id: id) { ThemeStore.shared.select(pack) } else { ThemeStore.shared.libraryChanged() }
            }
        }
    }

    // MARK: Words

    private static func line(_ id: String, _ name: String, _ note: String, isUsed: Bool) -> String {
        "\(isUsed ? "*" : " ") \(id.padding(toLength: max(18, id.count), withPad: " ", startingAt: 0)) \(name)\(note.isEmpty ? "" : " (\(note))")"
    }

    private static func origin(_ receipt: ThemeLibrary.Receipt) -> String {
        receipt.source == ThemeLibrary.Receipt.store ? "from the store" : receipt.source == "folder" || receipt.source.isEmpty ? "from a folder" : "from \(receipt.source)"
    }

    private static func isCurrent(_ entry: StoreIndex.Entry, in library: ThemeLibrary) -> Bool {
        library.installed.contains { $0.id == entry.id && $0.receipt.source == ThemeLibrary.Receipt.store 
                && entry.theme.version.compare($0.file.version, options: .numeric) != .orderedDescending
        }
    }

    private static func note(_ catalogue: ThemeCatalogue, _ output: (String) -> Void) {
        if catalogue.unreachable != nil { output("The store can't be reached, so these are the themes that came with this version.") }
    }

    /// Someone's own theme may be hard to read; they are told, not stopped.
    private static func report(_ files: [String: Data], _ output: (String) -> Void) throws {
        for problem in try ThemeCheck.problems(files) { output("Note: \(problem)") }
    }

    private static func added(_ theme: ThemeFile, fontsLeftOut: Bool, _ output: (String) -> Void) {
        output("Added \(theme.name) \(theme.version). Use it: lazynotch theme use \(theme.id)")
        if fontsLeftOut, theme.fonts?.isEmpty == false { output("Its fonts were left out: only themes from the store can bring fonts.") }
    }
}

/// The `lazynotch` command: a two-line script that starts this app's own program.
enum CommandLineTool {
    static let name = "lazynotch"
    private static let marker = "# Installed by lazyNotch"

    private static var folders: [URL] {
        [URL(fileURLWithPath: "/opt/homebrew/bin"), URL(fileURLWithPath: "/usr/local/bin"), FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin")]
    }

    static func installed(in folders: [URL]? = nil) -> URL? {
        (folders ?? Self.folders).map { $0.appendingPathComponent(name) }.first { url in
            (try? String(contentsOf: url, encoding: .utf8))?.contains(marker) == true
        }
    }

    /// Puts it in the first folder this user can write to. A command of that name from someone else is never replaced.
    @discardableResult
    static func install(program: URL? = Bundle.main.executableURL, in folders: [URL]? = nil) throws -> URL {
        let folders = folders ?? Self.folders, manager = FileManager.default
        guard let program else { throw ThemeProblem("The app's program wasn't found.") }
        if let last = folders.last { try? manager.createDirectory(at: last, withIntermediateDirectories: true) }
        guard let folder = folders.first(where: { manager.isWritableFile(atPath: $0.path) }) else { throw ThemeProblem("No folder for commands can be written to.") }
        let place = folder.appendingPathComponent(name)
        if manager.fileExists(atPath: place.path), installed(in: [folder]) == nil { throw ThemeProblem("\(place.path) belongs to something else.") }
        let quoted = "'" + program.path.replacingOccurrences(of: "'", with: "'\\''") + "'"
        try "#!/bin/sh\n\(marker)\nexec \(quoted) \"$@\"\n".write(to: place, atomically: true, encoding: .utf8)
        try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: place.path)
        return place
    }

    static func remove() throws { if let place = installed() { try FileManager.default.removeItem(at: place) } }
}
