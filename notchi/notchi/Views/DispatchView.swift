import AppKit
import SwiftUI

/// What the prompt line's agent mode adds under it: folder and profile chips, Start, the worktree option and progress.
/// Opens a Herdr tab (or a tmux window) in the folder, starts Claude under the profile and hands it the task.
struct DispatchControls: View {
    @Bindable private var store = DispatchStore.shared
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            HStack(spacing: 6 * panelScale) {
                DispatchChip(caption: String(localized: "Folder"), value: store.directory?.lastPathComponent ?? String(localized: "Choose folder…")) {
                    ForEach(store.directories, id: \.path) { url in
                        Button(SetupState.abbreviatingHome(url)) { store.directory = url }
                    }
                    Divider()
                    Button(String(localized: "Choose folder…"), action: chooseFolder)
                }

                if !store.accounts.isEmpty {
                    let selected = store.accounts.first { $0.key == store.accountKey }
                    DispatchChip(caption: String(localized: "Profile"), value: selected?.name ?? String(localized: "Choose a profile")) {
                        Picker(String(localized: "Profile"), selection: $store.accountKey) {
                            ForEach(store.accounts, id: \.key) { account in
                                Text(account.name).tag(Optional(account.key))
                            }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                }

                Spacer(minLength: 0)

                Button(action: store.send) {
                    Text(store.isSending ? String(localized: "Starting…") : String(localized: "Start agent"))
                        .panelFont(size: 11, weight: .semibold)
                        // Disabled sits in a plain well with Dusk Slate Text, so the page's main action stays readable.
                        .foregroundColor(store.canSend ? ThemeStore.shared.resolved.palette.onAccent : TerminalColors.dimmedText)
                        .padding(.horizontal, 10 * panelScale)
                        .frame(height: 22 * panelScale)
                        .background(Capsule().fill(store.canSend ? NightPalette.glow : NightPalette.well))
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(!store.canSend)
                .help(store.canSend ? String(localized: "Return starts it") : store.startDisabledReason)
            }

            Toggle(String(localized: "Use a new git worktree"), isOn: $store.useNewWorktree)
                .toggleStyle(RingCheckboxStyle())
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .disabled(store.directory != nil && !store.isInGitRepository)

            if let note = worktreeNote {
                Text(note)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
            }

            statusLine
        }
        .onAppear(perform: store.refreshOptions)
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
        } else if store.accounts.isEmpty {
            // Shown before anything is typed: with no profile there is nothing to pick.
            Text(DispatchStore.noProfileNote)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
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

/// A folder or profile choice drawn in the panel's inks: Mist caption, Moon value, on a well.
private struct DispatchChip<Items: View>: View {
    let caption: String
    let value: String
    @ViewBuilder let items: () -> Items
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Menu(content: items) {
            HStack(spacing: 4 * panelScale) {
                Text(caption)
                    .foregroundColor(TerminalColors.secondaryText)
                Text(value)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 90 * panelScale, alignment: .leading)
                    .fixedSize(horizontal: true, vertical: false)
                Image(systemName: "chevron.down")
                    .panelIcon(size: 8, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
            }
            .panelFont(size: 11, weight: .medium)
            .padding(.horizontal, 7 * panelScale)
            .frame(height: 22 * panelScale)
            .background(
                RoundedRectangle(cornerRadius: themedRadius(5), style: .continuous)
                    .fill(isHovered ? TerminalColors.hoverBackground : TerminalColors.subtleBackground)
            )
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: "\(caption), \(value)"))
    }
}

/// A checkbox whose empty box is a 1pt Dusk Slate ring, visible on the ground where the system box isn't.
private struct RingCheckboxStyle: ToggleStyle {
    @Environment(\.panelScale) private var panelScale
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 6 * panelScale) {
                RoundedRectangle(cornerRadius: themedRadius(3), style: .continuous)
                    .strokeBorder(NightPalette.slate, lineWidth: 1)
                    .frame(width: 12 * panelScale, height: 12 * panelScale)
                    .overlay {
                        if configuration.isOn {
                            Image(systemName: "checkmark")
                                .panelIcon(size: 8, weight: .bold)
                                .foregroundColor(TerminalColors.primaryText)
                        }
                    }
                configuration.label
                    .foregroundColor(isEnabled ? TerminalColors.secondaryText : TerminalColors.dimmedText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
