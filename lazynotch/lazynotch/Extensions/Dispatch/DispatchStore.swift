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

/// Where a dispatch opens its agent: a Herdr tab, or a tmux window when Herdr isn't running.
nonisolated enum DispatchBackend: Sendable {
    case herdr, tmux

    /// Herdr or tmux is installed, running or not: enough to offer Dispatch. Starts nothing.
    nonisolated static var isInstalled: Bool {
        HerdrService.executablePath != nil || TerminalBackends.resolveExecutable(named: "tmux") != nil
    }

    /// Which backend Dispatch uses when both are installed. Herdr unless the user picked tmux.
    nonisolated static let choiceKey = "dispatchBackend"

    /// Looked up once: tabs read this while they draw. A new install shows after a relaunch, as Herdr's does.
    nonisolated static let bothInstalled =
        HerdrService.executablePath != nil && TerminalBackends.resolveExecutable(named: "tmux") != nil

    /// tmux is used when Herdr isn't installed, or when both are and the user chose tmux.
    nonisolated static func usesTmux(herdrInstalled: Bool, tmuxInstalled: Bool, choice: String?) -> Bool {
        !herdrInstalled || (tmuxInstalled && choice == "tmux")
    }

    @MainActor static func usesTmux(in defaults: UserDefaults = .standard) -> Bool {
        usesTmux(herdrInstalled: HerdrService.isAvailable, tmuxInstalled: bothInstalled, choice: defaults.string(forKey: choiceKey))
    }

    /// The tmux service is only built while Dispatch is on, so it never polls for a feature that is off.
    @MainActor static var current: DispatchBackend? { backend() }

    @MainActor static func backend(in defaults: UserDefaults = .standard) -> DispatchBackend? {
        if usesTmux(in: defaults), ExtensionID.dispatch.isOn(in: defaults), TmuxService.shared.isAvailable { return .tmux }
        // Also when tmux was chosen but has no session running: Dispatch stays usable, and `opensNote` names Herdr.
        return HerdrService.isAvailable ? .herdr : nil
    }

    /// Saves the choice and polls tmux only when it is the backend in use. tmux polling only feeds
    /// Dispatch's availability; Fleet and jump-to-terminal run their own tmux commands.
    @MainActor static func choose(_ backend: DispatchBackend, in defaults: UserDefaults = .standard) {
        defaults.set(backend == .tmux ? "tmux" : "herdr", forKey: choiceKey)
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
        }
    }

    var startedNote: String {
        switch self {
        case .herdr: String(localized: "Started in a new Herdr tab. It joins the flock on its first event.")
        case .tmux: String(localized: "Started in a new tmux window. It joins the flock on its first event.")
        }
    }

    func checkReady() throws {
        switch self {
        case .herdr: guard HerdrService.executablePath != nil else { throw DispatchError.herdrMissing }
        case .tmux: guard TmuxService.checkAvailability() else { throw TmuxDispatchError.noRunningServer }
        }
    }

    func launch(task: String, directory: URL, account: ClaudeAccount, onStep: @escaping @Sendable (DispatchStep) -> Void) async throws {
        switch self {
        case .herdr: try await HerdrService.dispatch(task: task, directory: directory, account: account, onStep: onStep)
        case .tmux: try TmuxService.dispatch(task: task, directory: directory, account: account)
        }
    }
}

/// Where each step of a dispatch stands, for the launch line under the prompt.
nonisolated struct LaunchProgress: Equatable, Sendable {
    enum State: Equatable, Sendable { case pending, running, done, failed(String) }

    let steps: [DispatchStep]
    private(set) var current: DispatchStep?
    private(set) var failure: String?
    private(set) var isFinished = false

    init(usesWorktree: Bool) {
        steps = DispatchStep.allCases.filter { usesWorktree || $0 != .worktree }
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
        if !showDispatch || !backendAvailable { return String(localized: "Sending a line to an agent needs Dispatch on, with Herdr or tmux running.") }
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
        launch(line, clearsDraft: false)
        return nil
    }

    func send() {
        guard canSend else { return }
        launch(trimmedTask, clearsDraft: true)
    }

    private func launch(_ text: String, clearsDraft: Bool) {
        guard !isSending, let directory, let account = accounts.first(where: { $0.key == accountKey }) else { return }
        let shouldCreateWorktree = useNewWorktree && isInGitRepository
        let backend = DispatchBackend.current ?? .tmux
        isSending = true
        status = nil
        statusIsError = false
        hatch = nil
        progress = LaunchProgress(usesWorktree: shouldCreateWorktree)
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
                progress?.advance(to: .tab)
                try await Task.detached { [weak self] in
                    try await backend.launch(task: text, directory: targetDirectory, account: account) { step in
                        Task { @MainActor in self?.progress?.advance(to: step) }
                    }
                }.value
                remember(directory)
                progress?.finish()
                hatch = (targetDirectory.path, startedAt)
                // Keep anything typed while the dispatch was running.
                if clearsDraft, trimmedTask == text { task = "" }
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
