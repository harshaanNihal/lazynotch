import AppKit
import SwiftUI

struct LiveQuotaConfirmationCard: View {
    let provider: AgentProvider
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ConfirmationCard(
            confirm: PanelTextAction(title: "Turn on live quota", role: .alive, action: onConfirm),
            cancel: PanelTextAction(title: "Not now", role: .quiet, action: onCancel)
        ) {
            if let disclosure = provider.integration.liveQuotaDisclosure { ConfirmationMessage(disclosure) }
        }
    }
}

/// Asks before "Remove all hooks" edits the agents' config files.
struct HookRemovalConfirmationCard: View {
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ConfirmationCard(
            confirm: PanelTextAction(title: "Remove all hooks", role: .destructive, action: onConfirm),
            cancel: PanelTextAction(title: "Cancel", role: .quiet, action: onCancel)
        ) {
            ConfirmationMessage("This removes lazyNotch's hooks from the config files listed below. Agents won't report to lazyNotch until you add the hooks again.")
        }
    }
}

private struct ConfirmationMessage: View {
    let text: LocalizedStringResource
    init(_ text: LocalizedStringResource) { self.text = text }

    var body: some View {
        Text(text)
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct PrivacySettingsView: View {
    @State private var installedHookPaths: [String] = []
    @State private var isClaudeUsageEnabled = AppSettings.isUsageEnabled
    @State private var isCodexUsageEnabled = AppSettings.isCodexUsageEnabled
    @State private var pendingQuotaConfirmation: AgentProvider?
    @AppStorage(AppSettings.showHooklessAgentsKey) private var showHooklessAgents = true
    @AppStorage(AppSettings.readHooklessAgentActivityKey) private var readHooklessAgentActivity = false
    @AppStorage(AppSettings.controlTerminalTabsKey) private var controlTerminalTabs = true
    @AppStorage(AppSettings.showClaudeAccountKey) private var showClaudeAccount = false
    /// Agents found by the process scan that no hook or Herdr pane already covers.
    private var hooklessFoundCount: Int {
        SessionStore.shared.agents.filter { if case .process = $0.id { true } else { false } }.count
    }
    @State private var showingUninstallConfirmation = false
    @State private var showingRemoveHooksConfirmation = false
    @State private var uninstallReport: UninstallReport?
    @State private var hookRemovalErrors: [String] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

    private var localServiceCount: Int {
        ExtensionID.localServices.isOn() ? LocalServiceMonitor.shared.services.count : 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if let report = uninstallReport {
                uninstallSummaryView(report)
            } else {
                mainContent
            }
        }
        .onAppear(perform: refreshState)
    }

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            hooksSection

            groupHeader("Reads")

            claudeUsageRow
            if pendingQuotaConfirmation == .claude {
                LiveQuotaConfirmationCard(
                    provider: .claude,
                    onConfirm: confirmClaudeUsage,
                    onCancel: { pendingQuotaConfirmation = nil }
                )
            }

            claudeAccountRow

            codexUsageRow
            if pendingQuotaConfirmation == .codex {
                LiveQuotaConfirmationCard(
                    provider: .codex,
                    onConfirm: confirmCodexUsage,
                    onCancel: { pendingQuotaConfirmation = nil }
                )
            }

            connectedAgentsRow
            spendLogsRow
            clipboardRow
            toolRows
            earlierSessionsRow
            screenshotsRow
            shelfRow
            microphoneRow
            frontWindowRow
            calendarRow
            callWatchRow
            processDiscoveryRow
            readReceipt(showHooklessAgents, String(localized: "\(hooklessFoundCount) found"))
            hooklessAgentActivityRow
            agentToolsRow
            terminalTabsRow

            groupHeader("Runs")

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
                title: "Lists your listening localhost ports to suggest services",
                value: "lsof"
            )

