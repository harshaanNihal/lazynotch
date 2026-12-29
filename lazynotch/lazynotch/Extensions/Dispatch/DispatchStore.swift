import AppKit
import Observation
import SwiftUI

nonisolated enum DispatchStep: Int, Sendable, CaseIterable {
    case worktree, tab, claude, task

    /// The short name on the launch line.
    var title: String {
        switch self {
        case .worktree: String(localized: "Worktree")
        case .tab: String(localized: "Tab")
        case .claude: String(localized: "Claude")
        case .task: String(localized: "Task")
        }
    }
}

/// Where a dispatch starts its agent: a Herdr tab, a tmux window, or in the background with no terminal at all.
nonisolated enum DispatchBackend: String, Sendable, CaseIterable {
    case herdr, tmux, background

    var name: String {
        switch self {
        case .herdr: "Herdr"
        case .tmux: "tmux"
        case .background: String(localized: "No terminal")
        }
    }

    /// The ones this Mac can use, running or not. Looked up once: tabs read this while they draw.
    /// A new install shows after a relaunch, as Herdr's does.
    nonisolated static let installed: [DispatchBackend] = allCases.filter {
        switch $0 {
        case .herdr: HerdrService.executablePath != nil
        case .tmux: TerminalBackends.resolveExecutable(named: "tmux") != nil
        case .background: BackgroundAgents.executablePath != nil
        }
    }

    /// Enough to offer Dispatch. Starts nothing.
    nonisolated static var isInstalled: Bool { !installed.isEmpty }

    /// The user's pick; without one, Herdr, then tmux, then no terminal.
    nonisolated static let choiceKey = "dispatchBackend"

    /// What Dispatch would use, before asking whether tmux has a session running.
    nonisolated static func preferred(installed: [DispatchBackend], choice: String?) -> DispatchBackend? {
        choice.flatMap(DispatchBackend.init(rawValue:)).flatMap { installed.contains($0) ? $0 : nil }
            ?? [.herdr, .tmux, .background].first(where: installed.contains)
    }

    /// tmux with no session running can't open a window, so Dispatch stays usable with the next one.
    nonisolated static func usable(installed: [DispatchBackend], choice: String?, tmuxIsRunning: () -> Bool) -> DispatchBackend? {
        guard preferred(installed: installed, choice: choice) == .tmux else { return preferred(installed: installed, choice: choice) }
        return tmuxIsRunning() ? .tmux : preferred(installed: installed.filter { $0 != .tmux }, choice: nil)
    }

    @MainActor private static func usesTmux(in defaults: UserDefaults) -> Bool {
        preferred(installed: installed, choice: defaults.string(forKey: choiceKey)) == .tmux
    }

    @MainActor static var current: DispatchBackend? { backend() }

    /// The tmux service is only built while Dispatch is on, so it never polls for a feature that is off.
    @MainActor static func backend(in defaults: UserDefaults = .standard) -> DispatchBackend? {
        usable(installed: installed, choice: defaults.string(forKey: choiceKey)) {
            ExtensionID.dispatch.isOn(in: defaults) && TmuxService.shared.isAvailable
        }
    }

    /// Saves the choice and polls tmux only when it is the backend in use. tmux polling only feeds
    /// Dispatch's availability; Fleet and jump-to-terminal run their own tmux commands.
    @MainActor static func choose(_ backend: DispatchBackend, in defaults: UserDefaults = .standard) {
        defaults.set(backend.rawValue, forKey: choiceKey)
        syncPolling(in: defaults)
    }

    @MainActor static func syncPolling(in defaults: UserDefaults = .standard) {
        if ExtensionID.dispatch.isOn(in: defaults), usesTmux(in: defaults) {
            TmuxService.shared.startPolling()
        } else {
            TmuxService.stopIfCreated()
        }
    }

    var opensNote: String {
        switch self {
        case .herdr: String(localized: "Opens a Herdr tab in the folder and starts Claude with your task.")
        case .tmux: String(localized: "Opens a tmux window in the folder and starts Claude with your task.")
        case .background: String(localized: "Starts Claude in the folder without a terminal. You can open it in one later.")
        }
    }

    var startedNote: String {
        switch self {
        case .herdr: String(localized: "Started in a new Herdr tab. It joins the flock on its first event.")
        case .tmux: String(localized: "Started in a new tmux window. It joins the flock on its first event.")
        case .background: String(localized: "Started without a terminal. It joins the flock on its first event.")
        }
    }

    var resumedNote: String {
        switch self {
        case .herdr: String(localized: "Opened in a new Herdr tab.")
        case .tmux: String(localized: "Opened in a new tmux window.")
        case .background: String(localized: "Opened in a terminal window.")
        }
    }

    /// Goes on with an ended session. Without Herdr or tmux it opens in the Mac's terminal app: someone has to type in it.
    /// `isLive`: lazyNotch sees it running, which counts when Claude's own list can't be read.
    func resume(_ session: PastSession, account: ClaudeAccount, isLive: Bool = false) async throws {
        guard !ClaudeAccountStore.excludedKeys().contains(account.key) else { throw BackgroundAgentError.excludedAccount }
        let isOpen = BackgroundAgents.openSessions(configDirectory: session.configDirectory).first { $0.id == session.id }
        // One without a terminal can be opened in one; one that has a terminal can't be opened again.
        guard isOpen?.isBackground ?? !isLive else { throw BackgroundAgentError.alreadyOpen }
        if self == .background || isOpen != nil {
            let id = isOpen == nil ? nil : BackgroundAgents.attachId(forSession: session.id)
            guard await BackgroundAgents.openInTerminal(
                arguments: id.map { ["attach", $0] } ?? ["--resume", session.id],
                directory: session.directory.path, configDir: BackgroundAgents.configDir(session.configDirectory)
            ) else { throw BackgroundAgentError.terminalNotOpened }
            return
        }
        try await launch(task: session.title, directory: session.directory, account: account, options: AgentStartOptions(resume: session.id)) { _ in }
    }

    func checkReady() throws {
        switch self {
        case .herdr: guard HerdrService.executablePath != nil else { throw DispatchError.herdrMissing }
        case .tmux: guard TmuxService.checkAvailability() else { throw TmuxDispatchError.noRunningServer }
        case .background: guard BackgroundAgents.executablePath != nil else { throw BackgroundAgentError.claudeMissing }
        }
    }

    func launch(
        task: String, directory: URL, account: ClaudeAccount, options: AgentStartOptions, onStep: @escaping @Sendable (DispatchStep) -> Void
    ) async throws {
        var options = options
        if self != .background, options.resume == nil { options.sessionId = UUID().uuidString.lowercased() }
        var id = options.resume ?? options.sessionId
        switch self {
        case .herdr: try await HerdrService.dispatch(task: task, directory: directory, account: account, options: options, onStep: onStep)
        case .tmux: try TmuxService.dispatch(task: task, directory: directory, account: account, options: options)
        case .background: id = try BackgroundAgents.start(task: task, directory: directory, account: account, options: options)
        }
        if let id { AgentSleeper.remember(id, configDirectory: account.directory) }
    }
}

