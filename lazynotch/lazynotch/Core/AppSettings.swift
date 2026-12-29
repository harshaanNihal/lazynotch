import Foundation

/// How the Screens tab lays its captures out: one row each, or two thumbnails across.
enum ClipsLayout: String { case list, grid }

struct AppSettings {
    static let showSpriteWhenIdleKey = "showSpriteWhenIdle"
    static let showGitBranchAndPullRequestKey = "showGitBranchAndPullRequest"
    static let sleepRetirementKey = "sleepRetirement"
    static let expandOnHoverKey = "expandOnHover"
    static let panelToggleShortcutKey = "panelToggleShortcut"
    static let askShortcutKey = "askShortcut"
    static let nextBlockedShortcutKey = "nextBlockedShortcut"
    static let legacyEdgeFlashEnabledKey = "edgeFlashEnabled"
    static let edgeGlowEnabledKey = "edgeGlowEnabled"
    static let edgeGlowOnNeedsYouKey = "edgeGlowOnNeedsYou"
    static let edgeGlowOnFinishedKey = "edgeGlowOnFinished"
    static let edgeGlowOnFailedKey = "edgeGlowOnFailed"
    static let edgeGlowOnlyWhenMutedKey = "edgeGlowOnlyWhenMuted"
    /// Keeps the old colour-mode key: its "mood" and "spectrum" are presets now.
    static let edgeGlowPresetKey = "edgeGlowColorMode"
    static let edgeGlowAreasKey = "edgeGlowAreas"
    static let edgeGlowIntensityKey = "edgeGlowIntensity"
    static let edgeGlowThicknessKey = "edgeGlowThickness"
    static let edgeGlowDurationKey = "edgeGlowDuration"
    static let edgeGlowAllScreensKey = "edgeGlowAllScreens"
    static let keepAwakeWhileAgentsWorkKey = "keepAwakeWhileAgentsWork"
    static let holdSoundsDuringFocusKey = "holdSoundsDuringFocus"
    static let quietWhenTerminalFocusedKey = "quietWhenTerminalFocused"
    static let isHapticFeedbackEnabledKey = "isHapticFeedbackEnabled"
    static let liveEarsKey = "liveEars"
    /// Absent means "as the theme likes it", so it is never registered with a default.
    static let alertCardsKey = "alertCards"
    static let quietDuringCallsKey = "quietDuringCalls"
    static let notchLeftContentKey = "notchLeftContent"
    static let notchRightContentKey = "notchRightContent"
    static let usePillOnNotchlessScreensKey = "usePillOnNotchlessScreens"
    static let hideInFullscreenKey = "hideInFullscreen"
    static let hideDuringFullscreenVideoKey = "hideDuringFullscreenVideo"
    static let showMenuBarItemKey = "showMenuBarItem"
    static let showNowPlayingInNotchKey = "showNowPlayingInNotch"
    /// Off unless the user turns it on: it sends the playing track's title, artist and album to lrclib.net.
    static let showLyricsKey = "showMusicLyrics"
    static let showFocusInNotchKey = "showFocusInNotch"
    static let expandedPanelScaleKey = "expandedPanelScale"
    static let mainUsageBarPeriodKey = "mainUsageBarPeriod"
    static let ringProviderKey = "ringProvider"
    static let costRangeKey = "costRange"
    static let clipsLayoutKey = "clipsLayout"
    static let showDaySectionKey = "showDaySection"
    static let showMusicSectionKey = "showMusicSection"
    static let showRewriteSectionKey = "showRewriteSection"
    static let showDispatchSectionKey = "showDispatchSection"
    static let showClipsSectionKey = "showClipsSection"
    static let showHooklessAgentsKey = "showHooklessAgents"
    nonisolated static let readHooklessAgentActivityKey = "readHooklessAgentActivity"
    nonisolated static let agentToolsEnabledKey = "agentToolsEnabled"
    static let setupCompletedKey = "setupCompleted"
    static let themePackIdKey = "themePackId"
    static let themeOverridesKey = "themeOverrides"
    static let themeFollowsSystemKey = "themeFollowsSystem"
    static let themeTwinOverridesKey = "themeTwinOverrides"
    static let themeMixesKey = "themeMixes"
    /// Set once the themes in use were kept when most of them moved to the store.
    static let themesMovedKey = "themesMovedToStore"
    static let themeStoreURLKey = "themeStoreURL"
    static let panelSizeKey = "panelSize"
    static let chartPaletteKey = "chartPalette"
    static let chartPaletteCustomKey = "chartPaletteCustom"
    static let localServicesKey = "localServices"