            groupHeader("Writes and network")
            filesRow
            networkRow

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            removeHooksSection
            uninstallSection
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: pendingQuotaConfirmation)
    }

    private func groupHeader(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .panelKicker()
            .padding(.top, SettingsLayout.sectionSpacing)
            .accessibilityAddTraits(.isHeader)
    }

    private var hooksSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            SettingsRowView(icon: "link", title: "Adds hooks to") { EmptyView() }

            if installedHookPaths.isEmpty {
                Text("None")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
                    .padding(.leading, titleInset)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(installedHookPaths, id: \.self) { path in
                        Text(verbatim: path)
                            .panelMachineText()
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(.leading, titleInset)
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

    private var titleInset: CGFloat { SettingsRowView<EmptyView>.titleInset(panelScale: panelScale) }

    /// Last on the page, above Uninstall: the loud action no longer opens an information page.
    @ViewBuilder
    private var removeHooksSection: some View {
        if !installedHookPaths.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                PanelTextAction(title: "Remove all hooks", icon: "trash", role: .destructive) { showingRemoveHooksConfirmation.toggle() }
                if showingRemoveHooksConfirmation {
                    HookRemovalConfirmationCard(
                        onConfirm: {
                            showingRemoveHooksConfirmation = false
                            removeAllHooks()
                        },
                        onCancel: { showingRemoveHooksConfirmation = false }
                    )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: showingRemoveHooksConfirmation)
        }
    }

    private var claudeUsageRow: some View {
        SettingsToggleRow(icon: "key", title: "Claude live quota", hint: "Reads your Claude Code login from the Keychain. Also under Connections › Live Claude quota.", isOn: isClaudeUsageEnabled, action: toggleClaudeUsage)
    }

    private var claudeAccountRow: some View {
        SettingsToggleRow(icon: "person.crop.circle", title: "Show Claude account", hint: "Asks Anthropic's profile endpoint who is signed in, only while on.", isOn: showClaudeAccount, action: {
            showClaudeAccount.toggle()
            ClaudeUsageServices.shared.setProfileShown(showClaudeAccount)
        })
    }

    private var codexUsageRow: some View {
        SettingsToggleRow(icon: "gauge.with.dots.needle.33percent", title: "Codex live quota", hint: "Reads your Codex login for ChatGPT quota.", isOn: isCodexUsageEnabled, action: toggleCodexUsage)
    }

    /// What an ON extension reads: a line here, never a switch. Switches live on the Extensions screen.
    @ViewBuilder
    private func extensionRead(_ id: ExtensionID, icon: String, title: LocalizedStringKey, hint: LocalizedStringKey, receipt: @autoclosure () -> String? = nil) -> some View {
        if id.isOn() {
            VStack(alignment: .leading, spacing: 4) {
                SettingsRowView(icon: icon, title: title) { EmptyView() }
                SettingsHint(hint)
                if let receipt = receipt() {
                    Text(receipt)
                        .panelFont(size: 10, tabular: true)
                        .foregroundColor(TerminalColors.dimmedText)
                        .padding(.leading, titleInset)
                }
            }
        }
    }

    private var connectedAgentsRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "text.bubble", title: "Connected agents") { EmptyView() }
            SettingsHint("Reads the transcripts and local databases of agents you connect, for prompts, replies and context size. Stays on this Mac.")
        }
    }

    private var spendLogsRow: some View {
        extensionRead(.spend, icon: "chart.bar", title: "Session logs · Spend", hint: "Reads Claude Code, Codex and Devin session logs to add up tokens and cost.")
    }

    private var clipboardRow: some View {
        extensionRead(ExtensionID.clipboard.isOn() ? .clipboard : .rewrite, icon: "doc.on.clipboard", title: "Clipboard", hint: "Reads the clipboard every second (memory only, skips password managers).", receipt: String(localized: "\(ClipboardHistory.shared.entries.count) in memory"))
    }

    @ViewBuilder
    private var toolRows: some View {
        extensionRead(.search, icon: "magnifyingglass", title: "Apps and files · Search", hint: "Asks Spotlight for names that match what you type. Nothing you type is kept.")
        extensionRead(.quickTools, icon: "text.viewfinder", title: "Screen · Quick tools", hint: "Reads the text in the part of the screen you select, on this Mac. The picture is deleted at once.")
        extensionRead(.system, icon: "gauge.with.dots.needle.50percent", title: "Processor, memory and network · System", hint: "Reads how busy this Mac is, only while the Tools page is open.")
    }

    private var earlierSessionsRow: some View {
        extensionRead(.dispatch, icon: "clock.arrow.circlepath", title: "Earlier sessions · Dispatch", hint: "Reads the end of your newest Claude session files for their title and folder, while its page is open.")
    }

    private var screenshotsRow: some View {
        extensionRead(.screens, icon: "photo.on.rectangle.angled", title: "Screenshots · Screens", hint: "Reads your screenshot folder (names and thumbnails, memory only).", receipt: String(localized: "\(ClipStore.shared.clips.count) listed"))
    }

    private var shelfRow: some View {
        extensionRead(.shelf, icon: "tray", title: "Dragged files · Shelf", hint: "Notices when you drag a file, so the notch can offer places to drop it. Keeps bookmarks, names and dates of the files you keep, never copies.")
    }

    private var microphoneRow: some View {
        extensionRead(.voice, icon: "mic", title: "Microphone · Voice typing", hint: "Listens only while you hold right Option, right Command with Talk to agents, or both with Control the Mac, on this Mac. Audio and words are never saved or logged.")
    }

    private var frontWindowRow: some View {
        extensionRead(.voice, icon: "cursorarrow.click.2", title: "Front window · Control the Mac", hint: "Only with Control the Mac on: when you ask, reads the text of the front window of TextEdit, Notes, Reminders, Calendar or a new Mail message, and presses buttons there.")
    }

    private var calendarRow: some View {
        extensionRead(.day, icon: "calendar", title: "Calendar · Day", hint: "Reads Calendar and Reminders.", receipt: String(localized: "\(PlannerStore.shared.events.count + PlannerStore.shared.tasks.count) in memory"))
    }

    private var callWatchRow: some View {
        SettingsHint("Quiet during calls: reads which apps are using the microphone. Nothing is listened to or recorded.")
    }

    private var processDiscoveryRow: some View {
        SettingsToggleRow(icon: "eye", title: "Show agents without hooks", hint: "Lists running agent processes on this Mac (names and folders only).", isOn: showHooklessAgents, action: {
            showHooklessAgents.toggle()
            SectionServices.hooklessChanged()
        })
    }

    private var hooklessAgentActivityRow: some View {
        SettingsToggleRow(icon: "doc.text.magnifyingglass", title: "Agent activity", hint: "Shows what agents without hooks are doing, from their last prompt and reply in session files on this Mac.", isOn: readHooklessAgentActivity, action: {
            readHooklessAgentActivity.toggle()
            ProcessDiscoveryService.shared.refreshForActivityOptInChange(enabled: readHooklessAgentActivity)
        })
    }

    @ViewBuilder
    private var terminalTabsRow: some View {
        SettingsToggleRow(icon: "macwindow.on.rectangle", title: "Terminal tabs", hint: "Controls iTerm2 and Terminal tabs with AppleScript, to jump to the exact tab. With Type into iTerm2 on, spoken messages are typed there too. Asks for Automation permission once.", isOn: controlTerminalTabs, action: { controlTerminalTabs.toggle() })
        if !TerminalJumpService.automationDenied.isEmpty {
            SettingsHint("macOS refused Automation for your terminal, so lazyNotch can't pick the exact tab. Allow it under Privacy & Security › Automation.")
            PanelTextAction(title: "Open System Settings") {
                guard let url = MusicView.automationSettingsURL else { return }
                NSWorkspace.shared.open(url)
            }
            .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
        }
    }

    private var agentToolsRow: some View {
        extensionRead(.agentTools, icon: "wrench.and.screwdriver", title: "Agent tools", hint: "Lets agents add reminders and read today's agenda. Any program running as you can use this.")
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
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "folder", title: "Writes files") {
                EmptyView()
            }
            ledgerPath("~/Library/Application Support/lazyNotch/", "notes, approvals log, socket, rewrite chips, sounds", color: TerminalColors.secondaryText)
            ledgerPath("~/Library/Application Support/NotchDeck/", "per-provider cost ledgers", color: TerminalColors.secondaryText)
            ledgerPath("~/Library/Caches/CostUsage/", "cost cache and pricing snapshots", color: TerminalColors.secondaryText)
            ledgerPath("~/Library/Caches/Notchfly/", "link to the bundled media helper, while Music is on", color: TerminalColors.secondaryText)
            ledgerPath("~/.notchdeck/", "Antigravity relay and token log, only if connected", color: TerminalColors.secondaryText)
            ledgerPath("~/Library/Application Support/lazyNotch/shelf.json", "the files you put on the Shelf, only once you keep one", color: TerminalColors.secondaryText)
            ledgerPath("~/Library/Application Support/lazyNotch/Plugins/", "plugins you added and what they remember", color: TerminalColors.secondaryText)
            ledgerPath("~/.cursor/", "hooks.json, its backup and lazyNotch's hook script, only if Cursor is connected", color: TerminalColors.secondaryText)
            ledgerPath("~/.config/opencode/", "plugins/lazynotch.js, only if OpenCode is connected", color: TerminalColors.secondaryText)
            ledgerPath("~/.gemini/", "settings.json, its backup and lazyNotch's hook script, only if Gemini CLI is connected", color: TerminalColors.secondaryText)
            ledgerPath("~/.copilot/hooks/", "lazyNotch's hooks and hook script, only if Copilot CLI is connected", color: TerminalColors.secondaryText)
            SettingsHint("Notchfly and NotchDeck are lazyNotch's older names; the folders keep them.")
        }
    }

    /// A path stays verbatim; only its description is localized.
    private func ledgerPath(_ path: String, _ description: LocalizedStringKey, color: Color) -> some View {
        (Text(verbatim: path + " (") + Text(description) + Text(verbatim: ")"))
            .panelMachineText()
            .foregroundColor(color)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var networkRow: some View {
        VStack(alignment: .leading, spacing: 4) {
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
                receiptLine("• api.anthropic.com/api/oauth/usage & api.anthropic.com/v1/messages", "Claude live quota + fallback", host: "api.anthropic.com", now: context.date)
                receiptLine("• api.anthropic.com/api/oauth/profile", "Claude account, once per login, only when Show Claude account is on", host: "api.anthropic.com", now: context.date)
                receiptLine("• chatgpt.com/backend-api/wham/usage", "Codex live quota", host: "chatgpt.com", now: context.date)
                receiptLine("• models.dev/api.json", "model pricing catalog, only while Spend is on", host: "models.dev", now: context.date)
                receiptLine("• api.devin.ai/v3", "Devin Cloud sessions, only once you connect an API key", host: "api.devin.ai", now: context.date)
                Text("• Rewrite: the text you rewrite, and what Claude reads in a folder you ask about, to Anthropic through your Claude CLI")
                Text("• Voice typing: a message you speak to an agent is typed into its terminal and goes to its provider like anything typed there; a spoken answer to a question goes back through its card instead. Only with Talk to agents on")
                Text("• Voice typing: the dictated text, to Anthropic through your Claude CLI, only when Tidy with Claude is on")
                receiptLine("• api.anthropic.com/v1/messages", "Control the Mac: what you asked and the front window's text, with your own API key, only while it is on", host: "api.anthropic.com", now: context.date)
                Text("• Voice typing: Apple's speech model, downloaded from Apple when you switch it on or change language")
                Text("• Git PR: GitHub, through your gh CLI, when Show Git branch & PR is on")
                Text("• Spotify artwork: the image URL Spotify reports, only when Music falls back to Spotify")
                receiptLine("• api.github.com/repos/harshaanNihal/lazynotch/releases/latest", "latest version, once a day, only when Tell me about new versions is on", host: "api.github.com", now: context.date)
                receiptLine("• raw.githubusercontent.com/harshaanNihal/lazynotch-store", "the store, only when you browse, add or update", host: "raw.githubusercontent.com", now: context.date)
                ForEach(Extensions.pluginSites, id: \.site) { entry in
                    receiptLine("• \(entry.site)", "the \(entry.plugin) plugin, while it is on", host: entry.site, now: context.date)
                }
                receiptLine("• api.telegram.org", "your own bot: that an agent needs you, the full request only if you choose that, and your answers, only while Phone is on", host: "api.telegram.org", now: context.date)
                receiptLine("• lrclib.net/api/get", "song title, artist and album, only when Show lyrics is on", host: "lrclib.net", now: context.date)
                if localServiceCount > 0 {
                    Text("• \(localServicesCountLabel) configured in Local Services")
                }
            }
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.dimmedText)
            .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
    }

    /// A ledger line with when lazyNotch last reached that host this run.
    private func receiptLine(_ path: String, _ description: LocalizedStringKey, host: String, now: Date) -> Text {
        Text(verbatim: path + " (") + Text(description) + Text(verbatim: ")")
            + Text(verbatim: " · ").foregroundColor(TerminalColors.dimmedText)
            + Text(NetworkReceipts.receipt(host: host, now: now)).foregroundColor(TerminalColors.secondaryText).monospacedDigit()
    }

    /// A quiet count under a read row of what that read currently holds; nothing while the read is off.
    @ViewBuilder
    private func readReceipt(_ isOn: Bool, _ text: @autoclosure () -> String) -> some View {
        if isOn {
            Text(text())
                .panelFont(size: 10, tabular: true)
                .foregroundColor(TerminalColors.dimmedText)
                .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
                .padding(.top, -SettingsLayout.sectionSpacing / 2)
        }
    }

    @ViewBuilder
    private var uninstallSection: some View {
        if showingUninstallConfirmation {
            ConfirmationCard(
                confirm: PanelTextAction(title: "Uninstall everything", role: .destructive, accessibilityLabel: String(localized: "Confirm uninstall"), action: performUninstall),
                cancel: PanelTextAction(title: "Cancel", role: .quiet, action: { showingUninstallConfirmation = false })
            ) {
            Text("This will remove:")
                .panelFont(size: 12, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)

            VStack(alignment: .leading, spacing: 2) {
                Text("• lazyNotch hooks from Claude, Codex, Devin, Cursor, OpenCode, Gemini CLI, and Copilot CLI (never touches profiles or Claude Code logins)")
                Text("• lazyNotch's Cursor hook script and the backup of ~/.cursor/hooks.json, if present")
                Text("• the backup of ~/.gemini/settings.json, if present")
                Text("• lazyNotch's own Keychain entries (com.lazynotch.app)")
                Text("• ~/Library/Application Support/lazyNotch/ and NotchDeck/, ~/Library/Caches/CostUsage/ and Notchfly/, ~/.lazynotch/, and ~/.notchdeck/ if present")
                Text("• App preferences (com.lazynotch.app)")
            }
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.secondaryText)
            .fixedSize(horizontal: false, vertical: true)

            Text("If you connected lazyNotch tools to Claude Code, also run its remove command, shown in Settings → Extensions → Agent tools.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            PanelTextAction(title: "Uninstall lazyNotch…", icon: "trash", role: .destructive, accessibilityLabel: String(localized: "Uninstall lazyNotch")) {
                withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
                    showingUninstallConfirmation = true
                }
            }
            .padding(.vertical, SettingsLayout.quitButtonVerticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func uninstallSummaryView(_ report: UninstallReport) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(report.succeeded ? "lazyNotch data removed" : "Uninstall finished with errors")
                .panelFont(size: 13, weight: .semibold)
                .foregroundColor(report.succeeded ? TerminalColors.primaryText : TerminalColors.red)

            if !report.removedItems.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Removed:")
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.primaryText)
                    ForEach(report.removedItems, id: \.self) { item in
                        Text(verbatim: "• \(item)")
                            .panelMachineText()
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

            Text("You can now drag lazyNotch to the Trash.")
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)

            PanelTextAction(title: "Quit", role: .alive) {
                NSApplication.shared.terminate(nil)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Actions

    private func refreshState() {
        isClaudeUsageEnabled = AppSettings.isUsageEnabled
        isCodexUsageEnabled = AppSettings.isCodexUsageEnabled
        Task {
            await ClaudeAccountStore.shared.refreshInBackground()
            let accounts = ClaudeAccountStore.shared.accounts
            let excludedKeys = ClaudeAccountStore.excludedKeys()
            installedHookPaths = await Task.detached(priority: .utility) {
                Uninstaller.scanInstalledHookConfigPaths(accounts: accounts, excludedKeys: excludedKeys)
            }.value
        }
    }

    private func removeAllHooks() {
        let report = Uninstaller().removeAllHooks()
        hookRemovalErrors = report.errors
        refreshState()
    }

    private func toggleClaudeUsage() {
        if isClaudeUsageEnabled {
            AppSettings.isUsageEnabled = false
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

    private func performUninstall() {
        uninstallReport = Uninstaller().uninstall()
        isClaudeUsageEnabled = false
        isCodexUsageEnabled = false
        installedHookPaths = []
    }
}