/// Where each step of a dispatch stands, for the launch line under the prompt.
nonisolated struct LaunchProgress: Equatable, Sendable {
    enum State: Equatable, Sendable { case pending, running, done, failed(String) }

    let steps: [DispatchStep]
    private(set) var current: DispatchStep?
    private(set) var failure: String?
    private(set) var isFinished = false

    init(usesWorktree: Bool, opensTab: Bool = true) {
        steps = DispatchStep.allCases.filter { (usesWorktree || $0 != .worktree) && (opensTab || $0 != .tab) }
        current = steps.first
    }

    mutating func advance(to step: DispatchStep) { if steps.contains(step) { current = step } }
    mutating func fail(_ message: String) { failure = message }
    mutating func finish() { isFinished = true }

    func state(of step: DispatchStep) -> State {
        if isFinished { return .done }
        guard let current, let at = steps.firstIndex(of: step), let now = steps.firstIndex(of: current) else { return .pending }
        if at < now { return .done }
        if at > now { return .pending }
        return failure.map(State.failed) ?? .running
    }
}

/// Dispatch's state, behind the prompt line's agent mode. It lives here rather than in the view so a typed task, the folder and profile,
/// and a dispatch in flight survive the panel collapsing or another tab being selected.
@MainActor
@Observable
final class DispatchStore {
    static let shared = DispatchStore()

    private static let recentDirectoriesKey = "dispatchRecentDirectories"

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let hatchLandingId = "hatch-flight"

    /// True while the hatched creature flies to the strip; the strip's column takes the matching id only then.
    var flightActive = false

