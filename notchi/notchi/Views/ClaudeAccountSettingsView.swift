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

                SettingsRowView(icon: "paintpalette", title: "Color") {
                    HStack(spacing: 2 * panelScale) {
                        ForEach(ClaudeAccountColor.allCases, id: \.self) { color in
                            swatch(color, isSelected: color == account.color, account: account)
                        }
                    }
                }

                SettingsRowView(icon: "folder", title: "Folder") {
                    Text(Self.displayPath(for: account.directory))
                        .panelFont(size: 10, design: .monospaced)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                let isExcluded = ClaudeAccountStore.shared.isExcluded(account)
                SettingsToggleRow(
                    icon: "hand.raised",
                    title: "Never touch",
                    hint: "NotchDeck won't add hooks to this account's settings or run Rewrite with it.",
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

    @ViewBuilder
    private func agentToolsSection(for account: ClaudeAccount) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SettingsRowView(icon: "wrench.and.screwdriver", title: "Claude Code tools") {
                EmptyView()
            }

            if MCPInstallCommand.isTranslocated(executablePath: Bundle.main.executablePath) {
                Text("Move NotchDeck to Applications first")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            } else if let commands = MCPInstallCommand.commands(
                for: account,
                excludedKeys: ClaudeAccountStore.excludedKeys(),
                executablePath: Bundle.main.executablePath,
                home: FileManager.default.homeDirectoryForCurrentUser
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
                PanelPillButton(
                    title: isCopied ? "Copied" : "Copy",
                    systemImage: isCopied ? "checkmark" : "doc.on.doc",
                    action: { copyCommand(command) }
                )
                .accessibilityLabel(accessibilityLabel)
            }

            Text(verbatim: command)
                .panelFont(size: 10, design: .monospaced)
                .foregroundColor(TerminalColors.primaryText)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SettingsLayout.fieldHorizontalPadding)
                .padding(.vertical, SettingsLayout.fieldVerticalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(TerminalColors.subtleBackground)
                .cornerRadius(themedRadius(6))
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
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.primaryText)
            .padding(.horizontal, SettingsLayout.fieldHorizontalPadding)
            .padding(.vertical, SettingsLayout.fieldVerticalPadding)
            .background(NightPalette.ink.opacity(0.06))
            .cornerRadius(themedRadius(6))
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
        .buttonStyle(.plain)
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
