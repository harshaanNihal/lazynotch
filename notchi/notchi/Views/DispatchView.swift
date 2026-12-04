import AppKit
import SwiftUI

/// Starts a new Claude agent on a task: picks a folder and a profile, opens a Herdr tab there, hands it the task.
struct DispatchView: View {
    private static let recentDirectoriesKey = "dispatchRecentDirectories"

    @State private var task = ""
    @State private var directory: URL?
    @State private var accountKey: String?
    @State private var useNewWorktree = false
    @State private var status: String?
    @State private var statusIsError = false
    @State private var isSending = false

    private var accounts: [ClaudeAccount] {
        HerdrService.dispatchAccounts(ClaudeAccountStore.shared.accounts, excludedKeys: ClaudeAccountStore.excludedKeys())
    }

    /// Folders agents already run in, then ones dispatched to before.
    private var directories: [URL] {
        let live = SessionStore.shared.sortedSessions.map { URL(fileURLWithPath: $0.cwd, isDirectory: true) }
        let recent = (UserDefaults.standard.stringArray(forKey: Self.recentDirectoriesKey) ?? []).map { URL(fileURLWithPath: $0, isDirectory: true) }
        var seen = Set<String>()
        return (live + recent).filter { seen.insert($0.path).inserted }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField(String(localized: "What should the new agent do?"), text: $task, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(3...5)
                .panelFont(size: 13)
                .foregroundColor(TerminalColors.primaryText)
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NightPalette.well))
                .onSubmit { if canSend { send() } }

            HStack(spacing: 8) {
                Menu {
                    ForEach(directories, id: \.path) { url in
                        Button(SetupState.abbreviatingHome(url)) { directory = url }
                    }
                    Divider()
                    Button(String(localized: "Choose folder…"), action: chooseFolder)
                } label: {
                    Label(directory?.lastPathComponent ?? String(localized: "Folder"), systemImage: "folder")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Picker(String(localized: "Profile"), selection: $accountKey) {
                    ForEach(accounts, id: \.key) { account in
                        Text(account.name).tag(Optional(account.key))
                    }
                }
                .fixedSize()

                Spacer()

                Button(action: send) {
                    Text(isSending ? String(localized: "Starting…") : String(localized: "Start agent"))
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(canSend ? NightPalette.glow : NightPalette.slate))
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .help(startDisabledReason)
            }
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.secondaryText)

            Toggle(String(localized: "Use a new git worktree"), isOn: $useNewWorktree)
                .toggleStyle(.checkbox)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .accessibilityLabel(String(localized: "Use a new git worktree"))

            if let status {
                Text(status)
                    .panelFont(size: 11)
                    .foregroundColor(statusIsError ? TerminalColors.red : TerminalColors.secondaryText)
            }

            Text(HerdrService.isAvailable
                ? "Opens a Herdr tab in the folder, starts Claude under the profile, and sends the task."
                : "Opens a tmux window in the folder, starts Claude under the profile, and sends the task.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
            Spacer(minLength: 0)
        }
        .onAppear {
            if directory == nil { directory = directories.first }
            if accountKey == nil { accountKey = (accounts.first(where: \.isNotchiEnabled) ?? accounts.first)?.key }
        }
    }

    /// Why Start is disabled; empty when it is enabled.
    private var startDisabledReason: String {
        if task.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return String(localized: "Type what the agent should do") }
        if directory == nil { return String(localized: "Choose a folder") }
        if accountKey == nil { return String(localized: "Choose a profile") }
        return ""
    }

    private var canSend: Bool {
        !isSending && directory != nil && accountKey != nil && !task.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK { directory = panel.url }
    }

    private func send() {
        guard let directory, let account = accounts.first(where: { $0.key == accountKey }) else { return }
        let text = task.trimmingCharacters(in: .whitespacesAndNewlines)
        let shouldCreateWorktree = useNewWorktree
        let useHerdr = HerdrService.isAvailable
        isSending = true
        status = nil
        statusIsError = false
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
                            throw DispatchError.agentDidNotStart
                        }
                        return try MergeGuard.createWorktree(for: directory, task: text)
                    }
                    return directory
                }.value
                try await Task.detached {
                    if useHerdr {
                        try await HerdrService.dispatch(task: text, directory: targetDirectory, account: account)
                    } else {
                        try TmuxService.dispatch(task: text, directory: targetDirectory, account: account)
                    }
                }.value
                remember(directory)
                task = ""
                statusIsError = false
                status = useHerdr
                    ? String(localized: "Started in a new Herdr tab. It joins the flock on its first event.")
                    : String(localized: "Started in a new tmux window. It joins the flock on its first event.")
            } catch {
                statusIsError = true
                status = error.localizedDescription
            }
            isSending = false
        }
    }

    private func remember(_ url: URL) {
        let paths = [url.path] + (UserDefaults.standard.stringArray(forKey: Self.recentDirectoriesKey) ?? []).filter { $0 != url.path }
        UserDefaults.standard.set(Array(paths.prefix(8)), forKey: Self.recentDirectoriesKey)
    }
}
