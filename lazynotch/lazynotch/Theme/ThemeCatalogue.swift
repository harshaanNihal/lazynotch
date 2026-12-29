import Foundation
import Observation

/// The store's themes as they can be had right now: its own list, or the one that came with this version when it can't be reached.
@MainActor
struct ThemeCatalogue {
    let index: StoreIndex
    /// Why it is the built-in list, or nil when the store answered.
    let unreachable: String?
    private let client: ThemeStoreClient?

    static let bundled = ThemeCatalogue(index: .bundled, unreachable: nil, client: nil)

    static func load(_ client: ThemeStoreClient) async -> ThemeCatalogue {
        do { return ThemeCatalogue(index: try await client.index(), unreachable: nil, client: client) } catch {
            return ThemeCatalogue(index: .bundled, unreachable: error.localizedDescription, client: nil)
        }
    }

    /// A theme and its dark or light twin: Match system appearance needs both.
    func pair(_ id: String) throws -> [StoreIndex.Entry] {
        guard let entry = index.entry(id.lowercased()) else {
            if let unreachable { throw ThemeProblem("The store can't be reached, and \"\(id)\" isn't one of the themes that came with this version. \(unreachable)") }
            throw ThemeProblem("\"\(id)\" isn't in the store. Try: lazynotch theme search")
        }
        return [entry] + [entry.theme.twin.flatMap(index.entry)].compactMap(\.self)
    }

    @discardableResult
    func add(_ entry: StoreIndex.Entry, to library: ThemeLibrary) async throws -> ThemeFile {
        guard let client else { return try library.addBundled(entry) }
        return try library.add(entry, files: try await client.files(of: entry))
    }
}

/// What the Browse tab shows. It asks the store when the tab is opened, and not again until Look again.
@Observable
@MainActor
final class ThemeBrowser {
    static let shared = ThemeBrowser()
    nonisolated deinit {}

    struct Item: Identifiable {
        let entry: StoreIndex.Entry
        /// shortcut: a theme with its own picture is drawn without it until it is added, fetch it here once such themes are common.
        let pack: ThemePack
        var id: String { entry.id }
    }

    private(set) var catalogue: ThemeCatalogue?
    private(set) var items: [Item] = []
    private(set) var isLoading = false
    /// The theme being added or updated.
    private(set) var busyId: String?
    private(set) var problem: String?

    func load(again: Bool = false) async {
        guard !isLoading, again || catalogue == nil else { return }
        isLoading = true
        problem = nil
        let isOffline = CaptureMode.isOn || NSClassFromString("XCTestCase") != nil
        let loaded = isOffline ? .bundled : await ThemeCatalogue.load(ThemeStoreClient())
        items = loaded.index.themes.compactMap { entry in (try? entry.theme.pack()).map { Item(entry: entry, pack: $0) } }
        catalogue = loaded
        isLoading = false
    }

    func hasUpdate(_ id: String) -> Bool {
        catalogue.map { ThemeLibrary.shared.updates(in: $0.index).contains { $0.id == id } } ?? false
    }

    /// Adds it with its twin, or brings the one here up to date.
    func add(_ id: String) async {
        guard let catalogue, busyId == nil else { return }
        busyId = id
        problem = nil
        do {
            let library = ThemeLibrary.shared
            for entry in try catalogue.pair(id) where hasUpdate(entry.id) || !library.installed.contains(where: { $0.id == entry.id }) {
                try await catalogue.add(entry, to: library)
            }
        } catch { problem = error.localizedDescription }
        ThemeStore.shared.libraryChanged()
        busyId = nil
    }

    func remove(_ id: String) {
        problem = nil
        do { try ThemeLibrary.shared.remove(id) } catch { problem = error.localizedDescription }
        ThemeStore.shared.libraryChanged()
    }
}
