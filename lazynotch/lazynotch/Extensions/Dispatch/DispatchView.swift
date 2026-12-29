import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// What the prompt line's agent mode adds under it: folder and profile chips, Start, the worktree option and progress.
/// Starts Claude in the folder, under the profile, in a Herdr tab, a tmux window or no terminal, and hands it the task.
struct DispatchControls: View {
    /// On cards the page splits: the status and Start under the task, the choices on the side.
    enum Part { case all, action, choices, past }

    var part = Part.all
    @Bindable private var store = DispatchStore.shared
    @State private var isWorktreeHovered = false
    @Environment(\.cardPage) private var cardPage
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        switch part {
        case .all: classic
        case .action: cardAction.onAppear(perform: store.refreshOptions)
        case .choices: cardChoices
        case .past: past
        }
    }

    /// Nothing at all until there is a session to show.
    private var past: some View {
        VStack(spacing: 0) {
            if !store.pastSessions.isEmpty {
                if cardPage == nil { PastSessionsView(store: store) } else { PastSessionsView(store: store).modifier(HomeCard(radius: 18, padding: 13)) }
            }
        }
        .task(id: store.accounts.map(\.key)) { await store.loadPastSessions() }
    }

    private var classic: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            HStack(spacing: 6 * panelScale) {
                FolderChip(store: store, chooseFolder: chooseFolder)

                if !store.accounts.isEmpty {
                    ProfileChip(store: store)
                }

                Spacer(minLength: 0)

                // The page's main action is text in the alive ink; disabled drops to Dusk Slate Text, still readable.
                PanelTextAction(title: store.isSending ? "Starting…" : "Start agent", role: .alive, action: store.send)
                .fixedSize()
                .disabled(!store.canSend)
                .help(store.canSend ? String(localized: "Return starts it") : store.startDisabledReason)
            }

            HStack(spacing: 6 * panelScale) {
                ModelChip(store: store)
                BackendChip()
                Spacer(minLength: 0)
            }
            AttachmentRow(store: store)

            Toggle(String(localized: "Use a new git worktree"), isOn: $store.useNewWorktree)
                .toggleStyle(RingCheckboxStyle())
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .disabled(store.directory != nil && !store.isInGitRepository)

            if let note = worktreeNote {
                if store.isInGitRepository {
                    Text(note).panelMachineText()
                } else {
                    Text(note).panelFont(size: 12).foregroundColor(TerminalColors.secondaryText)
                }
            }

            statusLine
        }
        .onAppear(perform: store.refreshOptions)
    }

    private var cardAction: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            AttachmentRow(store: store)
            startRow
        }
    }

    private var startRow: some View {
        // Beside Start where the line fits, else above it.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10 * panelScale) {
                statusLine
                Spacer(minLength: 0)
                startButton
            }
            VStack(alignment: .leading, spacing: 8 * panelScale) {
                statusLine.fixedSize(horizontal: false, vertical: true)
                startButton.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var startButton: some View {
        let palette = ThemeStore.shared.resolved.palette
        return Button(action: store.send) {
            Text(store.isSending ? "Starting…" : "Start agent")
                .panelFont(size: 12, weight: .semibold)
                .foregroundColor(store.canSend ? palette.onAliveInk : TerminalColors.dimmedText)
                .padding(.horizontal, 13 * panelScale)
                .frame(height: 30 * panelScale)
                .background(store.canSend ? palette.aliveInk : cardLift, in: RoundedRectangle(cornerRadius: themedRadius(10) * panelScale, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .fixedSize()
        .disabled(!store.canSend)
        .help(store.canSend ? String(localized: "Return starts it") : store.startDisabledReason)
    }

    private var cardChoices: some View {
        VStack(alignment: .leading, spacing: 3 * panelScale) {
            // Under the task at the Normal size, two to a row keeps them in the first window.
            let columns = ThemeStore.shared.resolved.size.sideWidth == nil ? 2 : 1
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6 * panelScale, alignment: .topLeading), count: columns), alignment: .leading, spacing: 3 * panelScale) {
                FolderChip(store: store, chooseFolder: chooseFolder)
                if !store.accounts.isEmpty {
                    ProfileChip(store: store)
                }
                ModelChip(store: store)
                if DispatchBackend.installed.count > 1 { BackendChip() }
                worktreeRow
            }
            if let note = worktreeNote {
                Text(note)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var worktreeRow: some View {
        let isOff = store.directory != nil && !store.isInGitRepository
        return Button { store.useNewWorktree.toggle() } label: {
            DispatchChipLabel(
                caption: String(localized: "Worktree"), icon: "arrow.triangle.branch",
                value: store.useNewWorktree && !isOff ? String(localized: "On") : String(localized: "Off"),
                isHovered: isWorktreeHovered && !isOff, isMenu: false
            )
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isWorktreeHovered = $0 }
        .disabled(isOff)
        .accessibilityRepresentation {
            Toggle(String(localized: "Use a new git worktree"), isOn: $store.useNewWorktree).disabled(isOff)
        }
        .help(String(localized: "Use a new git worktree"))
    }

    /// Why the worktree option is off, or what ticking it will make.
    private var worktreeNote: String? {
        guard store.directory != nil else { return nil }
        guard store.isInGitRepository else { return String(localized: "This folder isn't in a git repository.") }
        guard store.useNewWorktree, let directory = store.directory,
              let plan = try? MergeGuard.worktreeDestination(for: directory, task: store.trimmedTask) else { return nil }
        return String(localized: "New folder \(plan.destination.lastPathComponent) · branch \(MergeGuard.branchPrefix)\(plan.slug)")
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
                            .panelFont(size: 12)
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                }
            } else if store.progress == nil {
                if store.accounts.isEmpty {
                    // Shown before anything is typed: with no profile there is nothing to pick.
                    Text(DispatchStore.noProfileNote)
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                } else if store.directory == nil {
                    // Start is dimmed, so say why even before anything is typed.
                    Text(String(localized: "Choose a folder"))
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                    opensNote
                } else if !store.trimmedTask.isEmpty, !store.startDisabledReason.isEmpty {
                    Text(store.startDisabledReason)
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                } else {
                    opensNote
                }
            }
        }
    }

    private var opensNote: some View {
        Text((DispatchBackend.current ?? .background).opensNote)
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.dimmedText)
    }

    private func chooseFolder() {
        if let url = FolderList.askForFolder() { store.directory = url }
    }
}

