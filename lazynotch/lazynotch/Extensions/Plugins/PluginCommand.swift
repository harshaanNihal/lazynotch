import Foundation

/// `lazynotch plugin …` in a terminal. It changes the plugin folder, then tells the running app to look again.
@MainActor
enum PluginCommand {
    static let help = """
        Usage: lazynotch plugin <command>

          list             plugins on this Mac
          search [words]   plugins in the store
          add <id>         add one from the store, after showing what it may do
          add <folder>     add one from a folder, such as ./my-tool
          update [id]      update the store's plugins on this Mac
          on <id>          switch it on
          off <id>         switch it off
          remove <id>      take it off this Mac, with what it remembers
          new <id>         start your own, in a new folder here
          check <folder>   check yours and run it once
        """

    static func run(_ arguments: [String]) async -> Int32 {
        do {
            try await run(arguments, library: PluginLibrary(), client: ThemeStoreClient(), agree: ask)
            return 0
        } catch {
            FileHandle.standardError.write(Data("lazynotch: \(error.localizedDescription)\n".utf8))
            return 1
        }
    }

    static func run(_ arguments: [String], library: PluginLibrary, client: ThemeStoreClient, agree: (String) -> Bool, output: (String) -> Void = { print($0) }) async throws {
        let command = arguments.first ?? "help", words = Array(arguments.dropFirst())
        func one(_ what: String) throws -> String {
            guard words.count == 1 else { throw ThemeProblem("Say which \(what): lazynotch plugin \(command) <\(what)>") }
            return words[0]
        }
        func folder(_ path: String) -> URL { URL(fileURLWithPath: path, isDirectory: true) }
        switch command {
        case "list":
            let plugins = library.installed()
            for plugin in plugins {
                output("\(plugin.isOn ? "*" : " ") \(plugin.id.padding(toLength: max(18, plugin.id.count), withPad: " ", startingAt: 0)) \(plugin.file.name) (\(plugin.file.version), \(plugin.isOn ? "on" : "off"))")
            }
            if plugins.isEmpty { output("No plugins yet. See what there is: lazynotch plugin search") }
        case "add":
            let what = try one("plugin")
            func ask(_ file: PluginFile) throws {
                output("\(file.name) \(file.version) by \(file.author): \(file.about)")
                for line in needs(file.needs) { output("  - \(line)") }
                guard agree("Add it?") else { throw ThemeProblem("Not added.") }
            }
            if what.contains("/") || what == "." || what == ".." {
                let files = try PluginLibrary.files(in: folder(what))
                try ask(try PluginFile.read(files).file)
                try library.add(files)
            } else {
                guard let entry = try await client.plugins().first(where: { $0.id == what.lowercased() }) else {
                    throw ThemeProblem("\"\(what)\" isn't in the store. Try: lazynotch plugin search\nFor a folder here, write ./\(what)")
                }
                if let mine = library.installed().first(where: { $0.id == entry.id }), mine.file == entry.plugin, mine.receipt.source == PluginLibrary.Receipt.store, mine.isOn {
                    return output("Already added.")
                }
                try ask(entry.plugin)
                try library.add(try await client.files(of: entry), source: PluginLibrary.Receipt.store)
            }
            tellApp()
            output("Added and switched on. Open the notch, then Tools.")
        case "search":
            let mine = Set(library.installed().map(\.id))
            let found = try await client.plugins().filter { entry in
                let text = [entry.id, entry.plugin.name, entry.plugin.about, entry.plugin.author].joined(separator: " ")
                return words.allSatisfy { text.localizedCaseInsensitiveContains($0) }
            }
            for entry in found {
                output("  \(entry.id.padding(toLength: max(18, entry.id.count), withPad: " ", startingAt: 0)) \(entry.plugin.about)\(mine.contains(entry.id) ? " (added)" : "")")
            }
            if found.isEmpty { output("Nothing found.") }
        case "update":
            guard words.count <= 1 else { throw ThemeProblem("Say one plugin, or none for all of them.") }
            if let id = words.first, !library.installed().contains(where: { $0.id == id }) { throw ThemeProblem("\"\(id)\" isn't added.") }
            let updates = library.updates(in: try await client.plugins()).filter { words.isEmpty || $0.id == words[0] }
            for entry in updates {
                guard let mine = library.installed().first(where: { $0.id == entry.id }) else { continue }
                if !mine.receipt.agreed.covers(entry.plugin.needs) {
                    output("\(entry.plugin.name) \(entry.plugin.version) wants to do more than you agreed to:")
                    for line in needs(entry.plugin.needs) { output("  - \(line)") }
                    guard agree("Update it?") else { output("Left \(entry.plugin.name) as it was."); continue }
                }
                try library.add(try await client.files(of: entry), source: PluginLibrary.Receipt.store, replacing: mine)
                tellApp()
                output("Updated \(entry.plugin.name) to \(entry.plugin.version).")
            }
            if updates.isEmpty { output("Everything is up to date.") }
        case "index":
            // For the store's own repository, like `theme index`.
            let root = folder(try one("folder")), list = root.appendingPathComponent(PluginIndex.fileName)
            let before = (try? Data(contentsOf: list)).flatMap { try? JSONDecoder().decode(PluginIndex.self, from: $0) }
            let index = try PluginIndex.make(of: root.appendingPathComponent("plugins", isDirectory: true), before: before)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try (encoder.encode(index) + Data("\n".utf8)).write(to: list)
            output("\(index.plugins.count) plugins.")
        case "on", "off":
            let id = try one("id")
            try library.set(id, on: command == "on")
            tellApp()
            output(command == "on" ? "Switched on." : "Switched off.")
        case "remove":
            try library.remove(try one("id"))
            tellApp()
            output("Removed.")
        case "new":
            let id = try one("id"), place = folder(id)
            guard !id.contains("/"), !FileManager.default.fileExists(atPath: place.path) else { throw ThemeProblem("Choose an id that isn't a file or folder here yet.") }
            let name = id.split(separator: "-").map(\.capitalized).joined(separator: " ")
            let file = PluginFile(id: id, name: name, version: "1.0.0", author: NSFullUserName(), licence: "MIT", about: "One line about it")
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            let files = [PluginFile.fileName: try encoder.encode(file), PluginFile.codeName: Data(template.utf8)]
            _ = try PluginFile.read(files)
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: false)
            for (name, data) in files { try data.write(to: place.appendingPathComponent(name)) }
            output("Made \(id)/plugin.json and \(id)/main.js. Change them, then:\n  lazynotch plugin check \(id)\n  lazynotch plugin add ./\(id)")
        case "check":
            let (file, code) = try PluginFile.read(PluginLibrary.files(in: folder(try one("folder"))))
            for line in needs(file.needs) { output("  - \(line)") }
            let answer = try await PluginRunner.run(code: code, needs: file.needs, event: .init(kind: "open"), state: "{}")
            for item in answer.items { output("  " + describe(item)) }
            output("Good to go.")
        case "help", "--help", "-h": output(help)
        default: throw ThemeProblem("There is no \"\(command)\".\n\n\(help)")
        }
    }

    /// What it may do, in words. The app shows the same list.
    static func needs(_ needs: PluginFile.Needs) -> [String] {
        var lines = needs.sites.sorted().map { String(localized: "Reads \($0), and can send it what you type into the plugin") }
        if needs.reminders { lines.append(String(localized: "Shows short reminders beside the notch")) }
        if lines.isEmpty { lines.append(String(localized: "Stays on this Mac: no websites, no reminders")) }
        return lines + [String(localized: "Can't open your files or start programs")]
    }

    private static func describe(_ item: PluginItem) -> String {
        switch item {
        case .text(let text, _): text
        case .row(let title, let value, _): "\(title): \(value)"
        case .button(let title, _): "[\(title)]"
        case .field(let title, _): "[\(title) ____]"
        }
    }

    private static func ask(_ question: String) -> Bool {
        guard isatty(STDIN_FILENO) == 1 else { return false }
        print("\(question) [y/N] ", terminator: "")
        fflush(stdout)
        return ["y", "yes"].contains(readLine()?.lowercased() ?? "")
    }

    private static func tellApp() {
        DistributedNotificationCenter.default().postNotificationName(PluginStore.changed, object: nil, userInfo: nil, deliverImmediately: true)
    }

    private static let template = """
        // Runs when the Tools page opens (event.kind "open"), and for a button ("press") or a field ("enter").
        // event also has: id, value, state (what you returned last time), now (milliseconds), locale and metric.
        // get("https://…") returns a page's text, from the sites in plugin.json only.
        function update(event) {
          const count = (event.state.count || 0) + (event.kind === "press" ? 1 : 0)
          return {
            state: { count },
            show: [
              { text: String(count), style: "big" },
              { text: "Presses so far", style: "note" },
              { button: "One more", id: "more" },
            ],
          }
        }

        """
}