    private static let notificationSoundKey = "notificationSound"
    private static let notificationSoundSelectionKey = "notificationSoundSelection"
    private static let finishedNotificationSoundSelectionKey = "finishedNotificationSoundSelection"
    private static let customNotificationSoundsKey = "customNotificationSounds"
    static let isMutedKey = "isMuted"
    private static let previousSoundKey = "previousNotificationSound"
    private static let previousSoundSelectionKey = "previousNotificationSoundSelection"
    static let isUsageEnabledKey = "isUsageEnabled"
    static let isCodexUsageEnabledKey = "isCodexUsageEnabled"
    nonisolated static let codexAddedHooksFeatureFlagKey = "codexAddedHooksFeatureFlag"
    private static let claudeExtraUsageObservationKey = "claudeExtraUsageObservation"
    private static let lastUsedAgentProviderKey = "lastUsedAgentProvider"
    nonisolated private static let agentHooksDisabledProvidersKey = "agentHooksDisabledProviders"
    /// Providers that start off (`connectsOnRequest`) keep the opposite list: the ones switched on.
    nonisolated private static let agentHooksConnectedProvidersKey = "agentHooksConnectedProviders"

    private static let priorInstallMarkerKeys: [String] = [
        LegacyCleanup.completedKey,
        isUsageEnabledKey,
        showSpriteWhenIdleKey,
        "islandBackground",
        "showGrassIsland",
        showGitBranchAndPullRequestKey,
        sleepRetirementKey,
        expandOnHoverKey,
        panelToggleShortcutKey,
        askShortcutKey,
        notchLeftContentKey,
        notchRightContentKey,
        expandedPanelScaleKey,
        mainUsageBarPeriodKey,
        showDaySectionKey,
        showMusicSectionKey,
        showRewriteSectionKey,
        showDispatchSectionKey,
        showClipsSectionKey,
        localServicesKey,
        notificationSoundKey,
        notificationSoundSelectionKey,
        finishedNotificationSoundSelectionKey,
        customNotificationSoundsKey,
        isMutedKey,
        claudeExtraUsageObservationKey,
        lastUsedAgentProviderKey,
        agentHooksDisabledProvidersKey,
        agentHooksConnectedProvidersKey,
        ClaudeAccountStore.accountsWithLazyNotchKey,
        ClaudeAccountStore.preferencesKey,
        ClaudeAccountStore.excludedAccountsKey,
    ]

    nonisolated static func areHooksEnabled(for provider: AgentProvider, in defaults: UserDefaults = .standard) -> Bool {
        if provider.capabilities.connectsOnRequest {
            return (defaults.stringArray(forKey: agentHooksConnectedProvidersKey) ?? []).contains(provider.rawValue)
        }
        let disabledProviders = defaults.stringArray(forKey: agentHooksDisabledProvidersKey) ?? []
        return !disabledProviders.contains(provider.rawValue)
    }

    nonisolated static func setHooksEnabled(_ enabled: Bool, for provider: AgentProvider, in defaults: UserDefaults = .standard) {
        if provider.capabilities.connectsOnRequest {
            var connected = Set(defaults.stringArray(forKey: agentHooksConnectedProvidersKey) ?? [])
            if enabled {
                connected.insert(provider.rawValue)
            } else {
                connected.remove(provider.rawValue)
            }
            defaults.set(connected.sorted(), forKey: agentHooksConnectedProvidersKey)
            return
        }
        var disabledProviders = Set(defaults.stringArray(forKey: agentHooksDisabledProvidersKey) ?? [])
        if enabled {
            disabledProviders.remove(provider.rawValue)
        } else {
            disabledProviders.insert(provider.rawValue)
        }
        defaults.set(disabledProviders.sorted(), forKey: agentHooksDisabledProvidersKey)
    }

