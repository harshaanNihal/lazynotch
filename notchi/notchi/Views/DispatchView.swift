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
                FolderChip(store: store, chooseFolder: chooseFolder)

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

                let sendShape = RoundedRectangle(cornerRadius: themedRadius(11 * panelScale), style: .continuous)
                Button(action: store.send) {
                    Text(store.isSending ? String(localized: "Starting…") : String(localized: "Start agent"))
                        .panelFont(size: 11, weight: .semibold)
                        // Disabled sits in a plain well with Dusk Slate Text, so the page's main action stays readable.
                        .foregroundColor(store.canSend ? ThemeStore.shared.resolved.palette.onAliveInk : TerminalColors.dimmedText)
                        .padding(.horizontal, 10 * panelScale)
                        .frame(height: 22 * panelScale)
                        .background(sendShape.fill(store.canSend ? NightPalette.glowInk : NightPalette.well))
                        .contentShape(sendShape)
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
        let hatched = store.hatchedSession
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            // Once the agent is in the flock the line has done its job.
            if let progress = store.progress, hatched == nil {
                LaunchLine(progress: progress)
            }
            if let status = store.status {
                // A failed run shows its error on the launch line.
                if !store.statusIsError {
                    HStack(spacing: 6 * panelScale) {
                        if store.hatch != nil { HatchCreature(session: hatched) }
                        Text(status)
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                }
            } else if store.progress == nil {
                if store.accounts.isEmpty {
                    // Shown before anything is typed: with no profile there is nothing to pick.
                    Text(DispatchStore.noProfileNote)
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.secondaryText)
                } else if !store.trimmedTask.isEmpty, !store.startDisabledReason.isEmpty {
                    Text(store.startDisabledReason)
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.secondaryText)
                } else {
                    Text((DispatchBackend.current ?? .tmux).opensNote)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                }
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        // The notch panel floats above modal panels, so raise this one over it.
        panel.level = .mainMenu + 4
        NSApp.activate()
        if panel.runModal() == .OK { store.directory = panel.url }
    }
}

/// A folder or profile choice drawn in the panel's inks: Mist caption, Moon value, on a well.
private struct DispatchChip<Items: View>: View {
    let caption: String
    let value: String
    @ViewBuilder let items: () -> Items
    @State private var isHovered = false

    var body: some View {
        Menu(content: items) {
            DispatchChipLabel(caption: caption, value: value, isHovered: isHovered)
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

/// The look shared by the folder and profile chips: Mist caption, Moon value, on a well.
private struct DispatchChipLabel: View {
    let caption: String
    let value: String
    let isHovered: Bool
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 4 * panelScale) {
            Text(caption)
                .foregroundColor(TerminalColors.secondaryText)
            Text(value)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 120 * panelScale, alignment: .leading)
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
}

/// The folder chip: a list of where agents already run, each with its creature in its current mood, then recent folders.
/// Picking a live agent's row picks its profile too.
private struct FolderChip: View {
    let store: DispatchStore
    let chooseFolder: () -> Void
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button { isOpen.toggle() } label: {
            DispatchChipLabel(
                caption: String(localized: "Folder"),
                value: store.directory?.lastPathComponent ?? String(localized: "Choose folder…"),
                isHovered: isHovered
            )
        }
        .buttonStyle(.plain)
        .fixedSize()
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Folder")), \(store.directory?.lastPathComponent ?? String(localized: "Choose folder…"))"))
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { list }
    }

    private var list: some View {
        let sessions = SessionStore.shared.stableSessions.filter { $0.provider == .claude }
        let liveFolders = Set(sessions.map(\.cwd))
        let recent = store.directories.filter { !liveFolders.contains($0.path) }
        return VStack(alignment: .leading, spacing: 1 * panelScale) {
            ForEach(sessions, id: \.id) { session in
                FolderRow(path: SetupState.abbreviatingHome(URL(fileURLWithPath: session.cwd)), mood: PetMood(task: session.task, isProcessing: session.isProcessing)) {
                    store.choose(session: session)
                    isOpen = false
                }
            }
            ForEach(recent, id: \.path) { url in
                FolderRow(path: SetupState.abbreviatingHome(url), mood: nil) {
                    store.directory = url
                    isOpen = false
                }
            }
            if !sessions.isEmpty || !recent.isEmpty { Divider().padding(.vertical, 3 * panelScale) }
            FolderRow(path: String(localized: "Choose folder…"), mood: nil) {
                isOpen = false
                chooseFolder()
            }
        }
        .padding(6 * panelScale)
        .frame(minWidth: 200 * panelScale)
    }
}

