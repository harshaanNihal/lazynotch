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
            }
            .padding(.top, 14 * panelScale)
            .padding(.bottom, 4 * panelScale)
            if let problem { Text(verbatim: problem).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).fixedSize(horizontal: false, vertical: true) }
            if store.plugins.isEmpty {
                SettingsHint("Small tools that people make. Each runs in a locked space of its own and shows on the Tools page.")
            }
            ForEach(store.plugins) { row($0) }
        }
    }

    private func row(_ plugin: PluginLibrary.Installed) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10 * panelScale) {
                Button { opened = opened == plugin.id ? nil : plugin.id } label: {
                    HStack(spacing: 11 * panelScale) {
                        Image(systemName: plugin.file.icon)
                            .panelIcon(size: 13, weight: .medium)
                            .foregroundColor(plugin.isOn ? NightPalette.glowInk : TerminalColors.secondaryText)
                            .frame(width: 30 * panelScale, height: 30 * panelScale)
                            .background(RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous).fill(TerminalColors.hoverBackground))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(verbatim: plugin.file.name).panelFont(size: 13, weight: .semibold).foregroundColor(TerminalColors.primaryText)
                            Text(verbatim: plugin.file.about).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityHint(opened == plugin.id ? Text("Hides what it may do") : Text("Shows what it may do"))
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

    private func attempt(_ work: () throws -> Void) {
        do { try work(); problem = nil } catch { problem = error.localizedDescription }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.level = .mainMenu + 4
        NSApp.activate()
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        attempt {
            let files = try PluginLibrary.files(in: folder), file = try PluginFile.read(files).file
            let alert = NSAlert()
            alert.messageText = String(localized: "Add \(file.name) by \(file.author)?")
            alert.informativeText = PluginCommand.needs(file.needs).joined(separator: "\n")
            alert.addButton(withTitle: String(localized: "Add"))
            alert.addButton(withTitle: String(localized: "Cancel"))
            alert.window.level = .mainMenu + 4
            if alert.runModal() == .alertFirstButtonReturn { try store.add(files) }
        }
    }
}
