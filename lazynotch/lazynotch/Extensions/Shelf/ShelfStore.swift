import AppKit
import Observation

/// A kept file: a bookmark, never a copy, so removing it can't touch the file.
struct ShelfItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var bookmark: Data
    let name: String
    let added: Date
}

enum ShelfFile: Equatable {
    case at(URL), gone, unreadable

    var problem: String? {
        switch self {
        case .at: nil
        case .gone: String(localized: "File is gone")
        case .unreadable: String(localized: "Can't read this file")
        }
    }
}

/// The Shelf's list, newest first, saved in lazyNotch's Application Support folder.
@MainActor
@Observable
final class ShelfStore {
    static let shared = ShelfStore(file: CaptureMode.isOn ? nil : defaultFile)
    static let limit = 50

    nonisolated static var defaultFile: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("lazyNotch", isDirectory: true)
            .appendingPathComponent("shelf.json")
    }

    private(set) var items: [ShelfItem] = []
    /// The saved list could not be read whole; the tab says so.
    private(set) var couldNotReadList = false
    /// The old list still has to be moved aside, so the next save doesn't overwrite it.
    @ObservationIgnored private var mustSetAside = false
    /// nil in capture mode: sample items only, nothing read or written.
    private let file: URL?

    init(file: URL?) {
        self.file = file
        guard let file else {
            items = ["Invoice.pdf", "Header.png", "fonts.zip"].enumerated().map { index, name in
                ShelfItem(bookmark: Data(), name: name, added: Date(timeIntervalSinceNow: -Double(index) * 3600))
            }
            return
        }
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let entries = try? JSONDecoder().decode([Entry].self, from: Data(contentsOf: file))
        items = entries?.compactMap(\.item) ?? []
        couldNotReadList = entries.map { $0.count > items.count } ?? true
        mustSetAside = couldNotReadList
    }

    /// One saved entry; a bad one doesn't take the others with it.
    private struct Entry: Decodable {
        let item: ShelfItem?
        init(from decoder: Decoder) { item = try? ShelfItem(from: decoder) }
    }

    /// Keeps files and folders; anything else is ignored. A file already kept moves to the front. Returns how many were kept.
    @discardableResult
    func add(_ urls: [URL], now: Date = Date()) -> Int {
        let fresh = urls.filter(\.isFileURL).compactMap { url -> (path: String, item: ShelfItem)? in
            guard let bookmark = try? url.bookmarkData() else { return nil }
            return (url.standardizedFileURL.path, ShelfItem(bookmark: bookmark, name: url.lastPathComponent, added: now))
        }
        guard !fresh.isEmpty else { return 0 }
        let paths = Set(fresh.map(\.path))
        items.removeAll { Self.recordedPath($0).map(paths.contains) ?? false }
        items = Array((fresh.map(\.item) + items).prefix(Self.limit))
        save()
        return min(fresh.count, Self.limit)
    }

    func remove(_ item: ShelfItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items = []
        save()
    }

    /// Looks the file up, which may make macOS ask for folder access: call it for something the user did,
    /// or for a path `isProtected` clears.
    func resolve(_ item: ShelfItem) -> ShelfFile {
        var isStale = false
        do {
            let url = try URL(
                resolvingBookmarkData: item.bookmark, options: [.withoutUI, .withoutMounting],
                relativeTo: nil, bookmarkDataIsStale: &isStale
            )
            // A trashed file still resolves, inside the Trash.
            guard !url.pathComponents.contains(".Trash") else { return .gone }
            _ = try url.checkResourceIsReachable()
            if isStale, let bookmark = try? url.bookmarkData(), let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index].bookmark = bookmark
                save()
            }
            return .at(url)
        } catch {
            return (error as NSError).code == NSFileReadNoPermissionError ? .unreadable : .gone
        }
    }

    /// The path written inside the bookmark, read without touching the file.
    nonisolated static func recordedPath(_ item: ShelfItem) -> String? {
        URL.resourceValues(forKeys: [.pathKey], fromBookmarkData: item.bookmark)?.path
    }

    /// Folders where merely looking at a file can raise a macOS permission question.
    nonisolated static func isProtected(_ path: String, home: String = NSHomeDirectory()) -> Bool {
        let folders = ["Desktop", "Documents", "Downloads", "Library/Mobile Documents", "Library/CloudStorage"]
            .map { home + "/" + $0 + "/" } + ["/Volumes/"]
        return folders.contains { (path + "/").hasPrefix($0) }
    }

    /// What can be said about each file without a permission question, for the page as it opens.
    func quietProblems(
        isProtected: (String) -> Bool = { ShelfStore.isProtected($0) }
    ) -> [ShelfItem.ID: String] {
        var problems: [ShelfItem.ID: String] = [:]
        for item in items {
            guard let path = Self.recordedPath(item), !isProtected(path) else { continue }
            problems[item.id] = resolve(item).problem
        }
        return problems
    }

    private func save() {
        guard let file else { return }
        if mustSetAside, FileManager.default.fileExists(atPath: file.path) {
            // rename replaces an older copy in one step. If it fails, nothing is written over the unread list.
            guard rename(file.path, file.path + ".damaged") == 0 else { return }
        }
        mustSetAside = false
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(items).write(to: file, options: .atomic)
    }
}

/// What a button or a drop does with files, shared by the notch's places and the Shelf tab.
@MainActor
enum ShelfActions {
    /// macOS's own AirDrop sheet.
    static func airDrop(_ urls: [URL]) -> Bool {
        guard !urls.isEmpty, let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: urls) else { return false }
        NSApp.activate()
        service.perform(withItems: urls)
        return true
    }

    /// The agents a Shelf file can go to: only those at rest, as Return could approve a permission request that
    /// has just appeared. Herdr-only agents have no session, so their mood is all there is.
    static func resting(_ members: [FlockMember], sessions: [SessionData]) -> [FlockMember] {
        members.filter { member in
            (member.mood == .idle || member.mood == .asleep)
                && sessions.first { $0.id == member.id }?.isResting ?? true
        }
    }

    static func restingAgents() -> [FlockMember] {
        resting(ScreenHandoff.liveTargets(), sessions: SessionStore.shared.sortedSessions)
    }

    /// The same send Screens uses: the path is typed into the agent's prompt and submitted. Who is resting is
    /// asked again here, at the moment of the drop or the pick.
    static func give(
        _ url: URL,
        toAgent id: String,
        name: String,
        targets: @MainActor () -> [FlockMember] = restingAgents,
        resolve: @MainActor (FlockMember) -> TerminalTarget? = ScreenHandoff.target(for:),
        send: (TerminalTarget, String) async -> Bool = { await TerminalBackends.send(to: $0, text: $1) },
        namesAreHidden: () -> Bool = { CallQuiet.shared.isHidden }
    ) async -> String {
        guard await ScreenHandoff.give(url, toAgent: id, targets: targets, resolve: resolve, send: send) else {
            return String(localized: "Couldn't send")
        }
        // Asked after the send: a call may have started while it ran.
        return namesAreHidden() ? String(localized: "Sent") : String(localized: "Given to \(name)")
    }
}