private struct FolderRow: View {
    let path: String
    /// The live agent's mood; nil for a folder with no agent in it.
    let mood: PetMood?
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6 * panelScale) {
                if let mood {
                    // Always still: the list is for reading where agents are, not for watching them.
                    GlowPet(mood: mood, size: 12 * panelScale)
                        .environment(\.isAnimationPaused, true)
                        .accessibilityHidden(true)
                } else {
                    Color.clear.frame(width: 12 * panelScale, height: 12 * panelScale)
                }
                Text(path)
                    .panelFont(size: 11)
                    .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6 * panelScale)
            .frame(height: 24 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(5), style: .continuous).fill(isHovered ? TerminalColors.hoverBackground : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: mood.map { "\(path), \($0.label)" } ?? path))
    }
}

/// Worktree, Tab, Claude, Task: a bullet while a step runs, a tick when it is done, a cross where it failed.
struct LaunchLine: View {
    let progress: LaunchProgress
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * panelScale) {
            HStack(spacing: 10 * panelScale) {
                ForEach(progress.steps, id: \.self) { step in
                    LaunchStepMark(step: step, state: progress.state(of: step))
                }
            }
            if let failure = progress.failure {
                Text(failure)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.red)
            }
        }
    }
}

private struct LaunchStepMark: View {
    let step: DispatchStep
    let state: LaunchProgress.State
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pop = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let markTransition: AnyTransition = pop != nil ? .scale.combined(with: .opacity) : .opacity
        return HStack(spacing: 4 * panelScale) {
            ZStack {
                switch state {
                case .pending:
                    Circle().strokeBorder(TerminalColors.dimmedText, lineWidth: 1).frame(width: 5 * panelScale, height: 5 * panelScale)
                case .running:
                    Circle().fill(NightPalette.glowInk).frame(width: 5 * panelScale, height: 5 * panelScale)
                case .done:
                    Image(systemName: "checkmark").panelIcon(size: 8, weight: .bold).foregroundColor(NightPalette.slate)
                        .transition(markTransition)
                case .failed:
                    Image(systemName: "xmark").panelIcon(size: 8, weight: .bold).foregroundColor(TerminalColors.red)
                        .transition(markTransition)
                }
            }
            .frame(width: 10 * panelScale, height: 10 * panelScale)
            .animation(pop, value: state)
            Text(step.title)
                .panelFont(size: 11)
                .foregroundColor(state == .pending ? TerminalColors.dimmedText : TerminalColors.secondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(step.title), \(stateLabel)"))
    }

    private var stateLabel: String {
        switch state {
        case .pending: String(localized: "waiting")
        case .running: String(localized: "running")
        case .done: String(localized: "done")
        case .failed: String(localized: "failed")
        }
    }
}

extension Notification.Name {
    /// Posted with a session id by the hatched creature: show it in Fleet without jumping the terminal.
    static let notchDeckShowHatched = Notification.Name("notchDeckShowHatched")
}

/// Pairs the hatched creature in the status line with its column in the flock strip; nil leaves Reduce Motion a crossfade.
private struct HatchNamespaceKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }
extension EnvironmentValues {
    var hatchNamespace: Namespace.ID? {
        get { self[HatchNamespaceKey.self] }
        set { self[HatchNamespaceKey.self] = newValue }
    }
}

/// The agent just started: asleep and slate until its first hook event, then awake. Click goes to it in Fleet.
private struct HatchCreature: View {
    let session: SessionData?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.hatchNamespace) private var hatchNamespace

    var body: some View {
        let mood = session.map { PetMood(task: $0.task, isProcessing: $0.isProcessing) } ?? .asleep
        Button {
            guard let session else { return }
            NotificationCenter.default.post(name: .notchDeckShowHatched, object: session.id)
        } label: {
            GlowPet(mood: mood, size: 16 * panelScale, mascotSlot: session.map { MascotSlot($0.provider) }, emotion: session?.mascotEmotion ?? .neutral)
                .modifier(MatchedLanding(id: DispatchStore.hatchLandingId, namespace: hatchNamespace))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(session == nil)
        .help(session == nil ? String(localized: "Waiting for its first event") : String(localized: "Show it in Fleet"))
        .accessibilityLabel(session == nil ? String(localized: "New agent, waiting for its first event") : String(localized: "New agent is running"))
        .accessibilityHint(session == nil ? "" : String(localized: "Shows it in Fleet"))
    }
}