    var task = ""
    var directory: URL? {
        didSet {
            if directory != oldValue {
                isInGitRepository = Self.checkGitRepository(for: directory)
            }
        }
    }
    var accountKey: String?
    var useNewWorktree = false
    var model: AgentStartOptions.Model?
    var effort: AgentStartOptions.Effort?
    /// Files the agent is told to look at: pasted pictures and picked files.
    private(set) var files: [URL] = []
    static let maxFiles = 5
    /// The prompt line is an agent's task and on screen, so a pasted picture belongs to it.
    var isLineVisible = false
    var pictures = DispatchPictures()
    private var draft = UUID()
    private(set) var isInGitRepository = false
    private(set) var status: String?
    private(set) var statusIsError = false
    /// The launch line's steps; kept after the dispatch ends so the line still reads as a record.
    private(set) var progress: LaunchProgress?
    /// The agent just started: its folder and when, so its first hook event can be matched to it.
    private(set) var hatch: (directory: String, since: Date)?
    private(set) var isSending = false
    private(set) var accounts: [ClaudeAccount] = []
    /// The folder chip's name: the last component, or `parent/name` when another listed folder shares it.
    nonisolated static func chipName(for directory: URL, among directories: [URL]) -> String {
        let name = directory.lastPathComponent
        let clash = directories.contains { $0.standardizedFileURL.path != directory.standardizedFileURL.path && $0.lastPathComponent == name }
        guard clash else { return name }
        return "\(directory.deletingLastPathComponent().lastPathComponent)/\(name)"
    }

    /// Folders agents already run in, then ones dispatched to before.
    private(set) var directories: [URL] = []

    /// The session the last dispatch became, once its first hook event has put it in the flock.
    var hatchedSession: SessionData? {
        guard let hatch else { return nil }
        return SessionStore.shared.stableSessions.first {
            Self.isHatch(cwd: $0.cwd, startedAt: $0.sessionStartTime, directory: hatch.directory, since: hatch.since)
        }
    }

    /// A session is the dispatched agent when it runs in the folder and began after Start (a second of clock slack).
    nonisolated static func isHatch(cwd: String, startedAt: Date, directory: String, since: Date) -> Bool {
        func resolved(_ path: String) -> String { URL(fileURLWithPath: path).resolvingSymlinksInPath().path }
        return startedAt >= since.addingTimeInterval(-1) && resolved(cwd) == resolved(directory)
    }

    var trimmedTask: String { task.trimmingCharacters(in: .whitespacesAndNewlines) }

    var canSend: Bool { !isSending && directory != nil && accountKey != nil && !trimmedTask.isEmpty }

    /// Why Start is disabled; empty when it is enabled.
    var startDisabledReason: String {
        if trimmedTask.isEmpty { return String(localized: "Type what the agent should do") }
        if directory == nil { return String(localized: "Choose a folder") }
        if accountKey == nil { return accounts.isEmpty ? Self.noProfileNote : String(localized: "Choose a profile") }
        return ""
    }

    static var noProfileNote: String { String(localized: "Turn a Claude profile on in Settings to dispatch.") }

    private static func checkGitRepository(for directory: URL?) -> Bool {
        guard let directory else { return false }
        return GitBranchReader.roots(forRepositoryAt: directory.path) != nil
    }

    /// Re-reads the folder and profile choices, and fills a missing selection.
    func refreshOptions() {
        accounts = HerdrService.dispatchAccounts(ClaudeAccountStore.shared.accounts, excludedKeys: ClaudeAccountStore.excludedKeys())
        // A Devin cloud session has no folder here, and an empty path would read as lazyNotch's own.
        let live = SessionStore.shared.sortedSessions.filter { !$0.cwd.isEmpty }.map { URL(fileURLWithPath: $0.cwd, isDirectory: true) }
        let recent = (UserDefaults.standard.stringArray(forKey: Self.recentDirectoriesKey) ?? []).map { URL(fileURLWithPath: $0, isDirectory: true) }
        var seen = Set<String>()
        directories = (live + recent).filter { seen.insert($0.path).inserted }
        if directory == nil { directory = directories.first }
        isInGitRepository = Self.checkGitRepository(for: directory)
        if accountKey == nil || !accounts.contains(where: { $0.key == accountKey }) {
            accountKey = (accounts.first(where: \.isLazyNotchEnabled) ?? accounts.first)?.key
        }
    }

    /// Picks a live session's folder and the profile it runs under: "one more like this".
    func choose(session: SessionData) {
        directory = URL(fileURLWithPath: session.cwd, isDirectory: true)
        if let key = Self.accountKey(forConfigDirectory: session.claudeConfigDirectory, in: accounts) { accountKey = key }
    }

