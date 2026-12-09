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

    var label: String {
        switch self {
        case .worktree: String(localized: "Creating worktree…")
        case .tab: String(localized: "Opening tab…")
        case .claude: String(localized: "Starting Claude…")
        case .task: String(localized: "Sending the task…")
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
    var directory: URL?
    var accountKey: String?
    var useNewWorktree = false
    private(set) var status: String?
    private(set) var statusIsError = false
    private(set) var step: DispatchStep?
    /// The launch line's steps; kept after the dispatch ends so the line still reads as a record.
    private(set) var progress: LaunchProgress?
    /// The agent just started: its folder and when, so its first hook event can be matched to it.
    private(set) var hatch: (directory: String, since: Date)?
    private(set) var isSending = false
    private(set) var accounts: [ClaudeAccount] = []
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

    var isInGitRepository: Bool {
        guard let directory else { return false }
        return GitBranchReader.roots(forRepositoryAt: directory.path) != nil
    }

    /// Re-reads the folder and profile choices, and fills a missing selection.
    func refreshOptions() {
        accounts = HerdrService.dispatchAccounts(ClaudeAccountStore.shared.accounts, excludedKeys: ClaudeAccountStore.excludedKeys())
        let live = SessionStore.shared.sortedSessions.map { URL(fileURLWithPath: $0.cwd, isDirectory: true) }
        let recent = (UserDefaults.standard.stringArray(forKey: Self.recentDirectoriesKey) ?? []).map { URL(fileURLWithPath: $0, isDirectory: true) }
        var seen = Set<String>()
        directories = (live + recent).filter { seen.insert($0.path).inserted }
        if directory == nil { directory = directories.first }
        if accountKey == nil || !accounts.contains(where: { $0.key == accountKey }) {
            accountKey = (accounts.first(where: \.isNotchiEnabled) ?? accounts.first)?.key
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
        let defaults = UserDefaults.standard
        if let reason = Self.lineBlockReason(
            showDispatch: defaults.object(forKey: AppSettings.showDispatchSectionKey) as? Bool ?? true,
            backendAvailable: HerdrService.isAvailable || TmuxService.shared.isAvailable,
            accountKey: accountKey, excludedKeys: ClaudeAccountStore.excludedKeys(),
            hasDirectory: directory != nil, isSending: isSending
        ) { return reason }
        let draft = task
        task = line
        send()
        task = draft
        return nil
    }

    func send() {
        guard canSend, let directory, let account = accounts.first(where: { $0.key == accountKey }) else { return }
        let text = trimmedTask
        let shouldCreateWorktree = useNewWorktree && isInGitRepository
        let useHerdr = HerdrService.isAvailable
        isSending = true
        status = nil
        statusIsError = false
        step = shouldCreateWorktree ? .worktree : .tab
        hatch = nil
        var launch = LaunchProgress(usesWorktree: shouldCreateWorktree)
        launch.advance(to: step ?? .tab)
        progress = launch
        let startedAt = Date()
        Task {
            do {
                let targetDirectory = try await Task.detached { () -> URL in
                    if shouldCreateWorktree {
                        if useHerdr {
                            guard HerdrService.executablePath != nil else { throw DispatchError.herdrMissing }
                        } else {
                            guard TmuxService.checkAvailability() else { throw TmuxDispatchError.noRunningServer }
                        }
                        guard !ClaudeAccountStore.excludedKeys().contains(account.key) else {
                            throw DispatchError.accountExcluded
                        }
                        return try MergeGuard.createWorktree(for: directory, task: text)
                    }
                    return directory
                }.value
                advance(to: .tab)
                try await Task.detached { [weak self] in
                    if useHerdr {
                        try await HerdrService.dispatch(task: text, directory: targetDirectory, account: account) { step in
                            Task { @MainActor in self?.advance(to: step) }
                        }
                    } else {
                        try TmuxService.dispatch(task: text, directory: targetDirectory, account: account)
                    }
                }.value
                remember(directory)
                progress?.finish()
                hatch = (targetDirectory.path, startedAt)
                // Keep anything typed while the dispatch was running.
                if trimmedTask == text { task = "" }
                finish(
                    useHerdr
                        ? String(localized: "Started in a new Herdr tab. It joins the flock on its first event.")
                        : String(localized: "Started in a new tmux window. It joins the flock on its first event."),
                    isError: false
                )
            } catch {
                progress?.fail(error.localizedDescription)
                finish(error.localizedDescription, isError: true)
            }
        }
    }

    private func advance(to step: DispatchStep) {
        self.step = step
        progress?.advance(to: step)
    }

    private func finish(_ message: String, isError: Bool) {
        step = nil
        isSending = false
        statusIsError = isError
        status = message
        AccessibilityNotification.Announcement(message).post()
    }

    private func remember(_ url: URL) {
        let paths = [url.path] + (UserDefaults.standard.stringArray(forKey: Self.recentDirectoriesKey) ?? []).filter { $0 != url.path }
        UserDefaults.standard.set(Array(paths.prefix(8)), forKey: Self.recentDirectoriesKey)
    }
}
