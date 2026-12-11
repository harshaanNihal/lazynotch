# Approved work: A11Y (11 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## NF-04 · P1 · Polish
- What: 26 buttons omit keyboard focus rings, and `PressableButtonStyle` focus indicator fails on Daylight band and `QuietTabs`
- Fix: Replace `.buttonStyle(.plain)` / `NoHighlightButtonStyle` / `RecoveryButtonStyle` with `PressableButtonStyle` (or a focus-aware style). In `PressableButtonStyle`, draw a rounded outline/ring (`strokeBorder` with `bandInk` when on the black band, `inkPrimary` or `aliveInk` on the panel) rather than a 2pt bottom bar so circular buttons, cards, and selected `QuietTabs` all show a distinct focus ring >= 3:1. - **Suggested command:** `/impeccable harden` 
- Source: `notchi/notchi/Theme/Motion.swift:48-50`, `notchi/notchi/Views/Components/QuietTabs.swift:82-85,94`, `notchi/notchi/Views/Components/PanelHeaderButton.swift:22,32`, `notchi/notchi/Views/ThemesSettingsView.swift:29`, `notchi/notchi/Views/UsageBarView.swift:318`, and 24 `.buttonStyle(.plain)` call sites (`UI/QuestionPromptView.swift:106,259,270,360,385,453`, `Views/Fleet/FlockStrip.swift:138,608`, `Views/SessionRowView.swift:82,95`, `Views/HookHealthRow.swift:42,89`, `Views/Fleet/SessionFeedView.swift:338`, `Views/UsageBarView.swift:196,297`, `Services/SignalStore.swift:91,102`, `Views/Components/GitBranchLabel.swift:45`, `Views/Components/GitPullRequestLabel.swift:26`, `Views/

## NF-06 · P1 · Polish
- What: Missing keyboard navigation paths for panel tabs and Settings (`Esc`, `Cmd+,`, `Left/Right`)
- Fix: Route `Esc` (when `showingPanelSettings` with non-empty `settingsPath`, or when `showingUsageDetail`) to `goBack()` before collapsing the panel; support `Cmd+[` for Back; intercept `Cmd+,` in `NotchPanel.performKeyEquivalent` to open Settings (or bind `Settings` scene / remove the empty one); scope `Cmd+1..9` clipboard history to `AskStore.shared.isPageVisible`; add `Left`/`Right` arrow handling in `QuietTabs` (or `Cmd+1..5` when not in Rewrite). - **Suggested command:** `/impeccable harden` 
- Source: `notchi/notchi/NotchPanel.swift:109-129,146-205`, `notchi/notchi/Views/PanelSettingsView.swift:84-145`, `notchi/notchi/Views/Components/QuietTabs.swift:66-100`, `notchi/notchi/Views/PanelPageTabs.swift:94-106`, `notchi/notchi/notchiApp.swift:23-25`

## NF-07 · P1 · Polish
- What: `Up`/`Down` arrow keys globally switch Fleet sessions even while Settings or aux pages are open
- Fix: Guard `.notchDeckMoveSelection` in `NotchContentView` (or `NotchPanel`) so `Up`/`Down` arrow session switching only runs when Fleet is active (`!showingPanelSettings && auxPage == nil && !showingUsageDetail && !SetupState.shared.isSetupShowing`). - **Suggested command:** `/impeccable harden` 
- Source: `notchi/notchi/NotchPanel.swift:115-129`, `notchi/notchi/NotchContentView.swift:616-633`

## NF-09 · P1 · Polish
- What: Opacity reductions drop text and focus borders below WCAG thresholds
- Fix: Use `TerminalColors.red` at full opacity in `UsageBarView.swift:313`, `TerminalColors.dimmedText` (which is already verified >= 4.5:1) instead of `baseColor.opacity(0.7)` in `FileChipText.swift:332`, >= 0.65 opacity (or `dimmedText`) for the unhovered trash icon, and full `NightPalette.ink` (or `aliveInk`) for chart focus borders. - **Suggested command:** `/impeccable colorize` 
- Source: `notchi/notchi/Views/UsageBarView.swift:313`, `notchi/notchi/UI/FileChipText.swift:332,339`, `notchi/notchi/Views/SessionRowView.swift:91`, `notchi/notchi/Views/Cost/CostDashboardView.swift:552`, `notchi/notchi/Views/Cost/AgentHoursView.swift:186`

## NF-15 · P1 · Polish
- What: Hard-coded hex / RGB color literals outside `notchi/notchi/Theme/`
- Fix: Move `EdgeGlowPreset` palette definitions (and `antigravityAccent`) into `Theme/` (e.g., `Theme/EdgeGlowPalette.swift` or `ThemePacks.swift`), and replace `UserPromptBubbleView.swift:226`'s `Color.black.opacity(0.18)` with `NightPalette.well.opacity(0.6)` (or `TerminalColors.subtleBackground`). - **Suggested command:** `/impeccable colorize`
- Source: `notchi/notchi/Views/EdgeGlow/EdgeGlowSettings.swift:70-88,111` (26 raw hex literals: `0xE9F7A1`, `0xD6F57C`, `0x8D9FFF`, `0x5CD6FF`, `0xBC82F3`, `0xF5B9EA`, `0xFF6778`, `0xC686FF`, `0x4ADE80`, `0x2DD4BF`, `0x22D3EE`, `0xA78BFA`, `0x2563EB`, `0x06B6D4`, `0x5EEAD4`, `0xA5DCFF`, `0x8FE6F5`, `0xF2FAFF`, `0xD8B8FF`, `0xF5B0EC`, `0xFF8FC8`, `0xF4F4F6`, `0x4F46E5`, `0x6D5BF5`, `0x8B5CF6`, `0x3730A3`, `0xFFFFF2`, `0xFFFFFF`) - `notchi/notchi/UI/TerminalColors.swift:17-22` (`Color(red: 0.310, green: 0.765, blue: 0.843)` and 2 chart shades) - `notchi/notchi/Views/ThemeColoursSection.swift:9-16` (38 preset hex strings) - `notchi/notchi/Views/ChartColoursSection.swift:69` (8 preset he

## NF-16 · P2 · Polish
- What: Additional pointer hit targets below the 24pt minimum
- Fix: Add `.frame(minWidth: 24 * panelScale, minHeight: 24 * panelScale)` or `.widenHitArea(h: 4, v: 5)` to each control above. - **Suggested command:** `/impeccable layout` 
- Source: `notchi/notchi/Services/SignalStore.swift:99` (`xmark` dismiss button: `20 x 20`; signal link button `line 90`: ~16pt height) - `notchi/notchi/Views/Components/ShortcutRecorderView.swift:29` (`arrow.counterclockwise` reset button: `20 x 20`) - `notchi/notchi/Views/HookHealthRow.swift:39,86` (`Reconnect` button: `minHeight: 22`; `Copy diagnostics` button: ~20pt height) - `notchi/notchi/Views/Fleet/SessionFeedView.swift:331-336` (`diffSummary` Finder button: ~15pt height) - `notchi/notchi/Views/Components/GitBranchLabel.swift:35-44` & `notchi/notchi/Views/Components/GitPullRequestLabel.swift:19-25` (~14pt height) - `notchi/notchi/Views/LocalServiceLightsView.swift:25-38` (ser

## NF-18 · P2 · Polish
- What: `GitBranchLabel` `.symbolEffect(.replace)` does not check Reduce Motion or `MotionStyle.still`
- Fix: Gate `.contentTransition` using `reduceMotion || ThemeStore.shared.resolved.motion == .still ? .identity : .symbolEffect(.replace)`. - **Suggested command:** `/impeccable animate` 
- Source: `notchi/notchi/Views/Components/GitBranchLabel.swift:36`

## NF-19 · P2 · Polish
- What: Missing hover affordances on interactive controls
- Fix: Add subtle `isHovered` tint (`TerminalColors.primaryText`) or `NightPalette.well` background hover states (matching `PanelTextActionHover.well` / `PanelHeaderButton`). - **Suggested command:** `/impeccable polish` 
- Source: `notchi/notchi/Views/Fleet/FlockStrip.swift:481-612`, `notchi/notchi/Views/AgentReplyField.swift:19-28`, `notchi/notchi/Views/LocalServiceLightsView.swift:25-39`, `notchi/notchi/Services/SignalStore.swift:89-103`, `notchi/notchi/UI/QuestionPromptView.swift:252-272`, `notchi/notchi/Views/Components/SoundPickerView.swift:138-177`, `notchi/notchi/Views/LocalServicesSettingsView.swift:177-194`, `notchi/notchi/Views/Cost/CostDashboardView.swift:137-169`, `notchi/notchi/Views/UsageDetailView.swift:542-560`

## NF-20 · P2 · Polish
- What: `WorkingIndicatorView` runs two `.autoconnect()` timers on main thread even under Reduce Motion / Still / paused
- Fix: Replace the two `.autoconnect()` `Timer.publish` publishers with `TimelineView(.animation(minimumInterval: 0.15, paused: reduceMotion || isAnimationPaused || state.task == .waiting))` (matching `ProcessingSpinner.swift:17`). - **Suggested command:** `/impeccable optimize` 
- Source: `notchi/notchi/UI/WorkingIndicatorView.swift:17-18,55-62`

## NF-26 · P3 · Polish
- What: Icon size modifiers inconsistently mix `.panelFont(size:)` and `.panelIcon(size:)` on `Image(systemName:)`
- Fix: Standardize all SF Symbol icons on `.panelIcon(size:weight:)`. - **Suggested command:** `/impeccable polish` 
- Source: `notchi/notchi/Views/Components/SoundPickerView.swift:95,142,168`, `notchi/notchi/Views/HookHealthRow.swift:80`, `notchi/notchi/Views/UsageBarView.swift:189,267,312`, `notchi/notchi/Views/SessionRowView.swift:89`, `notchi/notchi/Views/Components/ShortcutRecorderView.swift:27`, `notchi/notchi/Views/LocalServicesSettingsView.swift:185`, `notchi/notchi/Views/PanelSettingsView.swift:240,422`, `notchi/notchi/Views/SettingsRowViews.swift:216,361`, `notchi/notchi/Views/AssistantTextRowView.swift:81`, `notchi/notchi/UI/QuestionPromptView.swift:254,265,448`, `notchi/notchi/Services/SignalStore.swift:97`, `notchi/notchi/Views/Components/ScreenPickerRow.swift:78`

## NF-27 · P3 · Polish
- What: `FileChipText.sizedIconCache` is an unbounded static dictionary
- Fix: Cap or clear `sizedIconCache` when exceeding a small threshold (e.g., 64 entries), matching `CostReportMemo` / `fitCache`. - **Suggested command:** `/impeccable optimize` 
- Source: `notchi/notchi/UI/FileChipText.swift:356-365`