    /// The profile a session's config directory belongs to; no directory means the default profile.
    nonisolated static func accountKey(forConfigDirectory directory: URL?, in accounts: [ClaudeAccount]) -> String? {
        if let directory {
            let key = ClaudeAccountStore.key(for: directory)
            return accounts.first { $0.key == key }?.key
        }
        return accounts.first(where: \.isDefault)?.key
    }

    /// Why a Notes line can't go to an agent now; nil when it can.
    static func lineBlockReason(
        showDispatch: Bool, backendAvailable: Bool, accountKey: String?, excludedKeys: Set<String>, hasDirectory: Bool, isSending: Bool
    ) -> String? {
        if !showDispatch || !backendAvailable { return String(localized: "Sending a line to an agent needs Dispatch on, and Claude Code installed.") }
        if let accountKey, excludedKeys.contains(accountKey) { return noProfileNote }
        if accountKey == nil { return noProfileNote }
        if !hasDirectory { return String(localized: "Start an agent from Dispatch once to choose a folder.") }
        if isSending { return String(localized: "An agent is already starting.") }
        return nil
    }

    /// Starts a Claude task from a Notes line with the folder and profile Dispatch would pick; returns why not, if it can't.
    /// The prompt line's own draft is left as it was.
    func startFromNotes(_ line: String) -> String? {
        refreshOptions()
        if let reason = Self.lineBlockReason(
            showDispatch: ExtensionID.dispatch.isOn(),
            backendAvailable: DispatchBackend.current != nil,
            accountKey: accountKey, excludedKeys: ClaudeAccountStore.excludedKeys(),
            hasDirectory: directory != nil, isSending: isSending
        ) { return reason }
        launch(line, files: [], clearsDraft: false)
        return nil
    }

    // MARK: Earlier sessions

    private static let pinnedKey = "dispatchPinnedSessions"
    /// Read when the page shows, never while it is closed.
    private(set) var pastSessions: [PastSession] = []
    private(set) var pinnedSessions = Set(UserDefaults.standard.stringArray(forKey: pinnedKey) ?? [])
    private(set) var isResuming = false
    private(set) var resumeNote: (text: String, isError: Bool)?
    /// Shows the sessions of one folder only.
    var pastFolder: URL?

    func loadPastSessions() async {
        #if DEBUG
        // Sample sessions for the docs pictures; this Mac's own are never read there.
        if CaptureMode.isOn {
            pastSessions = [
                ("Fix the checkout total", "web-app", 0.4), ("Why the login test is flaky", "api", 3), ("Dark mode for settings", "web-app", 26),
                ("Write the release notes", "docs", 50), ("Speed up the image import", "api", 75), ("Move the config to TOML", "tools", 120),
            ].enumerated().map { index, sample in
                PastSession(
                    id: "sample-\(index)", title: sample.0, directory: URL(fileURLWithPath: "/tmp/\(sample.1)", isDirectory: true),
                    configDirectory: URL(fileURLWithPath: "/tmp/.claude", isDirectory: true), lastUsed: Date(timeIntervalSinceNow: -sample.2 * 3600)
                )
            }
            pinnedSessions = ["sample-2"]
            return
        }
        #endif
        let directories = accounts.map(\.directory)
        let pinned = pinnedSessions
        files.removeAll { !FileManager.default.fileExists(atPath: $0.path) } // pasted pictures go when Dispatch is switched off
        let live = Self.liveIds
        let open = await Task.detached(priority: .utility) { live.union(directories.flatMap { BackgroundAgents.openSessions(configDirectory: $0).map(\.id) }) }.value
        let loaded = await PastSessions.load(configDirectories: directories, pinned: pinned, open: open)
        guard !Task.isCancelled else { return }
        pastSessions = loaded
        if let pastFolder, !loaded.contains(where: { $0.directory == pastFolder }) { self.pastFolder = nil }
    }

    func togglePin(_ session: PastSession) {
        if pinnedSessions.remove(session.id) == nil { pinnedSessions.insert(session.id) }
        UserDefaults.standard.set(pinnedSessions.sorted(), forKey: Self.pinnedKey)
    }

    /// Sessions running now as far as lazyNotch knows: from hooks, Herdr and the process list.
    private static var liveIds: Set<String> {
        Set(SessionStore.shared.sortedSessions.map(\.rawSessionId))
            .union(HerdrService.shared.unhookedAgents.compactMap(\.sessionId))
            .union(ProcessDiscoveryService.shared.agents.compactMap(\.sessionId))
    }

