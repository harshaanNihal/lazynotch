import AppKit
import SwiftUI

enum LiveQuotaProvider: Equatable {
    case claude
    case codex

    var message: LocalizedStringKey {
        switch self {
        case .claude:
            "Live quota reads your Claude Code login from the Keychain and asks Anthropic's usage endpoint. Anthropic restricts third-party use of subscription logins; use at your own risk. Cost and token totals from local logs work without this."
        case .codex:
            "Live Codex quota reads your Codex login (~/.codex/auth.json) and asks ChatGPT's usage endpoint (chatgpt.com). Use at your own risk. Cost and token totals from local logs work without this."
        }
    }
}

struct LiveQuotaConfirmationCard: View {
    let provider: LiveQuotaProvider
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(provider.message)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button(action: onConfirm) {
                    Text("Turn on live quota")
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(NightPalette.glow))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Turn on live quota"))

                Button(action: onCancel) {
                    Text("Not now")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(TerminalColors.hoverBackground))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Not now"))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NightPalette.well))
    }
}

/// Asks before "Remove all hooks" edits the agents' config files.
struct HookRemovalConfirmationCard: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("This removes NotchDeck's hooks from the config files listed below. Agents won't report to NotchDeck until you add the hooks again.")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Button(role: .destructive, action: onConfirm) {
                    Text("Remove")
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(NightPalette.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(TerminalColors.red))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Remove all hooks"))

                Button(action: onCancel) {
                    Text("Cancel")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.secondaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(TerminalColors.hoverBackground))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Cancel"))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NightPalette.well))
    }
}