/// The profile chip: the same popover of 24pt rows as the folder chip.
private struct ProfileChip: View {
    let store: DispatchStore
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let value = store.accounts.first { $0.key == store.accountKey }?.name ?? String(localized: "Choose a profile")
        Button { isOpen.toggle() } label: {
            // Capped, not fixed: a long profile name truncates instead of pushing the folder name out.
            DispatchChipLabel(caption: String(localized: "Profile"), icon: "person.crop.circle", value: value, isHovered: isHovered, maxValueWidth: 110 * panelScale)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Profile")), \(value)"))
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2 * panelScale) {
                ForEach(store.accounts, id: \.key) { account in
                    FolderRow(path: account.name, isPath: false, mood: nil) {
                        store.accountKey = account.key
                        isOpen = false
                    }
                }
            }
            .padding(6 * panelScale)
            .frame(minWidth: 160 * panelScale)
        }
    }
}

/// The model and how hard it thinks, in one list: both are Claude's own default until picked.
private struct ModelChip: View {
    let store: DispatchStore
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    private var value: String {
        let parts = [store.model?.name, store.effort?.name].compactMap { $0 }
        return parts.isEmpty ? String(localized: "Default") : parts.joined(separator: " · ")
    }

    var body: some View {
        Button { isOpen.toggle() } label: {
            DispatchChipLabel(caption: String(localized: "Model"), icon: "cpu", value: value, isHovered: isHovered, maxValueWidth: 130 * panelScale)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Model")), \(value)"))
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            HStack(alignment: .top, spacing: 6 * panelScale) {
                column(String(localized: "Model"), AgentStartOptions.Model.allCases, selected: store.model, name: \.name) { store.model = $0 }
                column(String(localized: "Effort"), AgentStartOptions.Effort.allCases, selected: store.effort, name: \.name) { store.effort = $0 }
            }
            .padding(6 * panelScale)
        }
    }

    private func column<Option: Hashable>(
        _ title: String, _ options: [Option], selected: Option?, name: KeyPath<Option, String>, pick: @escaping (Option?) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            Text(title)
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
                .padding(.horizontal, 6 * panelScale)
                .padding(.vertical, 4 * panelScale)
                .accessibilityAddTraits(.isHeader)
            FolderRow(path: String(localized: "Default"), isPath: false, mood: nil, isSelected: selected == nil) { pick(nil) }
            ForEach(options, id: \.self) { option in
                FolderRow(path: option[keyPath: name], isPath: false, mood: nil, isSelected: selected == option) { pick(option) }
            }
        }
        .frame(minWidth: 120 * panelScale)
    }
}

