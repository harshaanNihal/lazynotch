import AppKit

/// `plugin.json`: who made it and what it may do. Its code is `main.js` beside it.
nonisolated struct PluginFile: Codable, Equatable, Sendable, Identifiable {
    static let fileName = "plugin.json"
    static let codeName = "main.js"
    static let currentFormat = 1
    static let maxCodeBytes = 256 * 1024

    var format = currentFormat
    var id: String
    var name: String
    var version: String
    var author: String
    var licence: String
    var about: String
    var symbol: String?
    /// The only websites it may read, by exact name.
    var sites: [String]?
    /// It may show a short line in the closed notch, and so also runs while the panel is closed.
    var reminders: Bool?

    /// Reads and checks a plugin. Every way in goes through here: the command, the app and each start.
    static func read(_ files: [String: Data]) throws -> (file: PluginFile, code: String) {
        guard let json = files[fileName], json.count <= 64 * 1024 else { throw ThemeProblem("There is no usable plugin.json.") }
        guard let code = files[codeName].flatMap({ String(data: $0, encoding: .utf8) }), code.utf8.count <= maxCodeBytes else {
            throw ThemeProblem("There is no usable main.js (256 KB at most).")
        }
        let file: PluginFile
        do { file = try JSONDecoder().decode(PluginFile.self, from: json) } catch { throw ThemeProblem("plugin.json can't be read: it needs format, id, name, version, author, licence and about.") }
        try file.check()
        return (file, code)
    }

    /// Also run on the store's list, before any of it is shown.
    func check() throws {
        guard format >= 1 else { throw ThemeProblem("format must be 1.") }
        guard format <= Self.currentFormat else { throw ThemeProblem("\(name) needs a newer lazyNotch.") }
        guard ThemeCheck.isUsableId(id) else { throw ThemeProblem("\"\(id)\" isn't a usable id. Use small letters, digits and dashes.") }
        for (key, text, limit) in [("name", name, 30), ("author", author, 60), ("licence", licence, 40), ("about", about, 120)] {
            guard !text.trimmingCharacters(in: .whitespaces).isEmpty, text.count <= limit, !text.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else {
                throw ThemeProblem("\(key): use 1 to \(limit) characters.")
            }
        }
        guard version.wholeMatch(of: /\d{1,4}\.\d{1,4}\.\d{1,4}/) != nil else { throw ThemeProblem("version: write it like 1.0.0.") }
        guard (sites?.count ?? 0) <= 5 else { throw ThemeProblem("sites: 5 at most.") }
        for site in sites ?? [] where !Self.isUsableSite(site) {
            throw ThemeProblem("\"\(site)\" isn't a usable site. Write its plain name, like api.example.com.")
        }
    }

    func isNewer(than other: PluginFile) -> Bool { version.compare(other.version, options: .numeric) == .orderedDescending }

    /// A public name only: never an address, this Mac, or a name on the home network.
    static func isUsableSite(_ site: String) -> Bool {
        site.count <= 100 && site.wholeMatch(of: /([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}/) != nil
            && !["local", "localhost", "internal", "lan", "home", "arpa"].contains(site.split(separator: ".").last.map(String.init) ?? "")
    }

    /// What someone agrees to when they add it.
    struct Needs: Codable, Equatable, Sendable {
        var sites: Set<String>
        var reminders: Bool

        func covers(_ other: Needs) -> Bool { other.sites.isSubset(of: sites) && (reminders || !other.reminders) }
    }

    var needs: Needs { Needs(sites: Set(sites ?? []), reminders: reminders ?? false) }

    var icon: String { symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) == nil ? nil : $0 } ?? "puzzlepiece.extension" }
}

/// One thing a plugin shows. lazyNotch draws it, so it fits every theme and size.
nonisolated enum PluginItem: Codable, Equatable, Sendable {
    enum Style: String, Codable, Sendable { case big, note }

    case text(String, Style?)
    case row(String, value: String, symbol: String?)
    case button(String, id: String)
    case field(String, id: String)

    private enum CodingKeys: String, CodingKey { case text, style, row, value, symbol, button, field, id }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        func string(_ key: CodingKeys) throws -> String? { try box.decodeIfPresent(String.self, forKey: key).map { String($0.prefix(300)) } }
        if let text = try string(.text) {
            self = .text(text, try string(.style).flatMap(Style.init))
        } else if let row = try string(.row) {
            self = .row(row, value: try string(.value) ?? "", symbol: try string(.symbol))
        } else if let button = try string(.button) {
            self = .button(button, id: try string(.id) ?? button)
        } else if let field = try string(.field) {
            self = .field(field, id: try string(.id) ?? field)
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: box.codingPath, debugDescription: "Use text, row, button or field."))
        }
    }

    func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text, let style):
            try box.encode(text, forKey: .text)
            try box.encodeIfPresent(style, forKey: .style)
        case .row(let row, let value, let symbol):
            try box.encode(row, forKey: .row)
            try box.encode(value, forKey: .value)
            try box.encodeIfPresent(symbol, forKey: .symbol)
        case .button(let title, let id):
            try box.encode(title, forKey: .button)
            try box.encode(id, forKey: .id)
        case .field(let title, let id):
            try box.encode(title, forKey: .field)
            try box.encode(id, forKey: .id)
        }
    }
}

/// What one run gave back.
nonisolated struct PluginAnswer: Equatable, Sendable {
    static let maxStateBytes = 64 * 1024

    var items: [PluginItem]
    /// The plugin's own memory, as JSON text. lazyNotch only keeps it.
    var state: String
    /// A line for the closed notch, if it may.
    var say: String?
    /// Minutes until it wants to run again.
    var again: Double?

    init(items: [PluginItem] = [], state: String = "{}", say: String? = nil, again: Double? = nil) {
        self.items = items
        self.state = state
        self.say = say
        self.again = again
    }

    init(json: Data) throws {
        struct Raw: Decodable {
            var show: [PluginItem]?
            var say: String?
            var again: Double?
        }
        let raw: Raw
        do { raw = try JSONDecoder().decode(Raw.self, from: json) } catch { throw ThemeProblem("It gave back something lazyNotch can't show.") }
        let object = (try? JSONSerialization.jsonObject(with: json)) as? [String: Any]
        let state = object?["state"].flatMap { $0 is [String: Any] ? try? JSONSerialization.data(withJSONObject: $0) : nil } ?? Data("{}".utf8)
        guard state.count <= Self.maxStateBytes else { throw ThemeProblem("It wants to keep more than 64 KB.") }
        self.init(
            items: Array((raw.show ?? []).prefix(30)), state: String(decoding: state, as: UTF8.self),
            say: raw.say.map { String($0.filter { !$0.isNewline }.prefix(40)) }, again: raw.again.flatMap { $0.isFinite ? min(max($0, 1), 7 * 24 * 60) : nil })
    }
}
