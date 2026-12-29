import SwiftUI

/// The plugins at the end of the Extensions screen: a switch each, what each may do, and Remove.
struct PluginRows: View {
    var store: PluginStore = .shared
    @State var opened: String?
    @State private var problem: String?
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Plugins").panelFont(size: 12, weight: .semibold).foregroundColor(TerminalColors.secondaryText).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                PanelTextAction(title: "Add from a folder…", role: .quiet, size: .small, action: choose)
                PanelTextAction(title: "Browse", role: .alive, size: .small) { attempt { try await store.look() } }.disabled(store.isLooking)
            }
            .padding(.top, 14 * panelScale)
            .padding(.bottom, 4 * panelScale)
            if let problem { Text(verbatim: problem).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).fixedSize(horizontal: false, vertical: true) }
            if store.plugins.isEmpty {
                SettingsHint("Small tools that people make. Each runs in a locked space of its own and shows on the Tools page.")
            }
            ForEach(store.plugins) { row($0) }
            if store.isLooking { SettingsHint("Looking in the store…") } else if let listed = store.listed { shelf(listed) }
        }
    }

    private func row(_ plugin: PluginLibrary.Installed) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10 * panelScale) {
                Button { opened = opened == plugin.id ? nil : plugin.id } label: {
                    HStack(spacing: 11 * panelScale) {
                        badge(plugin.file.icon, isOn: plugin.isOn)
                        words(plugin.file)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityHint(opened == plugin.id ? Text("Hides what it may do") : Text("Shows what it may do"))
                if let entry = store.update(for: plugin.id) { get(entry, replacing: plugin) }
                Button { attempt { try store.set(plugin.id, on: !plugin.isOn) } } label: {
                    ToggleSwitch(isOn: plugin.isOn).frame(minHeight: 28 * panelScale).contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(Text(verbatim: plugin.file.name))
                .accessibilityValue(plugin.isOn ? Text("On") : Text("Off"))
                .accessibilityAddTraits(.isToggle)
            }
            .padding(.vertical, 6 * panelScale)
            if opened == plugin.id {
                VStack(alignment: .leading, spacing: 3 * panelScale) {
                    Text("By \(plugin.file.author)")
                    ForEach(PluginCommand.needs(plugin.file.needs), id: \.self) { Text(verbatim: $0) }
                    PanelTextAction(title: "Remove", role: .destructive, size: .small, accessibilityLabel: String(localized: "Remove \(plugin.file.name)")) {
                        attempt { try store.remove(plugin.id) }
                    }
                }
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 41 * panelScale)
                .padding(.bottom, 6 * panelScale)
            }
        }
    }

    /// The store's plugins that aren't here yet.
    @ViewBuilder
    private func shelf(_ listed: [PluginIndex.Entry]) -> some View {
        let others = listed.filter { entry in !store.plugins.contains { $0.id == entry.id } }
        Text("In the store").panelFont(size: 12, weight: .semibold).foregroundColor(TerminalColors.secondaryText).accessibilityAddTraits(.isHeader)
            .padding(.top, 12 * panelScale)
            .padding(.bottom, 4 * panelScale)
        if others.isEmpty { SettingsHint("You have everything in the store.") }
        ForEach(others) { entry in
            HStack(spacing: 11 * panelScale) {
                badge(entry.plugin.icon, isOn: false)
                words(entry.plugin)
                Spacer(minLength: 0)
                get(entry)
            }
            .padding(.vertical, 6 * panelScale)
        }
    }

    @ViewBuilder
    private func get(_ entry: PluginIndex.Entry, replacing: PluginLibrary.Installed? = nil) -> some View {
        let name = entry.plugin.name, isUpdate = replacing != nil
        if store.busyId == entry.id {
            Text("Adding…").panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
        } else {
            PanelTextAction(title: isUpdate ? "Update" : "Add", icon: isUpdate ? nil : "plus", role: .alive, size: .small,
                            accessibilityLabel: isUpdate ? String(localized: "Update \(name)") : String(localized: "Add \(name)")) {
                guard replacing?.receipt.agreed.covers(entry.plugin.needs) == true || agrees(to: entry.plugin, isUpdate: isUpdate) else { return }
                attempt { try await store.add(entry, replacing: replacing) }
            }
            .disabled(store.busyId != nil)
        }
    }

    private func badge(_ icon: String, isOn: Bool) -> some View {
        Image(systemName: icon)
            .panelIcon(size: 13, weight: .medium)
            .foregroundColor(isOn ? NightPalette.glowInk : TerminalColors.secondaryText)
            .frame(width: 30 * panelScale, height: 30 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous).fill(TerminalColors.hoverBackground))
            .accessibilityHidden(true)
    }

    private func words(_ file: PluginFile) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: file.name).panelFont(size: 13, weight: .semibold).foregroundColor(TerminalColors.primaryText)
            Text(verbatim: file.about).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func attempt(_ work: @escaping @MainActor () async throws -> Void) {
        Task { do { try await work(); problem = nil } catch { problem = error.localizedDescription } }
    }

    private func agrees(to file: PluginFile, isUpdate: Bool = false) -> Bool {
        let alert = NSAlert()
        alert.messageText = isUpdate ? String(localized: "Update \(file.name)? It wants to do more now.") : String(localized: "Add \(file.name) by \(file.author)?")
        alert.informativeText = PluginCommand.needs(file.needs).joined(separator: "\n")
        alert.addButton(withTitle: isUpdate ? String(localized: "Update") : String(localized: "Add"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        alert.window.level = .mainMenu + 4
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.level = .mainMenu + 4
        NSApp.activate()
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        attempt {
            let files = try PluginLibrary.files(in: folder)
            if agrees(to: try PluginFile.read(files).file) { try store.add(files) }
        }
    }
}