/// Where the agent starts; hidden while this Mac has only one way.
private struct BackendChip: View {
    /// Read so that a new pick redraws the chip.
    @AppStorage(DispatchBackend.choiceKey) private var choice = ""
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        if DispatchBackend.installed.count > 1 {
            let current = DispatchBackend.current ?? .background
            Button { isOpen.toggle() } label: {
                DispatchChipLabel(caption: String(localized: "Starts in"), icon: "terminal", value: current.name, isHovered: isHovered, maxValueWidth: 110 * panelScale)
            }
            .id(choice)
            .buttonStyle(PressableButtonStyle())
            .onHover { isHovered = $0 }
            .accessibilityLabel(Text(verbatim: "\(String(localized: "Starts in")), \(current.name)"))
            .popover(isPresented: $isOpen, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    ForEach(DispatchBackend.installed, id: \.self) { backend in
                        FolderRow(path: backend.name, isPath: false, mood: nil, isSelected: backend == current) {
                            isOpen = false
                            DispatchBackend.choose(backend)
                        }
                    }
                }
                .padding(6 * panelScale)
                .frame(minWidth: 160 * panelScale)
            }
        }
    }
}

/// The attached pictures and files, each with a way to take it off again, and the button that adds more.
private struct AttachmentRow: View {
    let store: DispatchStore
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            ForEach(store.files, id: \.self) { file in
                HStack(spacing: 6 * panelScale) {
                    Image(systemName: UTType(filenameExtension: file.pathExtension)?.conforms(to: .image) == true ? "photo" : "doc")
                        .panelIcon(size: 11)
                        .foregroundColor(TerminalColors.secondaryText)
                        .frame(width: 14 * panelScale)
                    Text(file.lastPathComponent)
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.primaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(SetupState.abbreviatingHome(file))
                    Button { store.detach(file) } label: {
                        Image(systemName: "xmark")
                            .panelIcon(size: 8, weight: .bold)
                            .foregroundColor(TerminalColors.secondaryText)
                            .frame(width: 24 * panelScale, height: 24 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(String(localized: "Take \(file.lastPathComponent) off"))
                }
                .frame(height: 24 * panelScale)
            }
            if store.files.count < DispatchStore.maxFiles {
                PanelTextAction(title: "Attach files…", role: .quiet, action: chooseFiles)
                    .fixedSize()
                    .help(String(localized: "Up to five. You can also paste a picture into the task."))
            }
        }
    }

    private func chooseFiles() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        // The notch panel floats above modal panels, so raise this one over it.
        panel.level = .mainMenu + 4
        NSApp.activate()
        if panel.runModal() == .OK { store.attach(panel.urls) }
    }
}

