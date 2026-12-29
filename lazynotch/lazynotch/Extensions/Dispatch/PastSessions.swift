import Foundation

/// A Claude session that has ended, as its own session file on this Mac describes it.
nonisolated struct PastSession: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let directory: URL
    let configDirectory: URL
    let lastUsed: Date
}

nonisolated enum PastSessions {
    static let limit = 40
    /// The title, last prompt and folder are repeated through the file, so its end is enough.
    static let tailBytes: UInt64 = 65_536

    /// The newest sessions of these profiles, and every pinned one however old. `open` ones are left out: a session can't run twice.
    @concurrent
    static func load(configDirectories: [URL], pinned: Set<String>, open: Set<String> = []) async -> [PastSession] {
        var files: [(url: URL, config: URL, changed: Date)] = []
        for config in configDirectories {
            for folder in contents(of: config.appendingPathComponent("projects", isDirectory: true)) {
                for file in contents(of: folder) where file.pathExtension == "jsonl" {
                    let id = file.deletingPathExtension().lastPathComponent
                    guard UUID(uuidString: id) != nil, !open.contains(id),
                          let changed = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else { continue }
                    files.append((file, config, changed))
                }
            }
        }
        files.sort { $0.changed > $1.changed }
        var sessions: [PastSession] = []
        var recent = 0
        for file in files {
            let isPinned = pinned.contains(file.url.deletingPathExtension().lastPathComponent)
            guard isPinned || recent < limit else { continue }
            guard let session = read(file.url, configDirectory: file.config, lastUsed: file.changed) else { continue }
            sessions.append(session)
            if !isPinned { recent += 1 }
        }
        return sessions
    }

    /// When the session's file last changed; nil without one.
    static func lastWritten(_ id: String, configDirectory: URL) -> Date? {
        contents(of: configDirectory.appendingPathComponent("projects", isDirectory: true)).lazy.compactMap { folder in
            try? FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(id + ".jsonl").path)[.modificationDate] as? Date
        }.first
    }

    private static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: .skipsHiddenFiles)) ?? []
    }

    /// nil for a session nobody typed in (a script's), one with nothing to call it, and one whose folder is gone.
    static func read(_ file: URL, configDirectory: URL, lastUsed: Date) -> PastSession? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        let end = (try? handle.seekToEnd()) ?? 0
        var lines: [Data] = []
        // A last line longer than the tail, such as one with a picture in it, takes a second, longer look.
        for size in [tailBytes, tailBytes * 64] where lines.isEmpty {
            let start = end > size ? end - size : 0
            try? handle.seek(toOffset: start)
            lines = ((try? handle.readToEnd()) ?? Data()).split(separator: 0x0A)
            if start > 0, !lines.isEmpty { lines.removeFirst() }
        }

        var titles: [String: String] = [:]
        var folder: String?
        var entry = ""
        for line in lines {
            guard let row = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if let cwd = row["cwd"] as? String { folder = cwd }
            if let point = row["entrypoint"] as? String { entry = point }
            for (type, key) in [("custom-title", "customTitle"), ("ai-title", "aiTitle"), ("last-prompt", "lastPrompt")] where row["type"] as? String == type {
                titles[type] = row[key] as? String
            }
        }
        guard !entry.hasPrefix("sdk"), let folder,
              let directory = projectFolder(from: folder, named: file.deletingLastPathComponent().lastPathComponent),
              let title = ["custom-title", "ai-title", "last-prompt"].lazy.compactMap({ titles[$0].flatMap(clean) }).first else { return nil }
        return PastSession(
            id: file.deletingPathExtension().lastPathComponent, title: title, directory: directory, configDirectory: configDirectory, lastUsed: lastUsed
        )
    }

    /// The folder the session began in, which `--resume` needs. An agent may have moved into a subfolder since.
    static func projectFolder(from cwd: String, named name: String) -> URL? {
        var url = URL(fileURLWithPath: cwd, isDirectory: true)
        while encoded(url.path) != name {
            guard url.pathComponents.count > 1 else { return nil }
            url.deleteLastPathComponent()
        }
        return (try? url.checkResourceIsReachable()) == true ? url : nil
    }

    /// How Claude Code names a project's folder.
    static func encoded(_ path: String) -> String {
        String(path.utf16.map { unit in
            switch unit {
            case 0x30...0x39, 0x41...0x5A, 0x61...0x7A: Character(UnicodeScalar(UInt8(unit)))
            default: "-"
            }
        })
    }

    private static func clean(_ text: String) -> String? {
        let line = text.split(whereSeparator: \.isNewline).first.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
        // A slash command is saved as markup.
        return line.isEmpty || line.hasPrefix("<") ? nil : String(line.prefix(120))
    }
}
