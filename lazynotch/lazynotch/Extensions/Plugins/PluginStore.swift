import AppKit
import Observation

/// The app's plugins: which are on, what each shows, and when each runs. Made only once a plugin was added.
@MainActor
@Observable
final class PluginStore {
    static let shared: PluginStore = {
        // Tests and captures never touch this Mac's own plugins.
        guard NSClassFromString("XCTestCase") != nil || CaptureMode.isOn else { return PluginStore() }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-tests-plugins-\(ProcessInfo.processInfo.processIdentifier)")
        return PluginStore(library: PluginLibrary(folder: folder), defaults: UserDefaults(suiteName: "notchdeck-tests-plugins") ?? .standard)
    }()
    /// The ids that are on, for the tabs. Written here only.
    static let onKey = "pluginsOn"
    /// Sent by the `lazynotch plugin` command after it changed the folder.
    static let changed = Notification.Name("com.lazynotch.plugins.changed")
    static let readoutPrefix = "plugin:"

    nonisolated deinit {}

    private(set) var plugins: [PluginLibrary.Installed] = []
    private(set) var memories: [String: PluginLibrary.Memory] = [:]
    private(set) var problems: [String: String] = [:]
    private(set) var running: Set<String> = []
    var active: [PluginLibrary.Installed] { plugins.filter(\.isOn) }

    @ObservationIgnored let library: PluginLibrary
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let say: @MainActor (PluginFile, String) -> Void
    @ObservationIgnored private var timer: Timer?
    /// Counts each time a plugin is changed, removed or switched, so a run from before that is thrown away.
    @ObservationIgnored private var generations: [String: Int] = [:]
    /// What was asked while a plugin was running: the latest, and never a click lost to a refresh.
    @ObservationIgnored private var waiting: [String: PluginRunner.Event] = [:]

    init(library: PluginLibrary = PluginLibrary(), defaults: UserDefaults = .standard, say: @escaping @MainActor (PluginFile, String) -> Void = PluginStore.showInNotch) {
        self.library = library
        self.defaults = defaults
        self.say = say
        reload()
    }

    /// At launch. A Mac without plugins builds nothing.
    static func startIfUsed() {
        guard !CaptureMode.isOn, NSClassFromString("XCTestCase") == nil else { return }
        DistributedNotificationCenter.default().addObserver(forName: changed, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { shared.reload() }
        }
        if FileManager.default.fileExists(atPath: PluginLibrary.defaultFolder.path) { _ = shared }
    }

    func reload() {
        let before = plugins
        plugins = library.installed()
        for old in before where !plugins.contains(old) {
            generations[old.id, default: 0] += 1
            waiting[old.id] = nil
        }
        for plugin in plugins where !before.contains(plugin) { memories[plugin.id] = library.memory(plugin.id) }
        let ids = Set(plugins.map(\.id))
        memories = memories.filter { ids.contains($0.key) }
        problems = problems.filter { entry in plugins.contains { $0.id == entry.key && before.contains($0) } }
        let on = active.map(\.id).joined(separator: ",")
        if defaults.string(forKey: Self.onKey) ?? "" != on { defaults.set(on, forKey: Self.onKey) }
        for plugin in active where !before.contains(plugin) { run(plugin.id) }

        // One look a minute, and only while a plugin that reminds is on.
        let reminds = active.contains { $0.file.needs.reminders }
        if reminds, timer == nil {
            timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
            timer?.tolerance = 10
        } else if !reminds {
            timer?.invalidate()
            timer = nil
        }
    }

    func tick(now: Date = Date()) {
        for plugin in active where plugin.file.needs.reminders && memories[plugin.id]?.isDue(now) == true { run(plugin.id, .init(kind: "timer"), now: now) }
    }

    /// The Tools page came up: refresh what has gone stale.
    func opened(now: Date = Date()) {
        for plugin in active where !plugin.file.needs.reminders && memories[plugin.id]?.isDue(now) != false { run(plugin.id, now: now) }
    }

    func run(_ id: String, _ event: PluginRunner.Event = .init(kind: "open"), now: Date = Date()) {
        Task { await runNow(id, event, now: now) }
    }

    /// One run at a time for each plugin, so its memory never forks.
    func runNow(_ id: String, _ event: PluginRunner.Event = .init(kind: "open"), now: Date = Date()) async {
        guard let plugin = active.first(where: { $0.id == id }) else { return }
        guard running.insert(id).inserted else {
            if waiting[id] == nil || ["press", "enter"].contains(event.kind) { waiting[id] = event }
            return
        }
        await runOnce(plugin, event, now: now)
        running.remove(id)
        if let next = waiting.removeValue(forKey: id) { await runNow(id, next) }
    }

    private func runOnce(_ plugin: PluginLibrary.Installed, _ event: PluginRunner.Event, now: Date) async {
        let id = plugin.id, generation = generations[id]
        // The command may have changed the folder a moment before its message gets here.
        func isStillWanted() -> Bool { generations[id] == generation && library.installed().contains(plugin) }
        var memory = memories[id] ?? .init()
        do {
            let answer = try await PluginRunner.run(code: plugin.code, needs: plugin.receipt.agreed, event: event, state: memory.state, now: now)
            guard isStillWanted() else { return }
            memory = .init(state: answer.state, items: answer.items, ranAt: now, again: answer.again)
            problems[id] = nil
            if let line = answer.say, !line.isEmpty { say(plugin.file, line) }
        } catch {
            guard isStillWanted() else { return }
            problems[id] = error.localizedDescription
            // What it last showed stays; it gets another go in fifteen minutes.
            memory.ranAt = now
            memory.again = 15
        }
        memories[id] = memory
        library.remember(memory, for: id)
    }

    func add(_ files: [String: Data]) throws {
        try library.add(files)
        reload()
    }

    // MARK: The store

    /// What the store has, once someone asked to see it.
    private(set) var listed: [PluginIndex.Entry]?
    private(set) var isLooking = false
    private(set) var busyId: String?
    @ObservationIgnored var client = ThemeStoreClient()

    func look() async throws {
        guard !isLooking else { return }
        isLooking = true
        defer { isLooking = false }
        listed = try await client.plugins()
    }

    func update(for id: String) -> PluginIndex.Entry? { library.updates(in: listed ?? []).first { $0.id == id } }

    /// Adds or updates one. Call it only after someone agreed to its needs.
    func add(_ entry: PluginIndex.Entry, replacing: PluginLibrary.Installed? = nil) async throws {
        guard busyId == nil else { return }
        busyId = entry.id
        defer { busyId = nil }
        try library.add(try await client.files(of: entry), source: PluginLibrary.Receipt.store, replacing: replacing)
        reload()
    }

    func set(_ id: String, on: Bool) throws {
        try library.set(id, on: on)
        reload()
    }

    func remove(_ id: String) throws {
        try library.remove(id)
        reload()
    }

    /// Grey words beside the notch, never amber: a reminder is not an agent that needs you.
    static func showInNotch(_ plugin: PluginFile, _ line: String) {
        guard !CallQuiet.shared.isQuiet else { return }
        EarReadoutController.shared.offer(EarReadout(sessionId: readoutPrefix + plugin.id, name: plugin.name, status: .quiet, ask: line, dwell: 12, now: Date()))
        SoundService.shared.playFocusChime()
    }
}