/// A checkbox whose empty box is a 1pt Dusk Slate ring, visible on the ground where the system box isn't.
private struct RingCheckboxStyle: ToggleStyle {
    @Environment(\.panelScale) private var panelScale
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 6 * panelScale) {
                RoundedRectangle(cornerRadius: themedRadius(3 * panelScale), style: .continuous)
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
            .widenHitArea(h: 4, v: 4)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// The look shared by the folder and profile choices: a Mist kicker and a Moon value, no well.
private struct DispatchChipLabel: View {
    let caption: String
    /// Only the card's row draws it.
    let icon: String
    let value: String
    let isHovered: Bool
    /// Folder names are paths: SF Mono.
    var isMachine = false
    /// A prompt such as "Choose folder…" is a fixed word, not a name: it keeps its width instead of giving way.
    var isPrompt = false
    var maxValueWidth: CGFloat? = nil
    /// False for a row that flips in place instead of opening a list.
    var isMenu = true
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        if cardPage == nil {
            chip
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 10 * panelScale) {
            Image(systemName: icon)
                .panelIcon(size: 14, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
                .frame(width: 18 * panelScale)
            VStack(alignment: .leading, spacing: 1) {
                Text(caption)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
                Text(value)
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .truncationMode(isPrompt ? .tail : .middle)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if isMenu {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 9, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
            }
        }
        .padding(.horizontal, 6 * panelScale)
        .frame(minHeight: 42 * panelScale)
        .background(isHovered ? cardLift : .clear, in: RoundedRectangle(cornerRadius: themedRadius(8) * panelScale, style: .continuous))
        .contentShape(Rectangle())
    }

    private var chip: some View {
        HStack(spacing: 4 * panelScale) {
            Text(caption)
                .panelKicker()
                // The kicker is a fixed word: it is never the part that gives way.
                .fixedSize()
            Text(value)
                .panelFont(size: 11, weight: isMachine ? .regular : .medium, design: isMachine ? .monospaced : nil)
                .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .lineLimit(1)
                .truncationMode(isPrompt ? .tail : .middle)
                // A prompt is a fixed word: it takes its full width and the Profile chip gives way instead.
                .fixedSize(horizontal: isPrompt, vertical: false)
                .frame(maxWidth: maxValueWidth, alignment: .leading)
                // A capped value hugs its text (up to the cap) instead of holding the cap's slack.
                .fixedSize(horizontal: maxValueWidth != nil, vertical: false)
                // Hugs the name, and is the first thing to give way so the row fits the panel's inset.
                .layoutPriority(isPrompt ? 0 : -1)
            Image(systemName: "chevron.down")
                .panelIcon(size: 8, weight: .semibold)
                .foregroundColor(TerminalColors.dimmedText)
        }
        .frame(height: 24 * panelScale)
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
        let value = store.directory.map { DispatchStore.chipName(for: $0, among: store.directories) } ?? String(localized: "Choose folder…")
        let fullPath = store.directory.map { SetupState.abbreviatingHome($0) }
        Button { isOpen.toggle() } label: {
            DispatchChipLabel(
                caption: String(localized: "Folder"),
                icon: "folder",
                value: value,
                isHovered: isHovered,
                isMachine: store.directory != nil,
                isPrompt: store.directory == nil
            )
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(fullPath ?? "")
        .accessibilityLabel(Text(verbatim: "\(String(localized: "Folder")), \(fullPath ?? value)"))
        .popover(isPresented: $isOpen, arrowEdge: .bottom) { list }
    }

    private var list: some View {
        FolderList(store: store) { session in
            store.choose(session: session)
            isOpen = false
        } pick: { url in
            isOpen = false
            store.directory = url
        } chooseFolder: {
            isOpen = false
            chooseFolder()
        }
    }
}

/// Folders with a Claude agent in them, then recent ones, then the file picker.
struct FolderList: View {
    let store: DispatchStore
    let pickSession: (SessionData) -> Void
    let pick: (URL) -> Void
    let chooseFolder: () -> Void
    @Environment(\.panelScale) private var panelScale

    /// For a page that only wants the folder; nil when the file picker was cancelled.
    init(pick: @escaping (URL?) -> Void) {
        self.init(store: .shared, pickSession: { pick(URL(fileURLWithPath: $0.cwd, isDirectory: true)) }, pick: pick, chooseFolder: { pick(Self.askForFolder()) })
    }

    init(store: DispatchStore, pickSession: @escaping (SessionData) -> Void, pick: @escaping (URL) -> Void, chooseFolder: @escaping () -> Void) {
        self.store = store
        self.pickSession = pickSession
        self.pick = pick
        self.chooseFolder = chooseFolder
    }

    static func askForFolder() -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        // The notch panel floats above modal panels, so raise this one over it.
        panel.level = .mainMenu + 4
        NSApp.activate()
        return panel.runModal() == .OK ? panel.url : nil
    }

    var body: some View {
        let sessions = SessionStore.shared.stableSessions.filter { $0.provider == .claude }
        let liveFolders = Set(sessions.map(\.cwd))
        let recent = store.directories.filter { !liveFolders.contains($0.path) }
        return VStack(alignment: .leading, spacing: 2 * panelScale) {
            ForEach(sessions, id: \.id) { session in
                FolderRow(path: SetupState.abbreviatingHome(URL(fileURLWithPath: session.cwd)), mood: PetMood(task: session.task, isProcessing: session.isProcessing)) {
                    pickSession(session)
                }
            }
            ForEach(recent, id: \.path) { url in
                FolderRow(path: SetupState.abbreviatingHome(url), mood: nil) { pick(url) }
            }
            if !sessions.isEmpty || !recent.isEmpty { Color.clear.frame(height: 6 * panelScale) }
            FolderRow(path: String(localized: "Choose folder…"), isPath: false, mood: nil, action: chooseFolder)
        }
        .padding(6 * panelScale)
        .frame(minWidth: 200 * panelScale)
        .onAppear(perform: store.refreshOptions)
    }
}

struct FolderRow: View {
    let path: String
    /// False for the "Choose folder…" row, which is words.
    var isPath = true
    /// The live agent's mood; nil for a folder with no agent in it.
    let mood: PetMood?
    /// Ticked in a list where one row is the current pick.
    var isSelected = false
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
                } else if isSelected {
                    Image(systemName: "checkmark")
                        .panelIcon(size: 9, weight: .bold)
                        .foregroundColor(TerminalColors.primaryText)
                        .frame(width: 12 * panelScale, height: 12 * panelScale)
                } else {
                    Color.clear.frame(width: 12 * panelScale, height: 12 * panelScale)
                }
                Text(path)
                    .panelFont(size: 11, design: isPath ? .monospaced : nil)
                    .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6 * panelScale)
            .frame(height: 24 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).fill(isHovered ? TerminalColors.hoverBackground : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text(verbatim: mood.map { "\(path), \($0.label)" } ?? path))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Worktree, Tab, Claude, Task: a bullet while a step runs, a tick when it is done, a cross where it failed.
struct LaunchLine: View {
    let progress: LaunchProgress
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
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