    static var isUsageEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: isUsageEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: isUsageEnabledKey) }
    }

    /// Absent on fresh installs defaults to false; absent on upgrades with prior defaults keeps true.
    static func isCodexUsageEnabled(
        in defaults: UserDefaults,
        domainName: String? = Bundle.main.bundleIdentifier
    ) -> Bool {
        if defaults.object(forKey: isCodexUsageEnabledKey) != nil {
            return defaults.bool(forKey: isCodexUsageEnabledKey)
        }
        return hasPriorDefaults(in: defaults, domainName: domainName)
    }

    static var isCodexUsageEnabled: Bool {
        get { isCodexUsageEnabled(in: .standard) }
        set { UserDefaults.standard.set(newValue, forKey: isCodexUsageEnabledKey) }
    }

    static func hasPriorDefaults(
        in defaults: UserDefaults,
        domainName: String? = Bundle.main.bundleIdentifier
    ) -> Bool {
        guard let domainName, !domainName.isEmpty,
              let persisted = defaults.persistentDomain(forName: domainName) else {
            return false
        }
        return priorInstallMarkerKeys.contains { persisted[$0] != nil }
    }

    nonisolated static func codexAddedHooksFeatureFlag(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: codexAddedHooksFeatureFlagKey)
    }

    nonisolated static func setCodexAddedHooksFeatureFlag(_ added: Bool, in defaults: UserDefaults = .standard) {
        if added {
            defaults.set(true, forKey: codexAddedHooksFeatureFlagKey)
        } else {
            defaults.removeObject(forKey: codexAddedHooksFeatureFlagKey)
        }
    }

    static var notchLeftContent: NotchSlotContent {
        get { NotchSlotContent(rawValue: UserDefaults.standard.string(forKey: notchLeftContentKey) ?? "") ?? .latest }
        set {
            writeNotchSlot(
                newValue,
                previous: notchLeftContent,
                other: notchRightContent,
                key: notchLeftContentKey,
                otherKey: notchRightContentKey
            )
        }
    }

    static var notchRightContent: NotchSlotContent {
        get { NotchSlotContent.right(UserDefaults.standard.string(forKey: notchRightContentKey)) }
        set {
            writeNotchSlot(
                newValue,
                previous: notchRightContent,
                other: notchLeftContent,
                key: notchRightContentKey,
                otherKey: notchLeftContentKey
            )
        }
    }

    private static func writeNotchSlot(
        _ newValue: NotchSlotContent,
        previous: NotchSlotContent,
        other: NotchSlotContent,
        key: String,
        otherKey: String
    ) {
        UserDefaults.standard.set(newValue.rawValue, forKey: key)
        if NotchSlotContent.conflict(newValue, other) {
            let resolved: NotchSlotContent = other == newValue ? previous : .ring
            UserDefaults.standard.set(resolved.rawValue, forKey: otherKey)
        }
    }

    static var mainUsageBarPeriod: MainUsageBarPeriod {
        get { mainUsageBarPeriod(fromRaw: UserDefaults.standard.string(forKey: mainUsageBarPeriodKey)) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: mainUsageBarPeriodKey) }
    }

    static func mainUsageBarPeriod(fromRaw raw: String?) -> MainUsageBarPeriod {
        MainUsageBarPeriod(rawValue: raw ?? "") ?? .session
    }

    /// The one provider the closed-notch ring shows; nil is Automatic, the fullest limit of every provider.
    static var ringProvider: AgentProvider? {
        get { ringProvider(in: .standard) }
        set { setRingProvider(newValue, in: .standard) }
    }

    static func ringProvider(in defaults: UserDefaults) -> AgentProvider? {
        defaults.string(forKey: ringProviderKey).flatMap(AgentProvider.init(rawValue:))
    }

    /// Automatic is stored as no value at all.
    static func setRingProvider(_ provider: AgentProvider?, in defaults: UserDefaults) {
        defaults.set(provider?.rawValue, forKey: ringProviderKey)
    }

    static func clipsLayout(in defaults: UserDefaults = .standard) -> ClipsLayout {
        ClipsLayout(rawValue: defaults.string(forKey: clipsLayoutKey) ?? "") ?? .list
    }

    static func setClipsLayout(_ layout: ClipsLayout, in defaults: UserDefaults = .standard) {
        defaults.set(layout.rawValue, forKey: clipsLayoutKey)
    }

    static func costRange(in defaults: UserDefaults = .standard) -> CostRange {
        CostRange(kindRawValue: defaults.string(forKey: costRangeKey)) ?? .last30
    }

    static func setCostRange(_ range: CostRange, in defaults: UserDefaults = .standard) {
        defaults.set(range.kind.rawValue, forKey: costRangeKey)
    }

    static var costRange: CostRange {
        get { costRange(in: .standard) }
        set { setCostRange(newValue, in: .standard) }
    }

    static func expandedPanelScale(in defaults: UserDefaults) -> ExpandedPanelScale {
        ExpandedPanelScale(rawValue: defaults.string(forKey: expandedPanelScaleKey) ?? "") ?? .automatic
    }

    static var expandedPanelScale: ExpandedPanelScale {
        get { expandedPanelScale(in: .standard) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: expandedPanelScaleKey) }
    }

    static func registerDefaults(
        in defaults: UserDefaults = .standard,
        domainName: String? = Bundle.main.bundleIdentifier
    ) {
        // Materialize before registering volatile defaults so fresh installs aren't mistaken for upgrades.
        if defaults.object(forKey: isCodexUsageEnabledKey) == nil {
            defaults.set(hasPriorDefaults(in: defaults, domainName: domainName), forKey: isCodexUsageEnabledKey)
        }
        migrateEdgeFlash(in: defaults)
        // Extension keys are deliberately not registered: absent reads as off, and a registered value would pass for a
        // stored one wherever `object(forKey:)` tells a choice from a default (the migration, the edge-flash migration).
        defaults.register(defaults: [
            showSpriteWhenIdleKey: true,
            showGitBranchAndPullRequestKey: true,
            showHooklessAgentsKey: true,
            liveEarsKey: true,
            quietDuringCallsKey: true,
            readHooklessAgentActivityKey: false,
            usePillOnNotchlessScreensKey: false,
            hideInFullscreenKey: false,
            hideDuringFullscreenVideoKey: false,
            showMenuBarItemKey: false,
            showNowPlayingInNotchKey: true,
            showFocusInNotchKey: true,
            holdSoundsDuringFocusKey: true,
            quietWhenTerminalFocusedKey: true,
            isHapticFeedbackEnabledKey: true,
            quietWatchMinutesKey: QuietWatchDelay.five.rawValue,
        ])
    }

    /// The old muted-only edge flash becomes an edge glow for needs-you only that keeps its muted-only rule.
    static func migrateEdgeFlash(in defaults: UserDefaults) {
        guard defaults.object(forKey: legacyEdgeFlashEnabledKey) != nil else { return }
        if defaults.bool(forKey: legacyEdgeFlashEnabledKey), defaults.object(forKey: edgeGlowEnabledKey) == nil {
            defaults.set(true, forKey: edgeGlowEnabledKey)
            defaults.set(true, forKey: edgeGlowOnNeedsYouKey)
            defaults.set(false, forKey: edgeGlowOnFinishedKey)
            defaults.set(false, forKey: edgeGlowOnFailedKey)
            defaults.set(true, forKey: edgeGlowOnlyWhenMutedKey)
        }
        defaults.removeObject(forKey: legacyEdgeFlashEnabledKey)
    }

    static func usePillOnNotchlessScreens(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: usePillOnNotchlessScreensKey)
    }

    static var usePillOnNotchlessScreens: Bool {
        get { usePillOnNotchlessScreens(in: .standard) }
        set { UserDefaults.standard.set(newValue, forKey: usePillOnNotchlessScreensKey) }
    }

    /// Off also means gh is never asked, not only that the badge is hidden.
    nonisolated static func showsGitBranchAndPullRequest(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: showGitBranchAndPullRequestKey) as? Bool ?? true
    }

    static func showMenuBarItem(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: showMenuBarItemKey)
    }

    static func hideInFullscreen(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: hideInFullscreenKey)
    }

    static func hideDuringFullscreenVideo(in defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: hideDuringFullscreenVideoKey)
    }

    static var hideInFullscreen: Bool {
        get { hideInFullscreen(in: .standard) }
        set { UserDefaults.standard.set(newValue, forKey: hideInFullscreenKey) }
    }

    /// The user's own choice, else the shown theme's.
    static func alertCards(in defaults: UserDefaults = .standard, themeDrops: Bool? = nil) -> Bool {
        defaults.object(forKey: alertCardsKey) as? Bool ?? themeDrops ?? ThemeStore.shared.resolved.dropsAlertCards
    }

    static var liveEars: Bool {
        // Registered default is true; read through register so an explicit off stays off.
        UserDefaults.standard.bool(forKey: liveEarsKey)
    }

    /// On by default: a finished reply stays silent while a terminal is in front, on the guess that you're
    /// already looking at it. People with several sessions in one terminal's tabs turn it off to hear every one.
    static var quietWhenTerminalFocused: Bool {
        UserDefaults.standard.bool(forKey: quietWhenTerminalFocusedKey)
    }

    static var isHapticFeedbackEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: isHapticFeedbackEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: isHapticFeedbackEnabledKey) }
    }

    static var holdSoundsDuringFocus: Bool {
        UserDefaults.standard.bool(forKey: holdSoundsDuringFocusKey)
    }

    static func sleepRetirement(fromRaw raw: String?) -> SleepRetirement {
        SleepRetirement(rawValue: raw ?? "") ?? .fiveHours
    }

    static var sleepRetirement: SleepRetirement {
        get { sleepRetirement(fromRaw: UserDefaults.standard.string(forKey: sleepRetirementKey)) }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: sleepRetirementKey) }
    }

    nonisolated static func showNowPlayingInNotch(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: showNowPlayingInNotchKey) as? Bool ?? true
    }

    nonisolated static func showFocusInNotch(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: showFocusInNotchKey) as? Bool ?? true
    }

    static func showSpriteWhenIdle(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: showSpriteWhenIdleKey) as? Bool ?? true
    }

    nonisolated static func readHooklessAgentActivity(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: readHooklessAgentActivityKey)
    }

    /// The one "Agent tools" switch: the MCP handler and the socket signal path both read it through here.
    nonisolated static func agentToolsEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: agentToolsEnabledKey)
    }

    nonisolated static func showHooklessAgents(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: showHooklessAgentsKey) as? Bool ?? true
    }

    static var expandOnHover: Bool {
        get { UserDefaults.standard.bool(forKey: expandOnHoverKey) }
        set { UserDefaults.standard.set(newValue, forKey: expandOnHoverKey) }
    }

    /// Global shortcuts are unset until the user records one: an absent key means never saved, so nothing registers.
    static var panelToggleShortcut: GlobalShortcut? {
        get { shortcut(forKey: panelToggleShortcutKey) }
        set { setShortcut(newValue, forKey: panelToggleShortcutKey) }
    }

    static var askShortcut: GlobalShortcut? {
        get { shortcut(forKey: askShortcutKey) }
        set { setShortcut(newValue, forKey: askShortcutKey) }
    }

    static var nextBlockedShortcut: GlobalShortcut? {
        get { nextBlockedShortcut(in: .standard) }
        set { setNextBlockedShortcut(newValue, in: .standard) }
    }

    static func nextBlockedShortcut(in defaults: UserDefaults) -> GlobalShortcut? {
        shortcut(forKey: nextBlockedShortcutKey, in: defaults)
    }

    static func setNextBlockedShortcut(_ shortcut: GlobalShortcut?, in defaults: UserDefaults) {
        setShortcut(shortcut, forKey: nextBlockedShortcutKey, in: defaults)
    }

    static func shortcut(forKey key: String, in defaults: UserDefaults = .standard) -> GlobalShortcut? {
        guard let rawValue = defaults.string(forKey: key) else { return nil }
        return GlobalShortcut(rawValue: rawValue)
    }

    private static func setShortcut(_ shortcut: GlobalShortcut?, forKey key: String, in defaults: UserDefaults = .standard) {
        if let shortcut {
            defaults.set(shortcut.rawValue, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    static var lastUsedAgentProvider: AgentProvider {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: lastUsedAgentProviderKey),
                  let provider = AgentProvider(rawValue: rawValue) else {
                return .claude
            }
            return provider
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: lastUsedAgentProviderKey)
        }
    }

    /// The watched local URLs, in display order. Only valid http(s) entries survive a load.
    static var localServices: [LocalService] {
        get { (UserDefaults.standard.decoded([LocalService].self, forKey: localServicesKey) ?? []).filter { LocalService.isWatchable($0.url) } }
        set { UserDefaults.standard.setEncoded(newValue, forKey: localServicesKey) }
    }

    static var claudeExtraUsageObservation: ClaudeExtraUsageObservation? {
        get { UserDefaults.standard.decoded(ClaudeExtraUsageObservation.self, forKey: claudeExtraUsageObservationKey) }
        set { UserDefaults.standard.setEncoded(newValue, forKey: claudeExtraUsageObservationKey) }
    }

    static var notificationSoundSelection: NotificationSoundSelection {
        get {
            if let selection = UserDefaults.standard.decoded(NotificationSoundSelection.self, forKey: notificationSoundSelectionKey) {
                return selection
            }

            guard let rawValue = UserDefaults.standard.string(forKey: notificationSoundKey),
                  let sound = NotificationSound(rawValue: rawValue) else {
                return .defaultValue
            }
            return .system(sound)
        }
        set {
            UserDefaults.standard.setEncoded(newValue, forKey: notificationSoundSelectionKey)
            if case .system(let sound) = newValue {
                UserDefaults.standard.set(sound.rawValue, forKey: notificationSoundKey)
            }
            UserDefaults.standard.set(newValue == .system(.none), forKey: isMutedKey)
        }
    }

    /// Sound for a finished turn. Nil is "Same sound": the key is absent and the main selection plays.
    static var finishedNotificationSoundSelection: NotificationSoundSelection? {
        get { UserDefaults.standard.decoded(NotificationSoundSelection.self, forKey: finishedNotificationSoundSelectionKey) }
        set { UserDefaults.standard.setEncoded(newValue, forKey: finishedNotificationSoundSelectionKey) }
    }

    static var customNotificationSounds: [CustomNotificationSound] {
        get {
            let sounds = UserDefaults.standard.decoded([CustomNotificationSound].self, forKey: customNotificationSoundsKey) ?? []
            return sounds.sorted { $0.createdAt > $1.createdAt }
        }
        set {
            UserDefaults.standard.setEncoded(newValue.sorted { $0.createdAt > $1.createdAt }, forKey: customNotificationSoundsKey)
        }
    }

    static func importCustomNotificationSound(from sourceURL: URL) throws -> CustomNotificationSound {
        let directory = customNotificationSoundsDirectory()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let displayName = sourceURL.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let destinationFileName = uniqueCustomSoundFileName(for: sourceURL)
        let destinationURL = directory.appendingPathComponent(destinationFileName)

        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)

        let sound = CustomNotificationSound(
            id: UUID(),
            displayName: displayName.isEmpty ? sourceURL.lastPathComponent : displayName,
            fileName: destinationFileName,
            createdAt: Date()
        )
        customNotificationSounds = [sound] + customNotificationSounds
        return sound
    }

    static func customNotificationSoundURL(for sound: CustomNotificationSound) -> URL {
        customNotificationSoundsDirectory().appendingPathComponent(sound.fileName)
    }

    static func renameCustomNotificationSound(id: UUID, displayName: String) {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        customNotificationSounds = customNotificationSounds.map { sound in
            guard sound.id == id else { return sound }
            var renamed = sound
            renamed.displayName = trimmed
            return renamed
        }
    }

    static func deleteCustomNotificationSound(id: UUID) {
        if let sound = customNotificationSounds.first(where: { $0.id == id }) {
            let url = customNotificationSoundURL(for: sound)
            try? FileManager.default.removeItem(at: url)
        }

        customNotificationSounds = customNotificationSounds.filter { $0.id != id }
        notificationSoundSelection = notificationSoundSelection.fallbackIfDeletingCustomSound(id: id)
        if finishedNotificationSoundSelection == .custom(id) {
            finishedNotificationSoundSelection = nil
        }
        previousSoundSelection = previousSoundSelection?.fallbackIfDeletingCustomSound(id: id)
    }

    private static func customNotificationSoundsDirectory() -> URL {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport
            .appendingPathComponent("lazyNotch", isDirectory: true)
            .appendingPathComponent("Sounds", isDirectory: true)
    }

    private static func uniqueCustomSoundFileName(for sourceURL: URL) -> String {
        let fileExtension = sourceURL.pathExtension
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let safeBaseName = sanitizedFileName(baseName.isEmpty ? "sound" : baseName)
        let id = UUID().uuidString

        if fileExtension.isEmpty {
            return "\(safeBaseName)-\(id)"
        }
        return "\(safeBaseName)-\(id).\(fileExtension)"
    }

    private static func sanitizedFileName(_ name: String) -> String {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_ ."))
        let scalars = name.unicodeScalars.map { allowed.contains($0) ? Character($0) : "-" }
        let sanitized = String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
        return sanitized.isEmpty ? "sound" : sanitized
    }

    static var isMuted: Bool {
        get { UserDefaults.standard.bool(forKey: isMutedKey) }
        set { UserDefaults.standard.set(newValue, forKey: isMutedKey) }
    }

    static func toggleMute() {
        if isMuted {
            notificationSoundSelection = previousSoundSelection ?? previousSound.map(NotificationSoundSelection.system) ?? .defaultValue
            isMuted = false
        } else {
            previousSoundSelection = notificationSoundSelection
            if case .system(let sound) = notificationSoundSelection {
                previousSound = sound
            } else {
                previousSound = nil
            }
            notificationSoundSelection = .system(.none)
            isMuted = true
        }
    }

    private static var previousSoundSelection: NotificationSoundSelection? {
        get { UserDefaults.standard.decoded(NotificationSoundSelection.self, forKey: previousSoundSelectionKey) }
        set { UserDefaults.standard.setEncoded(newValue, forKey: previousSoundSelectionKey) }
    }

    private static var previousSound: NotificationSound? {
        get {
            guard let rawValue = UserDefaults.standard.string(forKey: previousSoundKey) else {
                return nil
            }
            return NotificationSound(rawValue: rawValue)
        }
        set {
            guard let newValue else {
                UserDefaults.standard.removeObject(forKey: previousSoundKey)
                return
            }
            UserDefaults.standard.set(newValue.rawValue, forKey: previousSoundKey)
        }
    }
}

extension UserDefaults {
    nonisolated func decoded<Value: Decodable>(_ type: Value.Type, forKey key: String) -> Value? {
        guard let data = data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    /// Removes the stored value when there is none to store or it can't be encoded.
    nonisolated func setEncoded<Value: Encodable>(_ value: Value?, forKey key: String) {
        if let value, let data = try? JSONEncoder().encode(value) {
            set(data, forKey: key)
        } else {
            removeObject(forKey: key)
        }
    }
}
