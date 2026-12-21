import AppKit
import SwiftUI

/// The Agent tools extension's settings: the commands that add or remove its tools in each Claude Code account.
struct AgentToolsSettingsView: View {
    @State private var copiedCommand: String?
    @Environment(\.panelScale) private var panelScale

    private var isOn: Bool { ExtensionID.agentTools.isOn() }

    private var accounts: [ClaudeAccount] {
        let excluded = ClaudeAccountStore.excludedKeys()
        return ClaudeAccountStore.shared.accounts.filter { !HerdrService.dispatchAccounts([$0], excludedKeys: excluded).isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if isOn {
                SettingsHint("Lets agents add reminders and read today's agenda. Any program running as you can use this.")
            } else {
                SettingsHint("Agent tools is off. If you added it to Claude Code, this command removes it. lazyNotch never edits that config.")
            }
            ForEach(accounts) { account in
                agentToolsSection(for: account)
            }
        }
    }

    /// Capture mode shows neutral paths instead of this build's location and the owner's home folder.
    private var executablePath: String? {
        CaptureMode.isOn ? "/Applications/lazyNotch.app/Contents/MacOS/lazyNotch" : Bundle.main.executablePath
    }
    private var home: URL {
        CaptureMode.isOn ? URL(fileURLWithPath: "/Users/sample", isDirectory: true) : FileManager.default.homeDirectoryForCurrentUser
    }

    @ViewBuilder
    private func agentToolsSection(for account: ClaudeAccount) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            SettingsRowView(icon: "wrench.and.screwdriver", title: LocalizedStringKey(account.name)) {
                EmptyView()
            }

            if MCPInstallCommand.isTranslocated(executablePath: executablePath) {
                Text("Move lazyNotch to Applications first")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
            } else if let commands = MCPInstallCommand.commands(
                for: account,
                excludedKeys: ClaudeAccountStore.excludedKeys(),
                executablePath: executablePath,
                home: home
            ) {
                if isOn {
                    commandBlock(
                        label: "Add",
                        command: commands.add,
                        accessibilityLabel: String(localized: "Copy add command")
                    )
                }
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
}
