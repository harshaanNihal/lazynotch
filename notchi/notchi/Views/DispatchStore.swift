import AppKit
import Observation
import SwiftUI

nonisolated enum DispatchStep: Sendable {
    case worktree, tab, claude

    var label: String {
        switch self {
        case .worktree: String(localized: "Creating worktree…")
        case .tab: String(localized: "Opening tab…")
        case .claude: String(localized: "Starting Claude…")
        }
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

    var task = ""
    var directory: URL?
    var accountKey: String?
    var useNewWorktree = false
    private(set) var status: String?
    private(set) var statusIsError = false
    private(set) var step: DispatchStep?
    private(set) var isSending = false
    private(set) var accounts: [ClaudeAccount] = []
    /// Folders agents already run in, then ones dispatched to before.
    private(set) var directories: [URL] = []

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

    func send() {
        guard canSend, let directory, let account = accounts.first(where: { $0.key == accountKey }) else { return }
        let text = trimmedTask
        let shouldCreateWorktree = useNewWorktree && isInGitRepository
        let useHerdr = HerdrService.isAvailable
        isSending = true
        status = nil
        statusIsError = false
        step = shouldCreateWorktree ? .worktree : .tab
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
                step = .tab
                try await Task.detached { [weak self] in
                    if useHerdr {
                        try await HerdrService.dispatch(task: text, directory: targetDirectory, account: account) { step in
                            Task { @MainActor in self?.step = step }
                        }
                    } else {
                        try TmuxService.dispatch(task: text, directory: targetDirectory, account: account)
                    }
                }.value
                remember(directory)
                // Keep anything typed while the dispatch was running.
                if trimmedTask == text { task = "" }
                finish(
                    useHerdr
                        ? String(localized: "Started in a new Herdr tab. It joins the flock on its first event.")
                        : String(localized: "Started in a new tmux window. It joins the flock on its first event."),
                    isError: false
                )
            } catch {
                finish(error.localizedDescription, isError: true)
            }
        }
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
