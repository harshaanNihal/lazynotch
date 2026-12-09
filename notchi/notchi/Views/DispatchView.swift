import AppKit
import SwiftUI

/// Starts a new Claude agent on a task: picks a folder and a profile, opens a Herdr tab there, hands it the task.
struct DispatchView: View {
    @Bindable private var store = DispatchStore.shared
    @FocusState private var isTaskFocused: Bool
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
            TextField(String(localized: "What should the new agent do?"), text: $store.task, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(3...5)
                .panelFont(size: 13)
                .foregroundColor(TerminalColors.primaryText)
                .focused($isTaskFocused)
                .padding(10 * panelScale)
                .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(NightPalette.well))
                .onSubmit(store.send)

            HStack(spacing: 8 * panelScale) {
                Menu {
                    ForEach(store.directories, id: \.path) { url in
                        Button(SetupState.abbreviatingHome(url)) { store.directory = url }
                    }
                    Divider()
                    Button(String(localized: "Choose folder…"), action: chooseFolder)
                } label: {
                    Label(store.directory?.lastPathComponent ?? String(localized: "Choose folder…"), systemImage: "folder")
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .menuStyle(.borderlessButton)
                .frame(maxWidth: 180 * panelScale)
                .fixedSize()

                Picker(String(localized: "Profile"), selection: $store.accountKey) {
                    ForEach(store.accounts, id: \.key) { account in
                        Text(account.name).tag(Optional(account.key))
                    }
                }
                .fixedSize()

                Spacer(minLength: 0)

                Button(action: store.send) {
                    Text(store.isSending ? String(localized: "Starting…") : String(localized: "Start agent"))
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                        .padding(.horizontal, 12 * panelScale)
                        .padding(.vertical, 6 * panelScale)
                        .background(Capsule().fill(store.canSend ? NightPalette.glow : NightPalette.slate))
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(!store.canSend)
                .help(store.startDisabledReason)
            }
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.secondaryText)

            Toggle(String(localized: "Use a new git worktree"), isOn: $store.useNewWorktree)
                .toggleStyle(.checkbox)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .disabled(store.directory != nil && !store.isInGitRepository)

            if let note = worktreeNote {
                Text(note)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
            }

            statusLine

            Text(HerdrService.isAvailable
                ? String(localized: "Opens a Herdr tab in the folder, starts Claude under the profile, and sends the task.")
                : String(localized: "Opens a tmux window in the folder, starts Claude under the profile, and sends the task."))
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
            Spacer(minLength: 0)
        }
        .onAppear {
            store.refreshOptions()
            isTaskFocused = true
        }
    }

    /// Why the worktree option is off, or what ticking it will make.
    private var worktreeNote: String? {
        guard store.directory != nil else { return nil }
        guard store.isInGitRepository else { return String(localized: "This folder isn't in a git repository.") }
        guard store.useNewWorktree, let directory = store.directory,
              let plan = try? MergeGuard.worktreeDestination(for: directory, task: store.trimmedTask) else { return nil }
        return String(localized: "New folder \(plan.destination.lastPathComponent) · branch notchdeck/\(plan.slug)")
    }

    @ViewBuilder
    private var statusLine: some View {
        if let step = store.step {
            HStack(spacing: 6) {
                ProcessingSpinner().accessibilityHidden(true)
                Text(step.label)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        } else if let status = store.status {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if store.statusIsError {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .panelIcon(size: 10, weight: .semibold)
                        .accessibilityHidden(true)
                }
                Text(status)
            }
            .panelFont(size: 11)
            .foregroundColor(store.statusIsError ? TerminalColors.red : TerminalColors.secondaryText)
        } else if !store.trimmedTask.isEmpty, !store.startDisabledReason.isEmpty {
            Text(store.startDisabledReason)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK { store.directory = panel.url }
    }
}
