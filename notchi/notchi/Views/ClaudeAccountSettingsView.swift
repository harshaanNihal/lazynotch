import AppKit
import SwiftUI

/// Name and color for one Claude account, opened from its row in Providers.
struct ClaudeAccountSettingsView: View {
    static func displayPath(for directory: URL) -> String {
        (directory.path as NSString).abbreviatingWithTildeInPath
    }

    let accountId: String

    @AppStorage(AppSettings.agentToolsEnabledKey) private var agentToolsEnabled = false
    @State private var nameInput = ""
    @State private var copiedCommand: String?
    @FocusState private var isNameFocused: Bool
    @Environment(\.panelScale) private var panelScale

    private static let swatchSize: CGFloat = 16
    private static let nameFieldMaxWidth: CGFloat = 160
    private static let selectedRingWidth: CGFloat = 2
    private static let selectedRingInset: CGFloat = -3

    private var account: ClaudeAccount? {
        ClaudeAccountStore.shared.accounts.first { $0.id == accountId }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if let account {
                SettingsRowView(icon: "person", title: "Name") {
                    nameField
                        .frame(maxWidth: Self.nameFieldMaxWidth * panelScale)
                }

                SettingsRowView(icon: "paintpalette", title: "Colour") {
                    HStack(spacing: 2 * panelScale) {
                        ForEach(ClaudeAccountColor.allCases, id: \.self) { color in
                            swatch(color, isSelected: color == account.color, account: account)
                        }
                    }
                }

                SettingsRowView(icon: "folder", title: "Folder") {
                    Text(Self.displayPath(for: account.directory))
                        .panelMachineText()
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                let isExcluded = ClaudeAccountStore.shared.isExcluded(account)
                SettingsToggleRow(
                    icon: "hand.raised",
                    title: "Never touch",
                    hint: "Notchfly won't add hooks to this account's settings or run Rewrite with it.",
                    isOn: isExcluded,
                    action: { ClaudeAccountStore.shared.setExcluded(!isExcluded, for: account) }
                )

                if agentToolsEnabled,
                   !HerdrService.dispatchAccounts([account], excludedKeys: ClaudeAccountStore.excludedKeys()).isEmpty {
                    agentToolsSection(for: account)
                }
            } else {
                Text("This account is no longer on this Mac.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .onAppear { nameInput = account?.name ?? "" }
        .onChange(of: isNameFocused) { _, focused in
            if !focused { saveName() }
        }
        .onDisappear(perform: saveName)
    }

    /// Capture mode shows neutral paths instead of this build's location and the owner's home folder.
    private var executablePath: String? {
        CaptureMode.isOn ? "/Applications/Notchfly.app/Contents/MacOS/Notchfly" : Bundle.main.executablePath
    }
    private var home: URL {
        CaptureMode.isOn ? URL(fileURLWithPath: "/Users/sample", isDirectory: true) : FileManager.default.homeDirectoryForCurrentUser
    }

    @ViewBuilder
    private func agentToolsSection(for account: ClaudeAccount) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SettingsRowView(icon: "wrench.and.screwdriver", title: "Claude Code tools") {
                EmptyView()
            }

            if MCPInstallCommand.isTranslocated(executablePath: executablePath) {
                Text("Move Notchfly to Applications first")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            } else if let commands = MCPInstallCommand.commands(
                for: account,
                excludedKeys: ClaudeAccountStore.excludedKeys(),
                executablePath: executablePath,
                home: home
            ) {
                commandBlock(
                    label: "Add",
                    command: commands.add,
                    accessibilityLabel: String(localized: "Copy add command")
                )
                commandBlock(
                    label: "Remove",
                    command: commands.remove,
                    accessibilityLabel: String(localized: "Copy remove command")
                )
            }
        }
    }

    private func commandBlock(label: LocalizedStringKey, command: String, accessibilityLabel: String) -> some View {
        let isCopied = copiedCommand == command
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .panelFont(size: 10, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                Spacer()
                PanelTextAction(
                    title: isCopied ? "Copied" : "Copy",
                    icon: isCopied ? "checkmark" : "doc.on.doc",
                    role: .quiet,
                    accessibilityLabel: accessibilityLabel,
                    action: { copyCommand(command) }
                )
            }

            Text(verbatim: command)
                .panelMachineText()
                .foregroundColor(TerminalColors.primaryText)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func copyCommand(_ command: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        copiedCommand = command
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            if copiedCommand == command { copiedCommand = nil }
        }
    }

    private var nameField: some View {
        TextField("", text: $nameInput)
            .textFieldStyle(.plain)
            .settingsTextFieldStyle()
            .accessibilityLabel(Text("Account name"))
            .focused($isNameFocused)
            .onSubmit(saveName)
    }

    private func swatch(_ color: ClaudeAccountColor, isSelected: Bool, account: ClaudeAccount) -> some View {
        Button(action: { ClaudeAccountStore.shared.setColor(color, for: account) }) {
            Circle()
                .fill(color.color)
                .frame(width: Self.swatchSize * panelScale, height: Self.swatchSize * panelScale)
                .overlay {
                    if isSelected {
                        Circle()
                            .stroke(NightPalette.ink, lineWidth: Self.selectedRingWidth)
                            .padding(Self.selectedRingInset)
                    } else {
                        Circle().strokeBorder(TerminalColors.dimmedText, lineWidth: 1)
                    }
                }
                .frame(width: 24 * panelScale, height: 24 * panelScale)
                .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(color.displayName)
        .accessibilityLabel(color.displayName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func saveName() {
        guard let account, nameInput != account.name else { return }
        ClaudeAccountStore.shared.rename(account, to: nameInput)
        nameInput = ClaudeAccountStore.shared.accounts.first { $0.id == accountId }?.name ?? nameInput
    }
}
