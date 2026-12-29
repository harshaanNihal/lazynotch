import Foundation
import SwiftUI

/// One feature extension: what the Extensions screen lists, and how it starts and stops.
struct FeatureExtension: Identifiable {
    let id: ExtensionID
    let name: String
    let summary: String
    let symbol: String
    /// The panel tab this extension adds.
    var page: AuxPage?
    /// False when the extension can't work on this Mac (Dispatch with neither Herdr nor tmux installed).
    var isAvailable: () -> Bool = { true }
    /// Why it can't be turned on, shown under its row.
    var requirement: String?
    /// What turning it off would cost, shown under its row while it is on and that would happen.
    var offWarning: () -> String? = { nil }
    /// A settings screen that already exists for it; the row opens it while the extension is on.
    var settings: SettingsScreen?
    /// True when its settings hold something needed after it is off (Agent tools' remove command).
    var settingsWhenOff = false
    var activate: @MainActor () -> Void = {}
    var deactivate: @MainActor () -> Void = {}
}

/// The catalog of feature extensions, in the order the Extensions screen lists them within each group. An off extension's
/// singletons are never touched, so everything that starts or stops one lives in its `activate`/`deactivate`.
@MainActor
enum Extensions {
    static let all: [FeatureExtension] = [
        FeatureExtension(
            id: .day, name: String(localized: "Day"),
            summary: String(localized: "Calendar, reminders, notes and a focus timer."),
            symbol: "calendar", page: .planner,
            offWarning: {
                guard FocusTimer.isCreated, FocusTimer.shared.phase != .idle else { return nil }
                return String(localized: "A Focus session is running. Turning Day off ends it.")
            },
            settings: .extension(.day),
            activate: { PlannerStore.resumeIfCreated() },
            deactivate: {
                FocusTimer.stopIfCreated()
                PlannerStore.stopIfCreated()
            }
        ),
        FeatureExtension(
            id: .music, name: String(localized: "Music"),
            summary: String(localized: "Now playing in the panel and the closed notch."),
            symbol: "music.note", page: .media, settings: .extension(.music)
        ),
        FeatureExtension(
            id: .screens, name: String(localized: "Screens"),
            summary: String(localized: "Your latest screenshots, one tap away."),
            symbol: "photo.on.rectangle.angled", page: .clips,
            activate: { ClipStore.shared.start() },
            deactivate: { ClipStore.shared.stop() }
        ),
        FeatureExtension(
            id: .rewrite, name: String(localized: "Rewrite"),
            summary: String(localized: "Rewrite what you copied, with a shortcut."),
            symbol: "text.redaction", page: .ask, settings: .extension(.rewrite),
            activate: {
                ClipboardHistory.sync()
                GlobalShortcutService.shared.reloadShortcut()
            },
            deactivate: {
                ClipboardHistory.sync()
                GlobalShortcutService.shared.reloadShortcut()
            }
        ),
        FeatureExtension(
            id: .shelf, name: String(localized: "Shelf"),
            summary: String(localized: "Keep files at the notch, to AirDrop or give to an agent."),
            symbol: "tray", page: .shelf,
            activate: { ShelfDropController.shared.start() },
            deactivate: { ShelfDropController.stopIfCreated() }
        ),
        FeatureExtension(
            id: .search, name: String(localized: "Search"),
            summary: String(localized: "Find an app or a file and open it."),
            symbol: "magnifyingglass", page: .tools,
            deactivate: { ToolSearch.stopIfCreated() }
        ),
        FeatureExtension(
            id: .controls, name: String(localized: "Controls"),
            summary: String(localized: "Volume, sound output, brightness, microphone and keep awake."),
            symbol: "slider.horizontal.3", page: .tools,
            deactivate: { StayAwake.stopIfCreated() }
        ),
        FeatureExtension(
            id: .timers, name: String(localized: "Timers"),
            summary: String(localized: "Timers and alarms that ring at the notch."),
            symbol: "timer", page: .tools,
            offWarning: {
                guard TimerStore.isCreated, TimerStore.shared.timers.contains(where: { !$0.hasRung }) else { return nil }
                return String(localized: "A timer is set. Turning Timers off removes it.")
            },
            activate: { TimerStore.shared.start() },
            deactivate: { TimerStore.stopIfCreated() }
        ),
        FeatureExtension(
            id: .clipboard, name: String(localized: "Clipboard"),
            summary: String(localized: "What you copied, to search and copy again."),
            symbol: "doc.on.clipboard", page: .tools,
            activate: { ClipboardHistory.sync() },
            deactivate: { ClipboardHistory.sync() }
        ),
        FeatureExtension(
            id: .system, name: String(localized: "System"),
            summary: String(localized: "Processor, memory, disk, battery and network while you look."),
            symbol: "gauge.with.dots.needle.50percent", page: .tools
        ),
        FeatureExtension(
            id: .quickTools, name: String(localized: "Quick tools"),
            summary: String(localized: "Pick a colour, copy text from the screen, change the wallpaper."),
            symbol: "eyedropper", page: .tools
        ),
        FeatureExtension(
            id: .dispatch, name: String(localized: "Dispatch"),
            summary: String(localized: "Start an agent from the panel, with or without a terminal."),
            symbol: "paperplane", page: .ask,
            isAvailable: { DispatchBackend.isInstalled },
            requirement: String(localized: "Needs Claude Code"),
            settings: .extension(.dispatch),
            activate: {
                DispatchBackend.syncPolling()
                AgentSleeper.sync()
                Task.detached(priority: .background) { DispatchPictures().removeOld() }
            },
            deactivate: {
                TmuxService.stopIfCreated()
                AgentSleeper.stopIfCreated()
                DispatchPictures().removeOld(now: .distantFuture)
            }
        ),
        FeatureExtension(
            id: .phone, name: String(localized: "Phone"),
            summary: String(localized: "Hear from your agents in Telegram, and answer them there."),
            symbol: "iphone", settings: .extension(.phone),
            activate: { PhoneStore.shared.start() },
            deactivate: { PhoneStore.stopIfCreated() }
        ),
        FeatureExtension(
            id: .spend, name: String(localized: "Spend"),
            summary: String(localized: "What your agents cost, by day and by model."),
            symbol: "chart.bar",
            activate: { startSpend() },
            deactivate: { stopSpend() }
        ),
        FeatureExtension(
            id: .agentTools, name: String(localized: "Agent tools"),
            summary: String(localized: "Let agents add reminders and show you a note."),
            symbol: "wrench.and.screwdriver", settings: .extension(.agentTools), settingsWhenOff: true
        ),
        FeatureExtension(
            id: .localServices, name: String(localized: "Local services"),
            summary: String(localized: "Lights for the dev servers you run."),
            symbol: "network", settings: .localServices,
            activate: { LocalServiceMonitor.shared.start() },
            deactivate: { LocalServiceMonitor.shared.stop() }
        ),
        FeatureExtension(
            id: .edgeGlow, name: String(localized: "Edge glow"),
            summary: String(localized: "A soft glow at the screen edge when an agent needs you."),
            symbol: "sparkles.rectangle.stack", settings: .extension(.edgeGlow)
        ),
        FeatureExtension(
            id: .voice, name: String(localized: "Voice typing"),
            summary: String(localized: "Hold right Option, speak, and your words are typed at the cursor."),
            symbol: "mic",
            isAvailable: { if #available(macOS 26, *) { true } else { false } },
            requirement: String(localized: "Needs macOS 26"),
            settings: .extension(.voice),
            activate: { VoiceStore.shared.start() },
            deactivate: { VoiceStore.stopIfCreated() }
        ),
    ]

    /// Hot keys an extension holds only while it needs them; the shortcut service's handler passes them on.
    static let escapeHotKeySignature: OSType = 0x4E545658

    /// Esc, or Return while spoken words wait for it.
    static func handleEscapeHotKey(id: UInt32 = 0) {
        if id >= VoiceEscapeKey.returnID { VoiceStore.confirmIfCreated() } else { VoiceStore.escapeIfCreated() }
    }

    /// Rewrite's one-shot Claude call, for another extension to use.
    static func askClaude(system: String, user: String) async throws -> String {
        try await ClaudeAskRunner.run(ClaudeAskRequest(systemPrompt: system, userMessage: user))
    }

    /// Runs after every change to an agent, so it must stay cheap.
    static func agentsChanged() { PhoneStore.syncIfCreated() }

    /// Types a message into an agent that sits at its input box, by Voice typing's careful route. Nil once it is there, or why it isn't.
    static func type(_ text: String, to agent: ProviderSessionKey) async -> String? {
        let current: @MainActor () -> VoiceAgentChoice = { VoiceAgents.live.check(key: agent) }
        switch current() {
        case .none(let why): return why
        case .agent(let target):
            let result = await VoiceSender.live.send(text, to: target) { if case .agent(let now) = current() { now } else { nil } }
            return switch result {
            case .sent: nil
            case .uncertain: String(localized: "Check \(target.name).")
            case .denied, .notAttempted: String(localized: "Can't send to \(target.name)")
            }
        }
    }

    /// The Shelf tab, so core views need not name the extension's types.
    static var shelfPage: some View { ShelfPage() }
    static var screensPage: some View { ClipsView() }
    static var hasNewScreens: Bool { ClipStore.shared.hasUnseen }

    /// The Tools tab: a card for each tool that is on, then one for each plugin.
    static var toolsPage: some View { ToolsPage() }
    static func pluginCards() -> [ToolCard] { PluginStore.shared.active.map { ToolCard(id: "plugin:" + $0.id, view: AnyView(PluginCard(plugin: $0, store: .shared))) } }
    static func pluginsOpened() { PluginStore.shared.opened() }
    /// The most vivid colour in a picture, never amber: that one means an agent needs you.
    static func vividColour(in picture: Data) -> (red: Double, green: Double, blue: Double)? {
        guard let pixels = ArtworkTint.pixels(from: picture, side: ArtworkTint.sampleSide) else { return nil }
        let tint = ArtworkTint.tintRGB(from: pixels)
        return (tint.r, tint.g, tint.b)
    }
    /// The sites that plugins that are on may read, for the Privacy page.
    static var pluginSites: [(plugin: String, site: String)] { PluginStore.shared.active.flatMap { plugin in plugin.receipt.agreed.sites.sorted().map { (plugin.file.name, $0) } } }
    static var pluginRows: some View { PluginRows() }
    static let pluginsOnKey = PluginStore.onKey
    static func startPlugins() { PluginStore.startIfUsed() }
    /// `lazynotch notify` and `lazynotch ask`, and the questions they leave on Fleet.
    static let scriptHelp = ScriptCommand.help
    nonisolated static func runScript(_ command: String, _ words: [String]) -> Int32 { ScriptCommand.run(command, words) }
    /// ⌘V on an agent's task: takes a copied picture or file, and leaves copied text to the field.
    static func pasteIntoTask() -> Bool { ExtensionID.dispatch.isOn() && DispatchStore.shared.pasteAttachments() }
    /// Dispatch's list of folders, for Rewrite's questions about one.
    static func folderList(pick: @escaping (URL?) -> Void) -> some View { FolderList(pick: pick) }
    static func costNotes(_ report: DailyCostReport, lastScan: Date?) -> some View { CostNotes(report: report, lastScan: lastScan) }
    @ViewBuilder static var scriptQuestions: some View {
        let questions = ScriptQuestionStore.shared.questions
        if ExtensionID.agentTools.isOn(), !questions.isEmpty {
            ScriptQuestionRows(questions: questions)
                .panelContentInset()
                .padding(.bottom, 8)
                .transition(.opacity)
        }
    }
    static func isScriptReadout(_ sessionId: String) -> Bool { sessionId.hasPrefix(ScriptQuestionStore.readoutPrefix) }
    /// Words beside the notch that come from the Tools page, a plugin's or a timer's.
    static func isToolReadout(_ sessionId: String) -> Bool { sessionId.hasPrefix(PluginStore.readoutPrefix) || sessionId.hasPrefix(ToolReadout.prefix) }

    /// Mascots are a part of the theme, not a switch of their own; the Theme page reaches them here.
    static var mascots: MascotSettings { .shared }
    static var mascotPart: some View { MascotPartView() }
    /// `theme` with the creature `provider`'s agents draw.
    static func themed(_ theme: ResolvedTheme, for provider: AgentProvider) -> ResolvedTheme {
        MascotSettings.shared.applied(to: theme, slot: MascotSlot(provider))
    }

    static func feature(_ id: ExtensionID) -> FeatureExtension? { all.first { $0.id == id } }

    /// The one switch: writes the key, then starts or stops what the extension owns. Switching to the
    /// state it is already in does nothing.
    static func set(_ id: ExtensionID, on: Bool, in defaults: UserDefaults = .standard, catalog: [FeatureExtension] = all) {
        let was = id.isOn(in: defaults)
        defaults.set(on, forKey: id.key)
        guard was != on, let feature = catalog.first(where: { $0.id == id }) else { return }
        if on { feature.activate() } else { feature.deactivate() }
    }

    /// Launch, and the end of first-run setup: start every extension that is on.
    static func activateEnabled(in defaults: UserDefaults = .standard, catalog: [FeatureExtension] = all) {
        for feature in catalog where feature.id.isOn(in: defaults) { feature.activate() }
    }

    private static func startSpend() {
        CostHistoryStore.shared.start()
        CostHistoryStore.sharedCodex.start()
        // Capture mode reads no one's logs: only the sample history the first two hold.
        guard !CaptureMode.isOn else { return }
        CostHistoryStore.sharedDevin.start()
        AntigravityUsageStore.shared.costStore.start()
        ClaudeCostStores.shared.sync(with: ClaudeAccountStore.shared.lazyNotchAccounts)
    }

    private static func stopSpend() {
        CostHistoryStore.shared.stop()
        CostHistoryStore.sharedCodex.stop()
        CostHistoryStore.sharedDevin.stop()
        AntigravityUsageStore.shared.stopCostHistory()
        ClaudeCostStores.shared.stopAll()
    }
}
