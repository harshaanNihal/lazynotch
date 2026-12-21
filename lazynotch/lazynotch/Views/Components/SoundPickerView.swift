import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct SoundPickerView: View {
    /// `.main` picks the sound for every moment; `.finished` picks the sound for a finished turn, with "Same sound" first.
    enum Role {
        case main
        case finished
    }

    private let role: Role
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @State private var pendingDeleteID: UUID?
    @State private var selector = SoundSelector()
    /// Nil only ever means "Same sound" in the finished role.
    @State private var selectedSound: NotificationSoundSelection?
    @State private var customSounds = AppSettings.customNotificationSounds
    @State private var importErrorMessage: String?
    @State private var editingSoundID: UUID?
    @State private var editingSoundName = ""
    @State private var inlineRenameEventMonitor: Any?
    @FocusState private var focusedRenameSoundID: UUID?

    init(role: Role = .main) {
        self.role = role
        _selectedSound = State(initialValue: Self.storedSelection(for: role))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            collapsedRow
            if selector.isPickerExpanded {
                expandedPicker
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selector.isPickerExpanded)
        .onChange(of: focusedRenameSoundID) { _, newValue in
            if newValue == nil {
                commitInlineRename()
            }
        }
        .onDisappear {
            removeInlineRenameMonitor()
        }
        .alert("Sound Import Failed", isPresented: Binding(
            get: { importErrorMessage != nil },
            set: { if !$0 { importErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importErrorMessage ?? "")
        }
    }

    private var collapsedRow: some View {
        SettingsPickerHeader(
            icon: "speaker.wave.2",
            title: role == .main ? "Notification sound" : "When an agent finishes",
            value: collapsedValue,
            isExpanded: selector.isPickerExpanded
        ) {
            commitInlineRename()
            selector.isPickerExpanded.toggle()
        }
    }

    private var collapsedValue: String {
        switch role {
        case .main:
            AppSettings.isMuted ? String(localized: "Muted") : (selectedSound ?? .defaultValue).displayName(customSounds: customSounds)
        case .finished:
            selectedSound?.displayName(customSounds: customSounds) ?? String(localized: "Same sound")
        }
    }

    private var expandedPicker: some View {
        SettingsPicker(rowCount: selector.rowCount(customSoundCount: customSounds.count) + (role == .finished ? 1 : 0)) {
            if role == .finished {
                sameSoundRow
            }

            addCustomSoundRow

            ForEach(customSounds) { sound in
                customSoundRow(sound)
            }

            ForEach(NotificationSound.displayOrder, id: \.self) { sound in
                soundRow(sound)
            }
        }
    }

    private var sameSoundRow: some View {
        SettingsPickerOption(
            title: String(localized: "Same sound"),
            isSelected: selectedSound == nil,
            trailing: nil
        ) {
            selectSameSound()
        }
    }

    private var addCustomSoundRow: some View {
        Button(action: addCustomSound) {
            HStack {
                Image(systemName: "plus")
                    .panelIcon(size: 10, weight: .medium)
                    .foregroundColor(NightPalette.glowInk)
                    .frame(width: 6, height: 6)

                Text("Add")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.primaryText)

                Spacer()
            }
            .settingsPickerOptionChrome(isSelected: false)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(String(localized: "Add custom notification sound"))
    }

    private func soundRow(_ sound: NotificationSound) -> some View {
        SettingsPickerOption(
            title: sound.displayName,
            isSelected: selectedSound == .system(sound),
            trailing: sound == .none ? nil : AnyView(
                Image(systemName: "speaker.wave.1")
                    .panelIcon(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
            )
        ) {
            selectSound(sound)
        }
    }

    private func customSoundRow(_ sound: CustomNotificationSound) -> some View {
        let isSelected = selectedSound == .custom(sound.id)
        return HStack(spacing: 8) {
            if editingSoundID == sound.id {
                HStack(spacing: 8) {
                    Circle()
                        .fill(isSelected ? NightPalette.glowInk : Color.clear)
                        .frame(width: 6, height: 6)

                    TextField("", text: $editingSoundName)
                        .textFieldStyle(.plain)
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.primaryText)
                        .accessibilityIdentifier(renameAccessibilityIdentifier(for: sound.id))
                        .focused($focusedRenameSoundID, equals: sound.id)
                        .onSubmit {
                            commitInlineRename()
                        }
                        .onExitCommand {
                            cancelInlineRename()
                        }

                    Spacer()
                }
            } else {
                Button(action: {
                    selectCustomSound(sound)
                }) {
                    SettingsPickerOptionLabel(title: sound.displayName, isSelected: isSelected)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }

            Button(action: {
                beginInlineRename(sound)
            }) {
                Image(systemName: "pencil")
                    .panelIcon(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .help("Rename")
            .accessibilityLabel(String(localized: "Rename \(sound.displayName)"))

            let confirming = pendingDeleteID == sound.id
            Button(action: {
                if confirming {
                    deleteCustomSound(sound)
                } else {
                    pendingDeleteID = sound.id
                    Task {
                        try? await Task.sleep(for: .seconds(3))
                        if pendingDeleteID == sound.id { pendingDeleteID = nil }
                    }
                }
            }) {
                Group {
                    if confirming {
                        Text("Delete?").panelFont(size: 10, weight: .medium).foregroundColor(TerminalColors.primaryText)
                            .padding(.horizontal, 4)
                    } else {
                        Image(systemName: "trash").panelIcon(size: 10).foregroundColor(TerminalColors.dimmedText)
                    }
                }
                .frame(minWidth: 24 * panelScale, minHeight: 24 * panelScale)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .help(confirming ? Text("Click again to delete this sound") : Text("Delete"))
            .accessibilityLabel(String(localized: "Delete \(sound.displayName)"))
            .accessibilityHint(Text("Asks to confirm first"))
        }
        .settingsPickerOptionChrome(isSelected: isSelected)
    }

    private static func storedSelection(for role: Role) -> NotificationSoundSelection? {
        switch role {
        case .main: AppSettings.notificationSoundSelection
        case .finished: AppSettings.finishedNotificationSoundSelection
        }
    }

    private func store(_ selection: NotificationSoundSelection?) {
        selectedSound = selection
        switch role {
        case .main:
            if let selection { AppSettings.notificationSoundSelection = selection }
        case .finished:
            AppSettings.finishedNotificationSoundSelection = selection
        }
    }

    private func selectSameSound() {
        commitInlineRename()
        store(nil)
    }

    private func selectSound(_ sound: NotificationSound) {
        commitInlineRename()
        store(.system(sound))
        SoundService.shared.previewSound(.system(sound))
    }

    private func selectCustomSound(_ sound: CustomNotificationSound) {
        commitInlineRename()
        store(.custom(sound.id))
        SoundService.shared.previewSound(.custom(sound.id))
    }

    private func addCustomSound() {
        commitInlineRename()
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [.audio]

        guard panel.runModal() == .OK,
              let url = panel.url else {
            return
        }

        let isAccessing = url.startAccessingSecurityScopedResource()
        defer {
            if isAccessing {
                url.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let sound = try AppSettings.importCustomNotificationSound(from: url)
            refreshCustomSounds()
            selectCustomSound(sound)
        } catch {
            importErrorMessage = error.localizedDescription
        }
    }

    private func beginInlineRename(_ sound: CustomNotificationSound) {
        if editingSoundID == sound.id {
            focusedRenameSoundID = sound.id
            return
        }
        commitInlineRename()
        editingSoundID = sound.id
        editingSoundName = sound.displayName
        installInlineRenameMonitor()
        Task { @MainActor in
            focusedRenameSoundID = sound.id
        }
    }

    private func commitInlineRename() {
        guard let editingSoundID else { return }
        AppSettings.renameCustomNotificationSound(id: editingSoundID, displayName: editingSoundName)
        refreshCustomSounds()
        self.editingSoundID = nil
        editingSoundName = ""
        focusedRenameSoundID = nil
        removeInlineRenameMonitor()
    }

    private func cancelInlineRename() {
        editingSoundID = nil
        editingSoundName = ""
        focusedRenameSoundID = nil
        removeInlineRenameMonitor()
    }

    private func installInlineRenameMonitor() {
        removeInlineRenameMonitor()
        inlineRenameEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { event in
            Task { @MainActor in
                handleInlineRenameMouseDown(event)
            }
            return event
        }
    }

    private func removeInlineRenameMonitor() {
        guard let inlineRenameEventMonitor else { return }
        NSEvent.removeMonitor(inlineRenameEventMonitor)
        self.inlineRenameEventMonitor = nil
    }

    private func handleInlineRenameMouseDown(_ event: NSEvent) {
        guard let editingSoundID else { return }
        guard let hitView = event.window?.contentView?.hitTest(event.locationInWindow) else {
            commitInlineRename()
            return
        }

        if viewTreeContainsTextField(hitView) {
            return
        }

        if viewTreeContainsAccessibilityIdentifier(hitView, renameAccessibilityIdentifier(for: editingSoundID)) {
            return
        }

        commitInlineRename()
    }

    private func renameAccessibilityIdentifier(for id: UUID) -> String {
        "custom-sound-rename-\(id.uuidString)"
    }

    private func viewTreeContainsTextField(_ view: NSView) -> Bool {
        var currentView: NSView? = view
        while let view = currentView {
            if view is NSTextField {
                return true
            }
            currentView = view.superview
        }
        return false
    }

    private func viewTreeContainsAccessibilityIdentifier(_ view: NSView, _ identifier: String) -> Bool {
        var currentView: NSView? = view
        while let view = currentView {
            if view.accessibilityIdentifier() == identifier {
                return true
            }
            currentView = view.superview
        }
        return false
    }

    private func deleteCustomSound(_ sound: CustomNotificationSound) {
        if editingSoundID == sound.id {
            cancelInlineRename()
        } else {
            commitInlineRename()
        }
        pendingDeleteID = nil
        AppSettings.deleteCustomNotificationSound(id: sound.id)
        refreshCustomSounds()
        selectedSound = Self.storedSelection(for: role)
    }

    private func refreshCustomSounds() {
        customSounds = AppSettings.customNotificationSounds
    }
}

#Preview {
    SoundPickerView()
        .frame(width: 300)
        .padding()
        .background(Color.black)
}