struct PrivacySettingsView: View {
    @State private var installedHookPaths: [String] = []
    @State private var isClaudeUsageEnabled = AppSettings.isUsageEnabled
    @State private var isCodexUsageEnabled = AppSettings.isCodexUsageEnabled
    @State private var pendingQuotaConfirmation: LiveQuotaProvider?
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showClipsSectionKey) private var showClips = false
    @AppStorage(AppSettings.showDaySectionKey) private var showDay = true
    @AppStorage(AppSettings.showHooklessAgentsKey) private var showHooklessAgents = true
    @AppStorage(AppSettings.readHooklessAgentActivityKey) private var readHooklessAgentActivity = false
    @AppStorage(AppSettings.agentToolsEnabledKey) private var agentToolsEnabled = false
    @State private var showingUninstallConfirmation = false
    @State private var showingRemoveHooksConfirmation = false
    @State private var uninstallReport: UninstallReport?
    @State private var hookRemovalErrors: [String] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var localServiceCount: Int {
        LocalServiceMonitor.shared.services.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
                if let report = uninstallReport {
                    uninstallSummaryView(report)
                } else {
                    mainContent
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear(perform: refreshState)
    }

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            hooksSection

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            claudeUsageRow
            if pendingQuotaConfirmation == .claude {
                LiveQuotaConfirmationCard(
                    provider: .claude,
                    onConfirm: confirmClaudeUsage,
                    onCancel: { pendingQuotaConfirmation = nil }
                )
            }

            codexUsageRow
            if pendingQuotaConfirmation == .codex {
                LiveQuotaConfirmationCard(
                    provider: .codex,
                    onConfirm: confirmCodexUsage,
                    onCancel: { pendingQuotaConfirmation = nil }
                )
            }

            SectionDeckPreview()
            clipboardRow
            readReceipt(showRewrite, String(localized: "\(ClipboardHistory.shared.entries.count) in memory"))
            clipsRow
            readReceipt(showClips, String(localized: "\(ClipStore.shared.clips.count) listed"))
            calendarRow
            readReceipt(showDay, String(localized: "\(PlannerStore.shared.events.count + PlannerStore.shared.tasks.count) in memory"))
            processDiscoveryRow
            readReceipt(showHooklessAgents, String(localized: "\(ProcessDiscoveryService.shared.agents.count) found"))
            hooklessAgentActivityRow
            agentToolsRow

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            infoRow(
                icon: "terminal",
                title: "Runs ps inside hooks to find the terminal",
                value: String(localized: "always on")
            )

            infoRow(
                icon: "square.grid.2x2",
                title: "Runs Herdr commands",
                value: HerdrService.isAvailable ? String(localized: "yes") : String(localized: "no")
            )

            infoRow(
                icon: "network",
                title: "Checks local web services",
                value: localServicesCountLabel
            )

            infoRow(
                icon: "dot.radiowaves.left.and.right",
                title: "Lists your listening localhost ports to suggest services, only while Local services is empty",
                value: "lsof"
            )

            filesRow
            networkRow

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            uninstallSection
        }
    }

    private var hooksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                Label {
                    Text("Adds hooks to")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.primaryText)
                } icon: {
                    Image(systemName: "link")
                        .panelIcon(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                }

                Spacer()

                if !installedHookPaths.isEmpty {
                    PanelPillButton(title: "Remove all hooks", systemImage: "trash") { showingRemoveHooksConfirmation.toggle() }
                        .accessibilityLabel(String(localized: "Remove all hooks"))
                }
            }

            if showingRemoveHooksConfirmation, !installedHookPaths.isEmpty {
                HookRemovalConfirmationCard(
                    onConfirm: {
                        showingRemoveHooksConfirmation = false
                        removeAllHooks()
                    },
                    onCancel: { showingRemoveHooksConfirmation = false }
                )
            }

            if installedHookPaths.isEmpty {
                Text("None")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(installedHookPaths, id: \.self) { path in
                        Text(verbatim: path)
                            .panelFont(size: 10, design: .monospaced)
                            .foregroundColor(TerminalColors.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }

            if !hookRemovalErrors.isEmpty {
                ForEach(hookRemovalErrors, id: \.self) { error in
                    Text(verbatim: error)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
    }

    private var claudeUsageRow: some View {
        SettingsToggleRow(icon: "key", title: "Reads your Claude Code login from the Keychain", showsStateText: true, isOn: isClaudeUsageEnabled, action: toggleClaudeUsage)
    }

    private var codexUsageRow: some View {
        SettingsToggleRow(icon: "gauge.with.dots.needle.33percent", title: "Reads your Codex login for ChatGPT quota", showsStateText: true, isOn: isCodexUsageEnabled, action: toggleCodexUsage)
    }

    private var clipboardRow: some View {
        SettingsToggleRow(icon: "doc.on.clipboard", title: "Reads the clipboard every second (memory only, skips password managers). Turning it off hides the Rewrite section.", accessibilityLabel: "Reads the clipboard every second", showsStateText: true, isOn: showRewrite, action: toggleClipboard)
    }

    private var clipsRow: some View {
        SettingsToggleRow(icon: "photo.on.rectangle.angled", title: "Reads your screenshot folder (names and thumbnails, memory only). Turning it off hides the Screens section.", accessibilityLabel: "Reads your screenshot folder", showsStateText: true, isOn: showClips, action: toggleClips)
    }

    private var calendarRow: some View {
        SettingsToggleRow(icon: "calendar", title: "Reads Calendar and Reminders. Turning it off hides the Day section.", showsStateText: true, isOn: showDay, action: { showDay.toggle() })
    }

    private var processDiscoveryRow: some View {
        SettingsToggleRow(icon: "eye", title: "Lists running agent processes on this Mac (names and folders only)", showsStateText: true, isOn: showHooklessAgents, action: {
            showHooklessAgents.toggle()
            if showHooklessAgents {
                ProcessDiscoveryService.shared.start()
            } else {
                ProcessDiscoveryService.shared.stop()
            }
        })
    }

    private var hooklessAgentActivityRow: some View {
        SettingsToggleRow(icon: "doc.text.magnifyingglass", title: "Shows what agents without hooks are doing (reads their last prompt and reply from their session files on this Mac)", showsStateText: true, isOn: readHooklessAgentActivity, action: {
            readHooklessAgentActivity.toggle()
            ProcessDiscoveryService.shared.refreshForActivityOptInChange(enabled: readHooklessAgentActivity)
        })
    }

    private var agentToolsRow: some View {
        SettingsToggleRow(icon: "wrench.and.screwdriver", title: "Lets agents add reminders and read today's agenda (any program running as you can use this)", showsStateText: true, isOn: agentToolsEnabled, action: { agentToolsEnabled.toggle() })
    }

    private func infoRow(icon: String, title: LocalizedStringKey, value: String) -> some View {
        SettingsRowView(icon: icon, title: title) {
            Text(value)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    private var localServicesCountLabel: String {
        localServiceCount == 1
            ? String(localized: "1 URL")
            : String(localized: "\(localServiceCount) URLs")
    }

    private var filesRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            SettingsRowView(icon: "folder", title: "Writes files") {
                EmptyView()
            }
            Text(verbatim: "~/Library/Application Support/Notchi/ (notes, approvals log, socket, rewrite chips, sounds)")
                .panelFont(size: 10, design: .monospaced)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "~/Library/Caches/CostUsage/ (cost cache and pricing snapshots)")
                .panelFont(size: 10, design: .monospaced)
                .foregroundColor(TerminalColors.dimmedText)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "~/.notchdeck/ (Antigravity relay and token log, only if connected)")
                .panelFont(size: 10, design: .monospaced)
                .foregroundColor(TerminalColors.dimmedText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var networkRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            SettingsRowView(icon: "antenna.radiowaves.left.and.right", title: "Sends data over the network") {
                EmptyView()
            }
            Text("Anthropic and OpenAI usage endpoints when live quota is on, and pricing catalogs for cost estimates:")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            // Receipts are relative times, so a minute tick is enough, and only while this page is open.
            TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: 2) {
                receiptLine("• api.anthropic.com/api/oauth/usage & api.anthropic.com/v1/messages (Claude live quota + fallback)", host: "api.anthropic.com", now: context.date)
                receiptLine("• chatgpt.com/backend-api/wham/usage (Codex live quota)", host: "chatgpt.com", now: context.date)
                receiptLine("• models.dev/api.json (model pricing catalog)", host: "models.dev", now: context.date)
                Text("• Rewrite: the text you rewrite, to Anthropic through your Claude CLI")
                Text("• Git PR: GitHub, through your gh CLI, when Show Git branch & PR is on")
                if localServiceCount > 0 {
                    Text(verbatim: "• \(localServicesCountLabel) configured in Local Services")
                }
            }
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.dimmedText)
            .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
    }

    /// A ledger line with when NotchDeck last reached that host this run.
    private func receiptLine(_ line: String, host: String, now: Date) -> Text {
        Text(verbatim: line)
            + Text(verbatim: " · ").foregroundColor(TerminalColors.dimmedText)
            + Text(NetworkReceipts.receipt(host: host, now: now)).foregroundColor(TerminalColors.secondaryText)
    }

    /// A quiet count under a read row of what that read currently holds; nothing while the read is off.
    @ViewBuilder
    private func readReceipt(_ isOn: Bool, _ text: String) -> some View {
        if isOn {
            Text(text)
                .panelFont(size: 10, transform: { $0.monospacedDigit() })
                .foregroundColor(TerminalColors.dimmedText)
                .padding(.leading, 28)
                .padding(.top, -SettingsLayout.sectionSpacing / 2)
        }
    }

    @ViewBuilder
    private var uninstallSection: some View {
        if showingUninstallConfirmation {
            VStack(alignment: .leading, spacing: 8) {
                Text("This will remove:")
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)

                VStack(alignment: .leading, spacing: 2) {
                    Text("• NotchDeck hooks from Claude, Codex, and Devin configs (never touches Never touch profiles or Claude Code logins)")
                    Text("• NotchDeck's own Keychain entries (com.ruban.notchi)")
                    Text("• ~/Library/Application Support/Notchi/, ~/Library/Caches/CostUsage/, ~/.notchi/, and ~/.notchdeck/ if present")
                    Text("• App preferences (com.ruban.notchi)")
                }
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

                Text("If you connected NotchDeck tools to Claude Code, also run the remove command shown in Providers → Account.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Note: NotchDeck shares its bundle ID (com.ruban.notchi) and Application Support folder with upstream Notchi, so this also removes upstream Notchi's settings if both were installed.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Button(action: performUninstall) {
                        Text("Uninstall everything")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(NightPalette.ink)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(TerminalColors.red))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Confirm uninstall"))

                    Button(action: { showingUninstallConfirmation = false }) {
                        Text("Cancel")
                            .panelFont(size: 11, weight: .medium)
                            .foregroundColor(TerminalColors.secondaryText)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(TerminalColors.hoverBackground))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Cancel"))
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NightPalette.well))
        } else {
            Button(action: {
                if reduceMotion || ThemeStore.shared.resolved.motion == .still {
                    showingUninstallConfirmation = true
                } else {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        showingUninstallConfirmation = true
                    }
                }
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "trash")
                        .panelFont(size: 12)
                    Text("Uninstall NotchDeck…")
                        .panelFont(size: 12, weight: .medium)
                }
                .foregroundColor(TerminalColors.red)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, SettingsLayout.quitButtonVerticalPadding)
                .padding(.horizontal, SettingsLayout.quitButtonHorizontalPadding)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(TerminalColors.red.opacity(0.1))
                        .padding(.horizontal, -SettingsLayout.quitButtonHorizontalPadding)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Uninstall NotchDeck"))
        }
    }

    private func uninstallSummaryView(_ report: UninstallReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(report.succeeded ? "NotchDeck data removed" : "Uninstall finished with errors")
                .panelFont(size: 13, weight: .semibold)
                .foregroundColor(report.succeeded ? NightPalette.glowInk : TerminalColors.red)

            if !report.removedItems.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Removed:")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.primaryText)
                    ForEach(report.removedItems, id: \.self) { item in
                        Text(verbatim: "• \(item)")
                            .panelFont(size: 10, design: .monospaced)
                            .foregroundColor(TerminalColors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if !report.errors.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Errors:")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.red)
                    ForEach(report.errors, id: \.self) { err in
                        Text(verbatim: "• \(err)")
                            .panelFont(size: 10)
                            .foregroundColor(TerminalColors.red)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Text("NotchDeck shares its bundle ID (com.ruban.notchi) and Application Support folder with upstream Notchi, so any shared settings from upstream Notchi were also removed.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .fixedSize(horizontal: false, vertical: true)

            Text("You can now drag NotchDeck to the Trash.")
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)

            Button(action: { NSApplication.shared.terminate(nil) }) {
                Text("Quit")
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(NightPalette.glow))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Quit"))
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(NightPalette.well))
    }

    // MARK: - Actions

    private func refreshState() {
        ClaudeAccountStore.shared.refresh()
        installedHookPaths = Uninstaller.installedHookConfigPaths()
        isClaudeUsageEnabled = AppSettings.isUsageEnabled
        isCodexUsageEnabled = AppSettings.isCodexUsageEnabled
    }

    private func removeAllHooks() {
        let report = Uninstaller().removeAllHooks()
        hookRemovalErrors = report.errors
        refreshState()
    }

    private func toggleClaudeUsage() {
        if isClaudeUsageEnabled {
            AppSettings.isUsageEnabled = false
            ClaudeUsageService.shared.stopPolling()
            ClaudeUsageServices.shared.stopPolling()
            isClaudeUsageEnabled = false
            if pendingQuotaConfirmation == .claude { pendingQuotaConfirmation = nil }
        } else {
            pendingQuotaConfirmation = pendingQuotaConfirmation == .claude ? nil : .claude
        }
    }

    private func confirmClaudeUsage() {
        pendingQuotaConfirmation = nil
        ClaudeUsageServices.shared.connectAndStartPolling()
        isClaudeUsageEnabled = AppSettings.isUsageEnabled
    }

    private func toggleCodexUsage() {
        if isCodexUsageEnabled {
            AppSettings.isCodexUsageEnabled = false
            CodexUsageService.shared.stopPolling()
            CodexUsageService.shared.clear()
            isCodexUsageEnabled = false
            if pendingQuotaConfirmation == .codex { pendingQuotaConfirmation = nil }
        } else {
            pendingQuotaConfirmation = pendingQuotaConfirmation == .codex ? nil : .codex
        }
    }

    private func confirmCodexUsage() {
        pendingQuotaConfirmation = nil
        CodexUsageService.shared.connectAndStartPolling()
        isCodexUsageEnabled = AppSettings.isCodexUsageEnabled
    }

    private func toggleClipboard() {
        showRewrite.toggle()
        if showRewrite {
            ClipboardHistory.shared.start()
        } else {
            ClipboardHistory.shared.stop()
        }
    }

    private func toggleClips() {
        showClips.toggle()
        if showClips {
            ClipStore.shared.start()
        } else {
            ClipStore.shared.stop()
        }
    }

    private func performUninstall() {
        uninstallReport = Uninstaller().uninstall()
        isClaudeUsageEnabled = false
        isCodexUsageEnabled = false
        installedHookPaths = []
    }
}
