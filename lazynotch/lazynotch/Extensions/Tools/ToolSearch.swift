import AppKit

/// Apps by name from the Applications folders, and files by name from Spotlight. Built when the field is first used.
@MainActor
@Observable
final class ToolSearch {
    static let shared: ToolSearch = {
        isCreated = true
        return ToolSearch()
    }()
    private(set) static var isCreated = false
    static func stopIfCreated() {
        guard isCreated else { return }
        shared.look(for: "")
        shared.apps = nil
    }

    nonisolated struct Hit: Identifiable, Equatable, Sendable {
        let url: URL
        let name: String
        var isApp = false
        var id: URL { url }
        /// Where a file is, from the home folder.
        var place: String { isApp ? "" : (url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath }
    }

    nonisolated deinit {}

    private(set) var appHits: [Hit] = []
    private(set) var fileHits: [Hit] = []
    var hits: [Hit] { appHits + fileHits }

    @ObservationIgnored private var apps: [Hit]?
    @ObservationIgnored private var query: NSMetadataQuery?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pause: Task<Void, Never>?

    nonisolated static let maxApps = 4
    nonisolated static let maxFiles = 6
    /// Reading them all would hold up the panel: two letters can match hundreds of thousands of files.
    nonisolated static let maxLooked = 3000

    /// Three letters, or two that are whole syllables or words, as in Japanese.
    nonisolated static func looksForFiles(_ text: String) -> Bool { text.count > 1 && text.utf8.count > 2 }

    /// Lower is better: starts with it, a word starts with it, its first letters ("vsc"), holds it. nil is no match.
    nonisolated static func rank(_ name: String, for text: String) -> Int? {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        if name.range(of: text, options: options.union(.anchored)) != nil { return 0 }
        let words = name.split { !$0.isLetter && !$0.isNumber }
        if words.contains(where: { $0.range(of: text, options: options.union(.anchored)) != nil }) { return 1 }
        // Capitals inside a word count as first letters too: Visual Studio Code, iTerm, TextEdit.
        let initials = String(words.flatMap { word in word.enumerated().filter { $0.offset == 0 || $0.element.isUppercase }.map(\.element) })
        if text.count > 1, initials.range(of: text, options: options.union(.anchored)) != nil { return 2 }
        return name.range(of: text, options: options) != nil ? 3 : nil
    }

    nonisolated static func best(_ apps: [Hit], for text: String) -> [Hit] {
        let ranked = apps.compactMap { app in rank(app.name, for: text).map { (app, $0) } }
        return ranked.sorted { ($0.1, $0.0.name.count, $0.0.name) < ($1.1, $1.0.name.count, $1.0.name) }.prefix(maxApps).map(\.0)
    }

    func look(for text: String) {
        let text = text.trimmingCharacters(in: .whitespaces)
        pause?.cancel()
        endQuery()
        guard !text.isEmpty else {
            appHits = []
            fileHits = []
            return
        }
        pause = Task {
            if apps == nil { apps = CaptureMode.isOn ? Self.sampleApps : await Self.installed() }
            guard !Task.isCancelled else { return }
            appHits = Self.best(apps ?? [], for: text)
            guard Self.looksForFiles(text), !CaptureMode.isOn else { return fileHits = CaptureMode.isOn ? Self.sampleFiles : [] }
            // Spotlight waits until the typing pauses.
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            startQuery(text)
        }
    }

    private func startQuery(_ text: String) {
        let query = NSMetadataQuery()
        query.searchScopes = [NSMetadataQueryUserHomeScope]
        query.predicate = NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, text)
        query.sortDescriptors = [NSSortDescriptor(key: NSMetadataItemFSContentChangeDateKey, ascending: false)]
        observer = NotificationCenter.default.addObserver(forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.gathered() }
        }
        self.query = query
        query.start()
    }

    private func gathered() {
        guard let query else { return }
        query.disableUpdates()
        var found: [Hit] = []
        for index in 0..<min(query.resultCount, Self.maxLooked) where found.count < Self.maxFiles {
            guard let item = query.result(at: index) as? NSMetadataItem, let path = item.value(forAttribute: NSMetadataItemPathKey) as? String, Self.isWorthShowing(path) else { continue }
            let url = URL(fileURLWithPath: path)
            found.append(Hit(url: url, name: url.lastPathComponent))
        }
        fileHits = found
        endQuery()
    }

    private func endQuery() {
        query?.stop()
        query = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
    }

    /// Leaves out the Library, hidden folders, what is inside packages, and folders of downloaded code.
    nonisolated static func isWorthShowing(_ path: String, home: String = NSHomeDirectory()) -> Bool {
        guard path.hasPrefix(home + "/"), !path.hasPrefix(home + "/Library/") else { return false }
        let parts = path.dropFirst(home.count + 1).split(separator: "/")
        let packages = [".app", ".bundle", ".framework", ".photoslibrary", ".xcodeproj", ".xcassets"]
        return !parts.contains { $0.hasPrefix(".") || $0 == "node_modules" } && !parts.dropLast().contains { part in packages.contains { part.hasSuffix($0) } }
            && !(parts.last?.hasSuffix(".app") ?? false)
    }

    @concurrent nonisolated private static func installed() async -> [Hit] {
        let files = FileManager.default
        let folders = ["/Applications", "/System/Applications", "/System/Library/CoreServices/Applications", NSHomeDirectory() + "/Applications"]
        var seen = Set<String>(), result: [Hit] = []
        func add(from folder: String, deeper: Bool) {
            for item in (try? files.contentsOfDirectory(atPath: folder)) ?? [] where !item.hasPrefix(".") {
                let path = folder + "/" + item
                if item.hasSuffix(".app") {
                    guard seen.insert(path).inserted else { continue }
                    let name = files.displayName(atPath: path)
                    result.append(Hit(url: URL(fileURLWithPath: path), name: name.hasSuffix(".app") ? String(name.dropLast(4)) : name, isApp: true))
                } else if deeper, !item.contains(".") {
                    add(from: path, deeper: false)
                }
            }
        }
        for folder in folders { add(from: folder, deeper: true) }
        result.append(Hit(url: URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app"), name: "Finder", isApp: true))
        return result
    }

    private static let sampleApps = ["Calendar", "Calculator"].map { Hit(url: URL(fileURLWithPath: "/System/Applications/\($0).app"), name: $0, isApp: true) }
    private static let sampleFiles = [Hit(url: URL(fileURLWithPath: NSHomeDirectory() + "/Documents/Calendar 2027.pdf"), name: "Calendar 2027.pdf")]
}