    func resume(_ session: PastSession) {
        let key = ClaudeAccountStore.key(for: session.configDirectory)
        guard !isResuming, let account = accounts.first(where: { $0.key == key }) else { return }
        let backend = DispatchBackend.current ?? .background
        isResuming = true
        resumeNote = (String(localized: "Opening…"), false)
        let isLive = Self.liveIds.contains(session.id)
        Task {
            do {
                try await Task.detached { try await backend.resume(session, account: account, isLive: isLive) }.value
                resumeNote = (backend.resumedNote, false)
                pastSessions.removeAll { $0.id == session.id }
            } catch {
                resumeNote = (error.localizedDescription, true)
            }
            isResuming = false
            if let text = resumeNote?.text { AccessibilityNotification.Announcement(text).post() }
        }
    }

    func send() {
        guard canSend else { return }
        launch(trimmedTask, files: files, clearsDraft: true)
    }

    // MARK: Pictures and files

    func attach(_ urls: [URL]) {
        for url in urls where files.count < Self.maxFiles && !files.contains(url) { files.append(url) }
    }

    func detach(_ url: URL) {
        files.removeAll { $0 == url }
        pictures.remove(url)
    }

    /// Takes copied files, or a copied picture. Copied text is left for the text field.
    func pasteAttachments(from pasteboard: NSPasteboard = .general) -> Bool {
        guard isLineVisible, files.count < Self.maxFiles else { return false }
        let copied = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        if !copied.isEmpty {
            attach(copied.filter { !$0.hasDirectoryPath })
            return true
        }
        guard pasteboard.string(forType: .string) == nil, let image = NSImage(pasteboard: pasteboard),
              let png = image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?.representation(using: .png, properties: [:]),
              let file = try? pictures.save(png, draft: draft) else { return false }
        attach([file])
        return true
    }

    private func launch(_ text: String, files: [URL], clearsDraft: Bool) {
        guard !isSending, let directory, let account = accounts.first(where: { $0.key == accountKey }) else { return }
        let shouldCreateWorktree = useNewWorktree && isInGitRepository
        let backend = DispatchBackend.current ?? .background
        isSending = true
        status = nil
        statusIsError = false
        hatch = nil
        progress = LaunchProgress(usesWorktree: shouldCreateWorktree, opensTab: backend != .background)
        let options = AgentStartOptions(model: model, effort: effort, files: files)
        let startedAt = Date()
        Task {
            // Set once the worktree exists, so a launch that fails after it can name the folder left behind.
            var createdWorktree: URL?
            do {
                let targetDirectory = try await Task.detached { () -> URL in
                    if shouldCreateWorktree {
                        try backend.checkReady()
                        guard !ClaudeAccountStore.excludedKeys().contains(account.key) else {
                            throw DispatchError.accountExcluded
                        }
                        return try MergeGuard.createWorktree(for: directory, task: text)
                    }
                    return directory
                }.value
                if shouldCreateWorktree { createdWorktree = targetDirectory }
                progress?.advance(to: backend == .background ? .claude : .tab)
                try await Task.detached { [weak self] in
                    try await backend.launch(task: text, directory: targetDirectory, account: account, options: options) { step in
                        Task { @MainActor in self?.progress?.advance(to: step) }
                    }
                }.value
                remember(directory)
                progress?.finish()
                hatch = (targetDirectory.path, startedAt)
                // Keep anything typed while the dispatch was running.
                if clearsDraft {
                    if trimmedTask == text { task = "" }
                    // The agent still has to read them, so the pictures stay until their week is up.
                    self.files.removeAll(where: files.contains)
                    draft = UUID()
                }
                finish(backend.startedNote, isError: false)
            } catch {
                let message = Self.failureMessage(error.localizedDescription, leftWorktree: createdWorktree)
                progress?.fail(message)
                finish(message, isError: true)
            }
        }
    }

    /// A failed launch leaves its worktree on disk; the message names it so the user can reuse or remove it. It isn't deleted for them.
    nonisolated static func failureMessage(_ base: String, leftWorktree: URL?) -> String {
        guard let leftWorktree else { return base }
        return base + " " + String(localized: "The worktree was left at \(leftWorktree.path).")
    }

    private func finish(_ message: String, isError: Bool) {
        isSending = false
        statusIsError = isError
        status = message
        // The message can name a project's worktree.
        if !CallQuiet.shared.isQuiet { AccessibilityNotification.Announcement(message).post() }
    }

    private func remember(_ url: URL) {
        let paths = [url.path] + (UserDefaults.standard.stringArray(forKey: Self.recentDirectoriesKey) ?? []).filter { $0 != url.path }
        UserDefaults.standard.set(Array(paths.prefix(8)), forKey: Self.recentDirectoriesKey)
    }
}
