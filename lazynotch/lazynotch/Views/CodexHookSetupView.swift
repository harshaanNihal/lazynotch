import SwiftUI
import AppKit

struct CodexHookSetupView: View {
    let setup: CodexHookSetup?
    let isChecking: Bool
    let hasSession: Bool
    let recheck: () -> Void
    @State private var copied = false
    @State private var launchFailed = false
    @State private var isLaunching = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 12 * panelScale) {
            Text(message)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            if setup?.readiness != .approved, setup?.launchCommand != nil {
                VStack(alignment: .leading, spacing: 8 * panelScale) {
                    setupStep(1) {
                        Text("Open Codex in Terminal")
                    }
                    setupStep(2) {
                        VStack(alignment: .leading, spacing: 2 * panelScale) {
                            Text("Approve the lazyNotch hook under each event in Codex:")
                                .fixedSize(horizontal: false, vertical: true)
                            Text(verbatim: "/hooks · lazynotch-codex-hook.sh")
                                .panelMachineText()
                            Text(verbatim: "SessionStart · UserPromptSubmit · Stop")
                                .panelMachineText()
                        }
                    }
                    setupStep(3) {
                        Text("Send a message in a new Codex chat")
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if setup?.readiness != .approved, let command = setup?.launchCommand {
                Text(command)
                    .panelMachineText()
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }

            HStack(spacing: 12 * panelScale) {
                if setup?.readiness != .approved, let command = setup?.launchCommand {
                    PanelTextAction(title: "Open in Terminal", role: .alive, action: openTerminal)
                        .disabled(isLaunching)
                    PanelTextAction(title: copied ? "Copied" : "Copy command", role: .quiet) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(command, forType: .string)
                        copied = true
                        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copied = false
                        }
                    }
                }

                PanelTextAction(title: isChecking ? "Checking…" : "Check again", role: .quiet, action: recheck)
                    .disabled(isChecking)
            }

            if launchFailed {
                Text("Couldn’t open Terminal. Copy the command and paste it into your terminal instead.")
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
        .padding(.bottom, 8 * panelScale)
    }

    private func setupStep<Content: View>(_ number: Int, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 8 * panelScale) {
            Text(number.formatted())
                .panelFont(size: 12, weight: .semibold, design: .serif)
                .foregroundColor(TerminalColors.secondaryText)
                .frame(width: 16 * panelScale, alignment: .leading)
                .accessibilityHidden(true)

            content()
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .padding(.top, 2 * panelScale)
        }
    }

    private var message: String {
        guard let setup else { return String(localized: "Checking Codex approval…") }
        guard setup.executableURL != nil else {
            return String(localized: "Couldn’t find the Codex app or CLI. Install Codex, then check again.")
        }
        switch setup.readiness {
        case .approved:
            return hasSession
                ? String(localized: "Connected. lazyNotch has received activity from Codex.")
                : String(localized: "Approval complete. Start a new Codex chat and send a message to see its creature in the flock. Existing chats may need to be reopened.")
        case .needsApproval:
            return String(localized: "Approve lazyNotch’s hooks to show your Codex agents.")
        case .disabled:
            return String(localized: "Codex reports that lazyNotch’s hooks are disabled. Review them in /hooks. If your organization manages hooks, your administrator may need to enable them.")
        case .notRegistered:
            return String(localized: "Codex couldn’t find all three lazyNotch hooks. Turn the Codex toggle off and on to reinstall, then check again. If your organization restricts hooks, contact your administrator.")
        case .unverified:
            return String(localized: "Couldn’t verify Codex approval. Your Codex version may not support this check. Review /hooks if available, then try a new chat.")
        }
    }

    /// Said aloud too: the failure text is the only feedback a VoiceOver user gets.
    private func reportLaunchFailed() {
        launchFailed = true
        AccessibilityNotification.Announcement(String(localized: "Couldn’t open Terminal. Copy the command and paste it into your terminal instead.")).post()
    }

    private func openTerminal() {
        guard let executable = setup?.executableURL else { return }
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            reportLaunchFailed()
            return
        }
        isLaunching = true
        Task { @MainActor in
            defer { isLaunching = false }
            do {
                let launcher = try CodexHookStatusService.writeLauncher(executable: executable)
                _ = try await NSWorkspace.shared.open(
                    [launcher],
                    withApplicationAt: terminal,
                    configuration: NSWorkspace.OpenConfiguration()
                )
                launchFailed = false
            } catch {
                reportLaunchFailed()
            }
        }
    }
}
