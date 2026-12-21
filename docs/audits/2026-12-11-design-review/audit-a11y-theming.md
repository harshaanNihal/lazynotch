# Notchfly macOS Technical Audit Report

**Target:** `lazynotch/lazynotch/` (Notchfly macOS SwiftUI + AppKit app)
**Audit Method:** `audit.native.md` adapted to macOS (24pt minimum pointer hit targets, keyboard navigation, VoiceOver on macOS, WCAG 2.1 contrast across all 6 theme packs)
**Date:** 2026-12-11
**Scope:** Read-only source audit (no repository files modified)

---

## Audit Health Score

| # | Dimension | Score | Key Finding |
|---|-----------|-------|-------------|
| 1 | Accessibility | 2 / 4 | 26 buttons omit focus rings (`.plain` / `NoHighlightButtonStyle`); VoiceOver traverses `ExpandedPanelView` before top header buttons; 12+ hit targets < 24pt; zero Dynamic Type scaling. |
| 2 | Performance | 3 / 4 | Launch probes, git root checks, and log decoding run off main thread; minor main-runloop timer wakeups in `WorkingIndicatorView` while Reduce Motion is active. |
| 3 | Appearance & Theming | 2 / 4 | Daylight `onBubble` (`1.12:1`) and `bubbleLink` (`1.15:1`) are nearly invisible on `ground`; Daylight `ClaudeAccountBadge` (`2.41–2.87:1`) and provider dots (`1.38–2.77:1`) fail contrast; `ThemeOverrides` can break One Amber Rule and contrast. |
| 4 | Platform Conformance | 2 / 4 | `lazyNotchApp.swift` declares `Settings { EmptyView() }`; no `Cmd+,` or Settings `Esc`/Back shortcut; `Up`/`Down` arrow keys leak into Fleet session selection inside Settings; 3 custom SVG UI icons drift from SF Symbols. |
| 5 | Adaptivity | 2 / 4 | Supports notched/notchless screens, multi-display, and a binary `1.0x`/`1.25x` panel scale, but relies on fixed `450pt` layout and fixed `8–20pt` font sizes without Dynamic Type. |
| **Total** | | **11 / 20** | **Acceptable (significant work needed)** |

**Rating bands:** 18–20 Excellent · 14–17 Good · 10–13 Acceptable · 6–9 Poor · 0–5 Critical

---

## Platform Conformance Verdict

**CONDITIONAL FAIL (reads as a bespoke hybrid rather than a fully conformant macOS citizen).**

Notchfly gets the hard macOS AppKit mechanics right—a non-activating `NSPanel` anchored to the hardware notch, `NSAppearance` tracking (`.aqua` / `.darkAqua`), `NSWorkspace` Reduce Motion and Increase Contrast observers, QuickLook `QLPreviewPanel` integration, and `AXChartDescriptorRepresentable` on charts. However, across its SwiftUI chrome it breaks core macOS platform conventions:

1. **Broken `Settings` scene:** `lazyNotchApp.swift:23-25` declares `Settings { EmptyView() }`, while `NotchPanel` has no `Cmd+,` handler; triggering macOS Settings produces an empty window.
2. **Missing keyboard navigation & focus rings:** 24 buttons use `.buttonStyle(.plain)` (plus `NoHighlightButtonStyle` on Theme cards and `RecoveryButtonStyle` on usage recovery), stripping macOS focus rings entirely. `PressableButtonStyle` (`Theme/Motion.swift:48-50`) uses a 2pt bottom underline that disappears on Daylight's black band (`1.22:1` contrast) and collides with `QuietTabs`'s own 2pt selection underline.
3. **Broken keyboard hierarchy in Settings & Tabs:** `QuietTabs` has no arrow-key or `Cmd+1..5` navigation; `Esc` collapses the entire panel instead of popping Settings subscreens (`settingsPath`); `Up`/`Down` arrow keys globally switch Fleet sessions even while Settings, Day, Music, or Screens is open.
4. **Inconsistent SF Symbols & hover feedback:** Three UI icons (`ProvidersBot`, `GitBranch`, `GitPullRequest`) use custom SVG assets instead of SF Symbols (even though `SettingsAppearanceView.swift:37` uses `arrow.triangle.branch`), and interactive controls such as `FlockStrip` creatures, `DayStripView` capsules, `LocalServiceLightsView` pills, and `SignalPills` lack hover states.

---

## Executive Summary

- **Audit Health Score:** **11 / 20** (Acceptable)
- **Total Issues Found:** **28** (**2 P0 Blocking**, **13 P1 Major**, **9 P2 Minor**, **4 P3 Polish**)

### Top 5 Critical Issues
1. **[NF-01 / P0]** Daylight user prompt inline code, file chips, and links render at **1.12:1** (`onBubble` `#ffffff` on `#eef2f9`) and **1.15:1** (`bubbleLink` `#9bf0ff` on `#eef2f9`) in `UserPromptBubbleView` / `FileChipText`.
2. **[NF-02 / P0]** Collapsed ear buttons (`opacity(0)` when expanded) remain in the accessibility tree, and VoiceOver traverses all panel content before reaching the top header bar (`Back`, `Pin`, `Settings`, `Close`), with no keyboard back path in Settings subscreens.
3. **[NF-03 / P1]** `ThemeOverrides` (`Theme/ThemeColours.swift`, `Theme/ThemePacks.swift`) only warns (never blocks) on amber collisions, fails to check text/surface roles against amber, applies `isLight` from `pack.colorScheme` instead of overridden `ground` luminance, and overwrites Daylight's `bandInk` with dark ink (`1.22:1` on `#000000`).
4. **[NF-04 / P1]** 26 interactive buttons use `.buttonStyle(.plain)` / `NoHighlightButtonStyle` / `RecoveryButtonStyle` with zero keyboard focus indicator, and `PressableButtonStyle` draws a `1.22:1` dark focus bar on Daylight's black notch band and collides with `QuietTabs`'s selection underline.
5. **[NF-05 / P1]** `Daylight` `ClaudeAccountBadge` (`#d97857` / `#007aff` on tinted light ground) and `HeartbeatDot` (`devinTone` `1.38:1`, `antigravityAccent` `1.85:1`, `claudeTone` `2.77:1`) fail WCAG contrast, alongside `< 4.5:1` `well` contrast for `codexTone` (all 6 packs) and `planMode` (4 packs).

### Recommended Next Steps
1. Fix Daylight `UserPromptBubbleView` / `FileChipText` ink roles (`NF-01`), `ClaudeAccountBadge` / `HeartbeatDot` / `well` contrast (`NF-05`, `NF-08`, `NF-09`).
2. Fix VoiceOver traversal order (`accessibilitySortPriority`), hide collapsed ear buttons when expanded (`NF-02`), and route `Esc` / `Cmd+[` / `Up`/`Down` properly in `NotchPanel` (`NF-06`, `NF-07`).
3. Replace `.buttonStyle(.plain)` across interactive controls with an accessible focus-ring style (`NF-04`) and enforce >= 24pt hit targets (`NF-14`, `NF-16`, `NF-17`).
4. Harden `ThemeOverrides` (`NF-03`) to guard against One Amber Rule violations and cross-light/dark contrast collapse.

---

## Detailed Findings by Severity

### P0 — Blocking

#### [NF-01] Daylight prompt quotes render white code/chips (1.12:1) and cyan links (1.15:1) on light ground
- **Location:** `lazynotch/lazynotch/UI/FileChipText.swift:8-13,349-354`, `lazynotch/lazynotch/UI/UserPromptBubbleView.swift:79-85,137-145`, `lazynotch/lazynotch/Theme/ThemePacks.swift:216,249`
- **Category:** Appearance & Theming / Accessibility
- **Impact:** In the Daylight theme pack, `UserPromptBubbleView` sits directly on `ground` (`#eef2f9`, no blue bubble fill), yet passes `surface: .userBubble` to `FileChipText.render`. `ChipSurface.userBubble.chipForeground` resolves to `palette.onBubble` (`#ffffff`, pure white), giving **1.12:1** contrast for every inline code span and filename chip. Links use `.tint(TerminalColors.bubbleLink)` (`#9bf0ff`), giving **1.15:1** contrast. Inline code, file chips, and links inside user prompts are effectively invisible in Daylight.
- **Guideline:** WCAG 2.1 SC 1.4.3 (Contrast Minimum: >= 4.5:1 for normal text); Design Contract (`DESIGN.md` Theme contract: >= 4.5:1).
- **Fix:** Use `ChipSurface.panel` (or resolve `chipForeground` to `palette.inkPrimary`) in `UserPromptBubbleView.swift:140`, and set Daylight's `bubbleLink` (or `UserPromptBubbleView`'s `.tint`) to a dark link ink (e.g., `palette.aliveInk` or darkened `#0052b3` >= 4.5:1 on both `ground` and `well`).
- **Suggested command:** `/impeccable colorize`

#### [NF-02] VoiceOver traverses panel body before header controls and reads hidden collapsed ear buttons
- **Location:** `lazynotch/lazynotch/NotchContentView.swift:722-800,998-1006,1054,1119`
- **Category:** Accessibility
- **Impact:** In `NotchContentView.notchLayout` (`ZStack`), `headerRow` + `ExpandedPanelView` appear before the overlay `HStack` containing `Back` / `Mute`, `Pin`, `Settings`, and `Close`. With zero `.accessibilitySortPriority` modifiers anywhere in the codebase, VoiceOver visits the entire expanded body (and Settings screen) before reaching `Back` or `Close`. Compounding this, `slotContentView` (`NotchContentView.swift:998-1006`) and `ringSlot` (`1052-1065`) stay mounted at `.opacity(isExpanded ? 0 : 1)` without `.accessibilityHidden(isExpanded)`, leaving phantom collapsed-notch buttons active in the VoiceOver tree while expanded.
- **Guideline:** macOS Accessibility HIG (Logical VoiceOver navigation order; hide non-visible elements from accessibility tree).
- **Fix:** Add `.accessibilityHidden(isExpanded)` to `headerRow` (or `slotContentView` / `ringSlot`), and apply `.accessibilitySortPriority(1)` to the expanded header button bar (`NotchContentView.swift:766-797`) or restructure the `VStack` so the header controls precede `ExpandedPanelView` in tree order.
- **Suggested command:** `/impeccable harden`

---

### P1 — Major

#### [NF-03] `ThemeOverrides` can break the One Amber Rule and collapse contrast via unblocked overrides
- **Location:** `lazynotch/lazynotch/Theme/ThemeColours.swift:73-99,112-155`, `lazynotch/lazynotch/Theme/ThemePacks.swift:47-55`, `lazynotch/lazynotch/Theme/ThemeTypes.swift:119-129`, `lazynotch/lazynotch/Views/ThemeColoursSection.swift:10,124-133`
- **Category:** Appearance & Theming
- **Impact:** Multiple gaps in `ThemeOverrides` allow invalid theme states:
  1. **One Amber Rule is warn-only and incomplete:** `ThemePalette.warnings` (`ThemeColours.swift:101,128-155`) never blocks overrides; users can pick `#ffb454` (or near-amber) in `ColorPicker` (`ThemeColoursSection.swift:124`) for `alive`, `resting`, `asleep`, `failed`, or text roles. Moreover, `warnings()` only checks `other.isStatus` (`150`), ignoring `textPrimary`, `textSecondary`, `textDim`, `promptBubble`, `ground`, and `well`, and ignores `hueClashDegrees = 25.0` at saturation `< 0.15` (`118`). `ThemeColoursSection.swift:10` also offers `#ffd866` and `#ff9f43` in `needsYou` presets, which clash/blur against Neo Mirai's persimmon or yellow accents.
  2. **`isLight` checks `pack.colorScheme` instead of overridden `ground`:** `applyColourOverrides` (`ThemeColours.swift:76,83`) uses `colorScheme == .light`. Overriding `ground` to `#ffffff` on Night (`colorScheme == nil`) skips `darkened(...)`, leaving `aliveInk`, `needsYouInk`, `fault`, and `AccentChoice` overrides at ~1.1–1.8:1. Overriding `ground` to `#0a0d1a` on Daylight (`colorScheme == .light`) keeps `isLight == true`, driving `darkened(...)` toward `#000000` on black.
  3. **Daylight `textPrimary` / `textSecondary` overrides break `#000000` black band:** `applyColourOverrides` (`ThemeColours.swift:90-91`) copies `textPrimary` -> `bandInk` and `textSecondary` -> `bandInkSecondary`. Selecting even the recommended Daylight preset `#121a30` (`ThemeColoursSection.swift:13`) drops closed-notch band text to **1.22:1** on `#000000`.
  4. **Darkening targets `ground` instead of `well`, and `warnings()` skips `aliveInk`/`needsYouInk`/`fault`:** `ink(_ c:)` (`ThemeColours.swift:83`) checks contrast against `ground` only (failing on Daylight `well`), and `role.isText` (`27`) omits `alive`, `needsYou`, `failed`, `promptBubbleInk`, and `panelTop`.
  5. **Accent + Ground order bug:** `ResolvedTheme.resolve` (`ThemePacks.swift:49-54`) resolves `overrides.accent` against `pack.palette.well` before `applyColourOverrides` replaces `ground`/`well`.
- **Guideline:** `DESIGN.md` (The One Amber Rule; Theme contract >= 4.5:1 text / >= 3:1 shapes); WCAG 2.1 SC 1.4.3.
- **Fix:** Derive `isLight` from `ChartPalette.isLight(self)` *after* applying `ground`/`well` overrides; resolve `overrides.accent` after `ground`/`well` against `min(contrast(ground), contrast(well))`; decouple `bandInk`/`bandInkSecondary` on light `ground` (ensure light ink on `#000000`); enforce or auto-clamp hue distance from `needsYou` for non-`needsYou` status/text roles rather than only warning; expand `warnings()` to check `aliveInk`, `needsYouInk`, `fault`, `promptBubbleInk`, and `well`.
- **Suggested command:** `/impeccable colorize`

#### [NF-04] 26 buttons omit keyboard focus rings, and `PressableButtonStyle` focus indicator fails on Daylight band and `QuietTabs`
- **Location:** `lazynotch/lazynotch/Theme/Motion.swift:48-50`, `lazynotch/lazynotch/Views/Components/QuietTabs.swift:82-85,94`, `lazynotch/lazynotch/Views/Components/PanelHeaderButton.swift:22,32`, `lazynotch/lazynotch/Views/ThemesSettingsView.swift:29`, `lazynotch/lazynotch/Views/UsageBarView.swift:318`, and 24 `.buttonStyle(.plain)` call sites (`UI/QuestionPromptView.swift:106,259,270,360,385,453`, `Views/Fleet/FlockStrip.swift:138,608`, `Views/SessionRowView.swift:82,95`, `Views/HookHealthRow.swift:42,89`, `Views/Fleet/SessionFeedView.swift:338`, `Views/UsageBarView.swift:196,297`, `Services/SignalStore.swift:91,102`, `Views/Components/GitBranchLabel.swift:45`, `Views/Components/GitPullRequestLabel.swift:26`, `Views/LocalServiceLightsView.swift:36`, `Planner/DayStripView.swift:147`, `Views/SetupView.swift:234`, `Views/DispatchView.swift:122`, `Clips/ClipsView.swift:274`)
- **Category:** Accessibility / Platform Conformance
- **Impact:**
  1. 24 buttons use `.buttonStyle(.plain)` plus `ThemesSettingsView.swift:29` (`NoHighlightButtonStyle`) and `UsageBarView.swift:318` (`RecoveryButtonStyle`), suppressing macOS focus rings completely—keyboard users tabbing through Flock creatures, permission choices, theme cards, session rows, or diagnostics have zero visual indication of focus.
  2. `PressableButtonStyle` (`Theme/Motion.swift:49`) uses `TerminalColors.primaryText` (`#121a30` on Daylight) as a 2pt bottom rectangle. On `PanelHeaderButton` (`#000000` black band), its contrast in Daylight is **1.22:1** (invisible) and clips across a circular shape.
  3. On `QuietTab` (`QuietTabs.swift:82-85`), the selected tab already renders a 2pt `NightPalette.ink` (`primaryText`) bottom rectangle—identical to `PressableButtonStyle`'s focus indicator—making focus on the active tab invisible.
- **Guideline:** macOS Accessibility HIG (Full Keyboard Access & visible focus rings); WCAG 2.1 SC 2.4.7 (Focus Visible) & SC 1.4.11 (Non-text Contrast >= 3:1).
- **Fix:** Replace `.buttonStyle(.plain)` / `NoHighlightButtonStyle` / `RecoveryButtonStyle` with `PressableButtonStyle` (or a focus-aware style). In `PressableButtonStyle`, draw a rounded outline/ring (`strokeBorder` with `bandInk` when on the black band, `inkPrimary` or `aliveInk` on the panel) rather than a 2pt bottom bar so circular buttons, cards, and selected `QuietTabs` all show a distinct focus ring >= 3:1.
- **Suggested command:** `/impeccable harden`

#### [NF-05] Daylight `ClaudeAccountBadge` and `HeartbeatDot` provider tones fail WCAG contrast (`< 3:1`)
- **Location:** `lazynotch/lazynotch/Views/SessionRowView.swift:140-146`, `lazynotch/lazynotch/Models/ClaudeAccount.swift:6-15`, `lazynotch/lazynotch/Views/PanelSettingsView.swift:317,339,390`, `lazynotch/lazynotch/Theme/ThemePacks.swift:231-239`, `lazynotch/lazynotch/UI/TerminalColors.swift:17`
- **Category:** Appearance & Theming / Accessibility
- **Impact:** Daylight reuses Night's bright provider tones (`claudeTone` `#d97857`, `codexTone` `#666ff1`, `devinTone` `#f5cc42`, `antigravityAccent` `#4fc3d7`) directly without darkening:
  - In `SessionRowView.ClaudeAccountBadge` (`10pt` text on `color.opacity(0.18)` over Daylight `ground`/`well`), `claudeOrange` (`#d97857`) measures **2.77:1** on `ground` / **2.41:1** on `well` (even lower over the 18% tint), and `iMessageBlue` (`#007aff`) measures **3.58:1** on `ground` / **3.12:1** on `well` / **2.87:1** over its 18% tinted ground.
  - In `PanelSettingsView.hooksProviderList`, `HeartbeatDot` (`8pt` indicator) on Daylight measures **2.77:1** (Claude), **1.38:1** (Devin), and **1.85:1** (Antigravity) against `ground` (`#eef2f9`) — all below WCAG 1.4.11's 3:1 graphical-object minimum.
- **Guideline:** WCAG 2.1 SC 1.4.3 (>= 4.5:1 text) & SC 1.4.11 (>= 3:1 UI graphics); `DESIGN.md` Theme contract.
- **Fix:** Darken `ClaudeAccountBadge` text using `ThemePalette.darkened(..., against: palette.well, targetContrast: 4.6)` when `ChartPalette.isLight(palette)` is true (matching `UsageDetailView.readableDotColor`), and use `ChartPalette.current.tone(for:)` or a darkened `3:1`-safe dot tone for `HeartbeatDot` on light packs.
- **Suggested command:** `/impeccable colorize`

#### [NF-06] Missing keyboard navigation paths for panel tabs and Settings (`Esc`, `Cmd+,`, `Left/Right`)
- **Location:** `lazynotch/lazynotch/NotchPanel.swift:109-129,146-205`, `lazynotch/lazynotch/Views/PanelSettingsView.swift:84-145`, `lazynotch/lazynotch/Views/Components/QuietTabs.swift:66-100`, `lazynotch/lazynotch/Views/PanelPageTabs.swift:94-106`, `lazynotch/lazynotch/lazyNotchApp.swift:23-25`
- **Category:** Accessibility / Platform Conformance
- **Impact:**
  1. Pressing `Esc` in Settings or Usage Detail (`NotchPanel.swift:109-112`) collapses the entire panel instead of popping `settingsPath` back to the main Settings screen or exiting Settings. There is no keyboard shortcut (`Cmd+[` / `Esc`) to go back from pushed Settings subscreens.
  2. `lazyNotchApp.swift:23-25` defines `Settings { EmptyView() }`, and `NotchPanel.swift` does not handle `Cmd+,`, so triggering system Settings opens an empty window rather than `PanelSettingsView`.
  3. `PanelPageTabs` / `QuietTabs` lack `Cmd+1..5` or `Left`/`Right` arrow tab switching (`Cmd+1..9` is unconditionally bound globally in `NotchPanel.swift:147-151` to `AskStore.loadHistoryEntry` whenever `isKeyWindow`, even outside Rewrite).
  4. Hover-opened panels (`expandOnHover`) do not take key window focus under default `KeyboardFocusMode.whenIOpenIt` (`NotchContentView.swift:1177-1182`), blocking keyboard operation when opened via hover.
- **Guideline:** macOS HIG (Keyboard shortcuts: `Cmd+,` for Settings, `Esc` pops modal/subview or cancels, `Left`/`Right` for tab bars).
- **Fix:** Route `Esc` (when `showingPanelSettings` with non-empty `settingsPath`, or when `showingUsageDetail`) to `goBack()` before collapsing the panel; support `Cmd+[` for Back; intercept `Cmd+,` in `NotchPanel.performKeyEquivalent` to open Settings (or bind `Settings` scene / remove the empty one); scope `Cmd+1..9` clipboard history to `AskStore.shared.isPageVisible`; add `Left`/`Right` arrow handling in `QuietTabs` (or `Cmd+1..5` when not in Rewrite).
- **Suggested command:** `/impeccable harden`

#### [NF-07] `Up`/`Down` arrow keys globally switch Fleet sessions even while Settings or aux pages are open
- **Location:** `lazynotch/lazynotch/NotchPanel.swift:115-129`, `lazynotch/lazynotch/NotchContentView.swift:616-633`
- **Category:** Platform Conformance / Accessibility
- **Impact:** `NotchPanel.keyDown` posts `.notchDeckMoveSelection` on `UpArrow` / `DownArrow` whenever `isExpanded && isKeyWindow` and not editing a text field (`canHandlePanelShortcut`). In `NotchContentView.swift:616-633`, receiving `.notchDeckMoveSelection` sets `auxPage = nil`, `showingUsageDetail = false`, mutates `sessionStore.selectedSessionId`, sets `showingSessionActivity = true`, and fires a haptic—even if `showingPanelSettings` is true or the user is on Day, Music, or Screens! Inside Settings, pressing `DownArrow` silently changes the selected session behind Settings and plays a haptic; on Day/Music/Screens, it kicks the user back to Fleet.
- **Guideline:** macOS HIG (Predictable focus-scoped keyboard behavior).
- **Fix:** Guard `.notchDeckMoveSelection` in `NotchContentView` (or `NotchPanel`) so `Up`/`Down` arrow session switching only runs when Fleet is active (`!showingPanelSettings && auxPage == nil && !showingUsageDetail && !SetupState.shared.isSetupShowing`).
- **Suggested command:** `/impeccable harden`

#### [NF-08] Complete WCAG contrast audit of all 6 theme packs (`ThemePacks.swift`) flags `codexTone`, `planMode`, and Daylight roles under 4.5:1
- **Location:** `lazynotch/lazynotch/Theme/ThemePacks.swift:78-621`
- **Category:** Appearance & Theming / Accessibility
- **Impact:** Computing exact WCAG 2.1 sRGB contrast ratios for every color role in all 6 packs against `ground`, `well`, `panelTop` (softened), `bandBlack`, and `promptBubbleFill` reveals:

| Pack | Role (Hex) | `ground` | `well` | Other Surface | Notes / Usage |
|---|---|---|---|---|---|
| **Night** | `inkDim` (`#6d7499`) | **4.25:1** | **3.67:1** | `panelTop`: **4.02:1** | Decoration-only per `DESIGN.md`, but used on `PageDots` (`FlockStrip.swift:125`), disabled Send (`AgentReplyField.swift:22`), status lights (`HookHealthRow.swift:55`). |
| **Night** | `codexTone` (`#666ff1`) | 4.70:1 | **4.07:1** | `panelTop`: **4.46:1** | Fails 4.5:1 on `well` and softened `panelTop`. |
| **Daylight** | `onBubble` (`#ffffff`) | **1.12:1** | **1.28:1** | `promptBubbleFill`: 5.80:1 | Used on `ground` via `FileChipText` (`NF-01`) — critical failure. |
| **Daylight** | `bubbleLink` (`#9bf0ff`) | **1.15:1** | **1.32:1** | `promptBubbleFill`: 4.50:1 | Used on `ground` via `UserPromptBubbleView` (`NF-01`) — critical failure. |
| **Daylight** | `inkDim` (`#5f6988`) | 4.84:1 | **4.22:1** | — | Fails 4.5:1 on `well`. |
| **Daylight** | `planMode` (`#1f7a70`) | 4.57:1 | **3.98:1** | — | Used as `11pt` text in `ModeBadgeView`; fails 4.5:1 on `well`. |
| **Daylight** | `gitBranch` (`#1f738f`) | 4.80:1 | **4.18:1** | — | Used as `11pt` text in `GitBranchLabel`; fails 4.5:1 on `well`. |
| **Daylight** | `pullRequest` (`#1a7a54`) | 4.71:1 | **4.10:1** | — | Used as `11pt` text in `GitPullRequestLabel`; fails 4.5:1 on `well`. |
| **Daylight** | `green` (`#267838`) | 4.90:1 | **4.26:1** | — | Used as `10pt` text in `diffPeek` (mitigated by using `ground` in `QuestionPromptView.swift:310`). |
| **Daylight** | `chipBlue` (`#2e61c7`) | 5.13:1 | **4.47:1** | — | File icon tint; marginal `< 4.5:1` on `well`. |
| **Daylight** | `chipScript` (`#577514`) | 4.71:1 | **4.10:1** | — | File icon tint; `< 4.5:1` on `well`. |
| **Daylight** | `chipGreen` (`#267838`) | 4.90:1 | **4.26:1** | — | File icon tint; `< 4.5:1` on `well`. |
| **Daylight** | `chipCyan` (`#1a7385`) | 4.90:1 | **4.26:1** | — | File icon tint; `< 4.5:1` on `well`. |
| **Daylight** | `claudeTone` (`#d97857`) | **2.77:1** | **2.41:1** | — | Fails 3:1! Used in `HeartbeatDot` & `ClaudeAccountBadge` (`NF-05`). |
| **Daylight** | `codexTone` (`#666ff1`) | **3.66:1** | **3.19:1** | — | Fails 4.5:1 on both `ground` and `well`. |
| **Daylight** | `devinTone` (`#f5cc42`) | **1.38:1** | **1.20:1** | — | Fails 3:1! Used in `HeartbeatDot` (`NF-05`). |
| **Daylight** | `antigravity` (`#4fc3d7`) | **1.85:1** | **1.61:1** | — | Fails 3:1! Used in `HeartbeatDot` (`NF-05`). |
| **Minimal Mono** | `inkDim` (`#6e6e6e`) | **3.74:1** | **3.16:1** | — | Decoration-only, `< 4.5:1`. |
| **Minimal Mono** | `bandSlate` (`#6e6e6e`) | — | — | `bandBlack`: **4.12:1** | Passes 3:1 for graphics (`RollCallDots`), `< 4.5:1`. |
| **Minimal Mono** | `codexTone` (`#666ff1`) | 4.63:1 | **3.92:1** | — | Fails 4.5:1 on `well`. |
| **Neo Mirai** | `inkDim` (`#7a7467`) | **3.56:1** | **3.08:1** | — | Decoration-only, `< 4.5:1`. |
| **Neo Mirai** | `planMode` (`#48968c`) | 4.74:1 | **4.10:1** | — | Copied from Night; fails 4.5:1 on `well`. |
| **Neo Mirai** | `codexTone` (`#666ff1`) | **4.02:1** | **3.48:1** | — | Fails 4.5:1 on both `ground` and `well`. |
| **Lab** | `inkDim` (`#7a7266`) | **3.88:1** | **3.17:1** | — | Decoration-only, `< 4.5:1`. |
| **Lab** | `bandSlate` (`#7a7266`) | — | — | `bandBlack`: **4.43:1** | Passes 3:1 for graphics, `< 4.5:1`. |
| **Lab** | `planMode` (`#48968c`) | 5.27:1 | **4.31:1** | — | Copied from Night; fails 4.5:1 on `well`. |
| **Lab** | `codexTone` (`#666ff1`) | **4.47:1** | **3.66:1** | — | Fails 4.5:1 on both `ground` and `well`. |
| **Fern** | `inkDim` (`#7d8b74`) | 4.84:1 | **4.15:1** | — | Decoration-only on `well`. |
| **Fern** | `planMode` (`#48968c`) | 5.01:1 | **4.29:1** | — | Copied from Night; fails 4.5:1 on `well`. |
| **Fern** | `codexTone` (`#666ff1`) | **4.25:1** | **3.64:1** | — | Fails 4.5:1 on both `ground` and `well`. |

*(All primary text roles `inkPrimary`, `inkSecondary`, `inkDimText`, `aliveInk`, `needsYouInk`, `fault`, `bandInk`, `bandInkSecondary`, `bandAlive`, `bandNeedsYou`, `bandFault`, `onAccent`, `autoMode` pass >= 4.5:1 across all 6 packs on `ground`, `well`, and `bandBlack`.)*
- **Guideline:** WCAG 2.1 SC 1.4.3 (>= 4.5:1 text) & SC 1.4.11 (>= 3:1 UI graphics); `DESIGN.md` Theme contract.
- **Fix:** Lift `planMode` in Daylight, Neo Mirai, Lab, and Fern (and `gitBranch`/`pullRequest`/`chip*` in Daylight) to clear >= 4.5:1 on `well` as well as `ground`; lift `codexTone` slightly or derive a text-safe variant on `well`/`ground`; darken Daylight `claudeTone`/`codexTone`/`devinTone`/`antigravity` when rendered as UI dots outside charts.
- **Suggested command:** `/impeccable colorize`

#### [NF-09] Opacity reductions drop text and focus borders below WCAG thresholds
- **Location:** `lazynotch/lazynotch/Views/UsageBarView.swift:313`, `lazynotch/lazynotch/UI/FileChipText.swift:332,339`, `lazynotch/lazynotch/Views/SessionRowView.swift:91`, `lazynotch/lazynotch/Views/Cost/CostDashboardView.swift:552`, `lazynotch/lazynotch/Views/Cost/AgentHoursView.swift:186`
- **Category:** Appearance & Theming / Accessibility
- **Impact:** Applying `.opacity(...)` on semantic tokens pushes them below contrast minimums:
  - `UsageBarView.swift:313`: `TerminalColors.red.opacity(0.8)` on the recovery icon drops contrast to **3.66:1** (Night `well`) and **3.69:1** (Daylight `well`).
  - `FileChipText.swift:332,339`: `baseColor.opacity(0.7)` on image size labels drops `secondaryText` to **3.47:1** on Daylight `ground`.
  - `SessionRowView.swift:91`: `TerminalColors.dimmedText` with `.opacity(0.35)` when unhovered reduces the trash button icon to < 2:1.
  - `CostDashboardView.swift:552` & `AgentHoursView.swift:186`: `NightPalette.ink.opacity(0.45)` focus border drops to **2.82:1** on Daylight `ground` (`< 3.0:1` WCAG 1.4.11 UI component threshold).
- **Guideline:** WCAG 2.1 SC 1.4.3 & SC 1.4.11.
- **Fix:** Use `TerminalColors.red` at full opacity in `UsageBarView.swift:313`, `TerminalColors.dimmedText` (which is already verified >= 4.5:1) instead of `baseColor.opacity(0.7)` in `FileChipText.swift:332`, >= 0.65 opacity (or `dimmedText`) for the unhovered trash icon, and full `NightPalette.ink` (or `aliveInk`) for chart focus borders.
- **Suggested command:** `/impeccable colorize`

#### [NF-10] Fixed point font sizes across the entire app ignore macOS Dynamic Type
- **Location:** `lazynotch/lazynotch/UI/PanelStyle.swift:42-56,91-112`, `lazynotch/lazynotch/UI/PanelTypeRoles.swift:5-58`, `lazynotch/lazynotch/Views/Island/IslandPlayerView.swift:83`
- **Category:** Accessibility / Adaptivity
- **Impact:** Every text element in Notchfly uses fixed point sizes (`8pt` to `20pt`, mostly `10–13pt`) via `.font(ThemeTypography.font(size:...))` or `.font(.system(size:...))`. Zero views use semantic `Font.TextStyle`, `@ScaledMetric`, `NSFont.preferredFont`, or `@Environment(\.dynamicTypeSize)`. The only scaling is a binary `1.125x` bump (`PanelTypography.enlargedFontScale`) when `panelScale > 1`. Additionally, `IslandPlayerView.swift:83` uses `.font(.system(size: 12, weight: .semibold))`, bypassing even `panelScale` and theme typography. Low-vision macOS users who increase system text size receive no scaling (and 10pt kickers/captions remain small).
- **Guideline:** macOS Accessibility HIG (Support Larger Text / Dynamic Type); `audit.native.md` §1 & §5.
- **Fix:** Scale `PanelTypography.fontScale` with `@Environment(\.dynamicTypeSize)` (clamped appropriately to the notch panel's bounds, or allow scrolling), or adopt `@ScaledMetric(relativeTo:)` / `Font.TextStyle` mappings in `ThemeTypography.font(size:)`. Replace `IslandPlayerView.swift:83`'s raw `.font(.system(size: 12))` with `.panelIcon(size: 12, weight: .semibold)`.
- **Suggested command:** `/impeccable typeset`

#### [NF-11] `lazyNotchApp.swift` ships an empty `Settings` scene (`EmptyView()`)
- **Location:** `lazynotch/lazynotch/lazyNotchApp.swift:22-26`, `lazynotch/lazynotch/NotchPanel.swift:146-205`
- **Category:** Platform Conformance
- **Impact:** `lazyNotchApp` declares `Settings { EmptyView() }`. Because `AppDelegate` runs as `.accessory` and hosts all Settings inside `PanelSettingsView` in `NotchPanel`, any macOS system or keyboard path invoking the standard `Settings` scene opens a blank window, while `Cmd+,` inside `NotchPanel` does nothing.
- **Guideline:** macOS HIG (Settings scene / `Cmd+,` convention).
- **Fix:** Either render `PanelSettingsView` inside a proper Settings scene (or remove the empty `Settings` scene and handle `Cmd+,` in `NotchPanel.performKeyEquivalent` to expand the panel and set `showingPanelSettings = true`).
- **Suggested command:** `/impeccable polish`

#### [NF-12] `FlockStrip` `PageDots` hit targets are 14pt x 20pt (`< 24pt`) and omit focus rings
- **Location:** `lazynotch/lazynotch/Views/Fleet/FlockStrip.swift:123-138`
- **Category:** Accessibility / Platform Conformance
- **Impact:** Each pagination dot button has `.frame(width: pitch * panelScale, height: 20 * panelScale)` (`14pt x 20pt` at default scale), below the 24pt minimum pointer hit target in both dimensions, and uses `.buttonStyle(.plain)` with no focus indicator.
- **Guideline:** `DESIGN.md` Layout ("Every hit target is at least 24pt (`24 * panelScale`) in its short side"); macOS pointer UI ergonomics.
- **Fix:** Increase each dot button's hit target to at least `24 x 24` (`pitch` or `.widenHitArea(h: 5, v: 2)`) and apply `PressableButtonStyle()`.
- **Suggested command:** `/impeccable layout`

#### [NF-13] `UsageBarView` nests `recoveryButton` inside `connectedButton` with an 11pt hit target
- **Location:** `lazynotch/lazynotch/Views/UsageBarView.swift:277-279,294-323`
- **Category:** Accessibility / Platform Conformance
- **Impact:** `recoveryButton` (an 11pt `arrow.clockwise` icon with no minimum frame or `widenHitArea`) is placed inside `connectedView`, which is wrapped in `connectedButton` (`Button(action: onOpenDetail)`). Nesting a `Button` inside another `Button` in SwiftUI causes ambiguous hit-testing and VoiceOver focus behavior (VoiceOver often treats the outer button as one element or obscures the inner action), and the icon alone is well under 24pt.
- **Guideline:** SwiftUI / macOS Accessibility (no nested interactive controls; >= 24pt hit targets).
- **Fix:** Place `recoveryButton` as a sibling beside `connectedButton` in an `HStack` instead of inside `connectedView`, give it `.frame(minWidth: 24 * panelScale, minHeight: 24 * panelScale)`, and use `PressableButtonStyle()`.
- **Suggested command:** `/impeccable harden`

#### [NF-14] `DayStripView` event capsules have `< 24pt` hit targets, no focus rings, and no per-event VoiceOver access
- **Location:** `lazynotch/lazynotch/Planner/DayStripView.swift:50-51,138-149`
- **Category:** Accessibility
- **Impact:** Each `eventCapsule` `Button` is `2–5.5pt` tall (`minWidth: 4pt`) with `.contentShape(Rectangle().inset(by: -6))`, yielding a maximum hit height of `17.5pt` (`< 24pt`) and minimum width of `16pt`. It uses `.buttonStyle(.plain)` (no focus ring) and lacks an `.accessibilityLabel`, while the parent `DayStripView` uses `.accessibilityElement(children: .ignore)`, hiding the clickable event buttons from VoiceOver while leaving them Tab-reachable.
- **Guideline:** `DESIGN.md` Layout (>= 24pt hit target); macOS Accessibility HIG.
- **Fix:** Expand the capsule hit area to `>= 24pt` (`minWidth: 24`, `minHeight: 24` via `.widenHitArea`), apply `PressableButtonStyle()`, and expose event actions to VoiceOver (either via `.accessibilityActions` on `DayStripView` or individual `.accessibilityLabel(span.event.title)` buttons instead of `.ignore`).
- **Suggested command:** `/impeccable harden`

#### [NF-15] Hard-coded hex / RGB color literals outside `lazynotch/lazynotch/Theme/`
- **Location:**
  - `lazynotch/lazynotch/Views/EdgeGlow/EdgeGlowSettings.swift:70-88,111` (26 raw hex literals: `0xE9F7A1`, `0xD6F57C`, `0x8D9FFF`, `0x5CD6FF`, `0xBC82F3`, `0xF5B9EA`, `0xFF6778`, `0xC686FF`, `0x4ADE80`, `0x2DD4BF`, `0x22D3EE`, `0xA78BFA`, `0x2563EB`, `0x06B6D4`, `0x5EEAD4`, `0xA5DCFF`, `0x8FE6F5`, `0xF2FAFF`, `0xD8B8FF`, `0xF5B0EC`, `0xFF8FC8`, `0xF4F4F6`, `0x4F46E5`, `0x6D5BF5`, `0x8B5CF6`, `0x3730A3`, `0xFFFFF2`, `0xFFFFFF`)
  - `lazynotch/lazynotch/UI/TerminalColors.swift:17-22` (`Color(red: 0.310, green: 0.765, blue: 0.843)` and 2 chart shades)
  - `lazynotch/lazynotch/Views/ThemeColoursSection.swift:9-16` (38 preset hex strings)
  - `lazynotch/lazynotch/Views/ChartColoursSection.swift:69` (8 preset hex strings)
  - `lazynotch/lazynotch/Mascots/MascotView.swift:12,14` (default `.white` / `.black` parameters)
  - `lazynotch/lazynotch/UI/UserPromptBubbleView.swift:226` (`Color.black.opacity(0.18)`)
  - `lazynotch/lazynotch/Views/GlowPetView.swift:322,381` (`.mix(with: .white, ...)`, `.mix(with: .black, ...)`)
  - `lazynotch/lazynotch/Views/Signatures/SplitFlap.swift:38` (`Color(white: 1 - shade)`)
- **Category:** Appearance & Theming
- **Impact:** While `ThemeColoursSection` and `ChartColoursSection` hex arrays are editor presets and `TerminalColors.antigravityAccent` is a documented brand token, `EdgeGlowSettings.swift` hard-codes 28 hex values directly inside `Views/EdgeGlow/` rather than `Theme/`, and `UserPromptBubbleView.swift:226` uses `Color.black.opacity(0.18)` behind thumbnails even in Daylight (where `well` / `ground` tinting should apply).
- **Guideline:** `audit.native.md` §3 (Semantic tokens, no hard-coded hex outside theme layer).
- **Fix:** Move `EdgeGlowPreset` palette definitions (and `antigravityAccent`) into `Theme/` (e.g., `Theme/EdgeGlowPalette.swift` or `ThemePacks.swift`), and replace `UserPromptBubbleView.swift:226`'s `Color.black.opacity(0.18)` with `NightPalette.well.opacity(0.6)` (or `TerminalColors.subtleBackground`).
- **Suggested command:** `/impeccable colorize`

---

### P2 — Minor

#### [NF-16] Additional pointer hit targets below the 24pt minimum
- **Location:**
  - `lazynotch/lazynotch/Services/SignalStore.swift:99` (`xmark` dismiss button: `20 x 20`; signal link button `line 90`: ~16pt height)
  - `lazynotch/lazynotch/Views/Components/ShortcutRecorderView.swift:29` (`arrow.counterclockwise` reset button: `20 x 20`)
  - `lazynotch/lazynotch/Views/HookHealthRow.swift:39,86` (`Reconnect` button: `minHeight: 22`; `Copy diagnostics` button: ~20pt height)
  - `lazynotch/lazynotch/Views/Fleet/SessionFeedView.swift:331-336` (`diffSummary` Finder button: ~15pt height)
  - `lazynotch/lazynotch/Views/Components/GitBranchLabel.swift:35-44` & `lazynotch/lazynotch/Views/Components/GitPullRequestLabel.swift:19-25` (~14pt height)
  - `lazynotch/lazynotch/Views/LocalServiceLightsView.swift:25-38` (service light button: ~14pt height)
  - `lazynotch/lazynotch/Views/UsageBarView.swift:186-200` (connect placeholder button: ~15pt height)
  - `lazynotch/lazynotch/UI/QuestionPromptView.swift:100-107` (`"Answer in ..."` button: `.padding(.vertical, 4)` ~21pt height)
  - `lazynotch/lazynotch/Views/DispatchView.swift:182` (`DispatchChipLabel`: `height: 22 * panelScale`)
- **Category:** Accessibility / Platform Conformance
- **Impact:** Small pointer targets increase miss-clicks, particularly on high-DPI MacBook trackpads and in dense feed/settings headers, and violate Notchfly's own `24pt` contract.
- **Guideline:** `DESIGN.md` Layout ("Every hit target is at least 24pt (`24 * panelScale`) in its short side").
- **Fix:** Add `.frame(minWidth: 24 * panelScale, minHeight: 24 * panelScale)` or `.widenHitArea(h: 4, v: 5)` to each control above.
- **Suggested command:** `/impeccable layout`

#### [NF-17] Generic VoiceOver labels on per-item `SoundPickerView` Rename/Delete buttons and missing selection trait on `QuestionPromptView` options
- **Location:** `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:71-86,149,176`, `lazynotch/lazynotch/UI/QuestionPromptView.swift:339-367`
- **Category:** Accessibility
- **Impact:**
  1. In `SoundPickerView.customSoundRow`, the pencil and trash buttons announce `"Rename"` and `"Delete"` without the sound's `displayName`, making multiple custom sounds indistinguishable in VoiceOver item rotor/navigation. `addCustomSoundRow` announces `"Add"` without context.
  2. In `QuestionPromptView.optionsList` (`339-367`), multi-question flows track `answers.selectedOption(for: clampedIndex) == index` visually, but the `Button` never calls `.accessibilityAddTraits(isSelected ? .isSelected : [])`.
  3. In `ThemeColoursSection.swift:119-120`, preset buttons read raw hex strings (`"Colour preset, #e9f7a1"`).
- **Guideline:** macOS Accessibility HIG (Contextual, unambiguous accessibility labels and traits).
- **Fix:** Use `"Rename \(sound.displayName)"`, `"Delete \(sound.displayName)"`, and `"Add custom notification sound"` in `SoundPickerView`; add `.accessibilityAddTraits(answers.selectedOption(for: clampedIndex) == index ? .isSelected : [])` in `QuestionPromptView`.
- **Suggested command:** `/impeccable clarify`

#### [NF-18] `GitBranchLabel` `.symbolEffect(.replace)` does not check Reduce Motion or `MotionStyle.still`
- **Location:** `lazynotch/lazynotch/Views/Components/GitBranchLabel.swift:36`
- **Category:** Accessibility
- **Impact:** Unlike `PlannerTodayView.swift:504-505` (which gates `.symbolEffect` on `motionAllowed`), `GitBranchLabel` applies `.contentTransition(.symbolEffect(.replace))` unconditionally even when `accessibilityReduceMotion` is enabled or the pack's motion is `.still`.
- **Guideline:** `DESIGN.md` (The Reduce Motion Rule); macOS Accessibility HIG.
- **Fix:** Gate `.contentTransition` using `reduceMotion || ThemeStore.shared.resolved.motion == .still ? .identity : .symbolEffect(.replace)`.
- **Suggested command:** `/impeccable animate`

#### [NF-19] Missing hover affordances on interactive controls
- **Location:** `lazynotch/lazynotch/Views/Fleet/FlockStrip.swift:481-612`, `lazynotch/lazynotch/Views/AgentReplyField.swift:19-28`, `lazynotch/lazynotch/Views/LocalServiceLightsView.swift:25-39`, `lazynotch/lazynotch/Services/SignalStore.swift:89-103`, `lazynotch/lazynotch/UI/QuestionPromptView.swift:252-272`, `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:138-177`, `lazynotch/lazynotch/Views/LocalServicesSettingsView.swift:177-194`, `lazynotch/lazynotch/Views/Cost/CostDashboardView.swift:137-169`, `lazynotch/lazynotch/Views/UsageDetailView.swift:542-560`
- **Category:** Platform Conformance
- **Impact:** Unlike `PanelTextAction`, `PanelHeaderButton`, and `QuietTabs`, these interactive buttons provide zero hover feedback (no background well, opacity shift, or tint change) when hovered with a macOS pointer, weakening clickability affordance.
- **Guideline:** macOS HIG (Pointer hover feedback on custom borderless controls).
- **Fix:** Add subtle `isHovered` tint (`TerminalColors.primaryText`) or `NightPalette.well` background hover states (matching `PanelTextActionHover.well` / `PanelHeaderButton`).
- **Suggested command:** `/impeccable polish`

#### [NF-20] `WorkingIndicatorView` runs two `.autoconnect()` timers on main thread even under Reduce Motion / Still / paused
- **Location:** `lazynotch/lazynotch/UI/WorkingIndicatorView.swift:17-18,55-62`
- **Category:** Performance
- **Impact:** `dotsTimer` (every `0.4s`) and `symbolTimer` (every `0.15s`) are initialized with `.autoconnect()` in `@State` and fire continuously on the main runloop even when `reduceMotion`, `MotionStyle.still`, or `isAnimationPaused` is true. While `onReceive` returns early, the timers still wake the main thread ~9 times/sec whenever an agent is working.
- **Guideline:** `audit.native.md` §2 (Performance / avoid idle wakeups).
- **Fix:** Replace the two `.autoconnect()` `Timer.publish` publishers with `TimelineView(.animation(minimumInterval: 0.15, paused: reduceMotion || isAnimationPaused || state.task == .waiting))` (matching `ProcessingSpinner.swift:17`).
- **Suggested command:** `/impeccable optimize`

#### [NF-21] `PanelSettingsView` `Providers` / `Settings` navigation lacks standard macOS Settings window & keyboard conventions
- **Location:** `lazynotch/lazynotch/Views/PanelSettingsView.swift:122-145,226-260`, `lazynotch/lazynotch/Views/Shortcuts` (`NotchPanel.swift:109-112`)
- **Category:** Platform Conformance
- **Impact:** Pushed subscreens (`SettingsScreen`) have no visible inline breadcrumb/Back button inside the Settings view itself (Back lives far away in the top-left notch ear `NotchContentView.swift:769`), and there is no `Cmd+[` or `Esc` back action. Additionally, `NotchPanel` has no `Cmd+W` close handler (only `Esc`).
- **Guideline:** macOS HIG (Settings navigation predictability, `Cmd+W` / `Cmd+[`).
- **Fix:** Support `Esc` and `Cmd+[` to pop `settingsPath`, and `Cmd+W` to collapse `NotchPanel`.
- **Suggested command:** `/impeccable polish`

#### [NF-22] `ThemesSettingsView` `ThemePackCard` uses active theme's `NightPalette.glowInk` as selection border across cross-luminance cards
- **Location:** `lazynotch/lazynotch/Views/ThemesSettingsView.swift:108`
- **Category:** Appearance & Theming
- **Impact:** `ThemePackCard` draws `shape.stroke(isSelected ? NightPalette.glowInk : ...)` using the *live* theme's `glowInk` while the card itself renders its own pack's `ground`. When Daylight is selected, `NightPalette.glowInk` is dark olive (`#5f690a`), which works on Daylight's light card, but if a hovered customization or preview changes the border or if `isSelected` is rendered on dark cards, using `theme.palette.aliveInk` (the card's own accent) avoids cross-palette mismatch.
- **Guideline:** `DESIGN.md` (Theme gallery previews are isolated per pack).
- **Fix:** Use `theme.palette.aliveInk` for the selected card's stroke so the border matches the card's own ground luminance.
- **Suggested command:** `/impeccable colorize`

#### [NF-23] `PanelSettingsView.hooksProviderList` uses static `SettingsLayout.scale` instead of `@Environment(\.panelScale)` in several rows
- **Location:** `lazynotch/lazynotch/Views/HookHealthRow.swift:15,46,48,86`, `lazynotch/lazynotch/Views/PanelSettingsView.swift:390,434`, `lazynotch/lazynotch/Views/PrivacySettingsView.swift:364`
- **Category:** Adaptivity
- **Impact:** Those views read the global mutable `SettingsLayout.scale` instead of `@Environment(\.panelScale)`. While `NotchPanelManager.swift:305` updates `SettingsLayout.scale`, reading a global static bypasses SwiftUI's environment invalidation and breaks `#Preview` / isolated scaling.
- **Guideline:** SwiftUI state/environment propagation.
- **Fix:** Read `@Environment(\.panelScale)` in `HookHealthRow`, `HookDiagnosticsCopyButton`, `PanelSettingsView`, and `PrivacySettingsView` instead of `SettingsLayout.scale`.
- **Suggested command:** `/impeccable adapt`

#### [NF-24] `SoundPickerView` inline rename and `ShortcutRecorderView` first-responder assignment use `DispatchQueue.main.async` / `opacity(0.01)` helper NSView
- **Location:** `lazynotch/lazynotch/Views/Components/ShortcutRecorderView.swift:54-63,120,151-154`, `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:234-236`
- **Category:** Accessibility / Platform Conformance
- **Impact:** When `ShortcutRecorderView` enters recording mode, it mounts a `1x1` `.opacity(0.01)` `NSView` (`ShortcutCaptureView`) and forces `makeFirstResponder` in `updateNSView` via `DispatchQueue.main.async`. VoiceOver is not notified when recording starts beyond the button text changing to `"Press keys"`, and clicking elsewhere does not reliably cancel recording if focus stays on the `1x1` view.
- **Guideline:** macOS Accessibility HIG (Clear focus & state announcements for custom key recorders).
- **Fix:** Post an `AccessibilityNotification.Announcement` when recording begins/cancels/captures, and resign/cancel recording in `CaptureView.resignFirstResponder()`.
- **Suggested command:** `/impeccable harden`

---

### P3 — Polish

#### [NF-25] Icon set drift: 3 custom template SVGs instead of SF Symbols
- **Location:** `lazynotch/lazynotch/Views/PanelSettingsView.swift:227` (`Image("ProvidersBot")`), `lazynotch/lazynotch/Views/Components/GitBranchLabel.swift:31` (`Image("GitBranch")`), `lazynotch/lazynotch/Views/Components/GitPullRequestLabel.swift:15` (`Image("GitPullRequest")`)
- **Category:** Platform Conformance
- **Impact:** All other UI icons across the app (~50+ sites) use SF Symbols, including `arrow.triangle.branch` in `SettingsAppearanceView.swift:37` for the "Show Git branch & PR" setting. Using custom SVG assets in the feed/settings creates minor stroke-weight and optical-alignment drift vs. SF Symbols (e.g., `ProvidersBot` requires a manual `16pt` vs `12pt` override in `SettingsRowView.swift:43`).
- **Guideline:** `audit.native.md` §4 (Icon drift: consistent SF Symbols); macOS HIG.
- **Fix:** Replace `GitBranch` with SF Symbol `arrow.triangle.branch` (matching Settings), and consider `cpu` / `sparkles` / `terminal` or `arrow.triangle.pull` where available on target macOS versions.
- **Suggested command:** `/impeccable polish`

#### [NF-26] Icon size modifiers inconsistently mix `.panelFont(size:)` and `.panelIcon(size:)` on `Image(systemName:)`
- **Location:** `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:95,142,168`, `lazynotch/lazynotch/Views/HookHealthRow.swift:80`, `lazynotch/lazynotch/Views/UsageBarView.swift:189,267,312`, `lazynotch/lazynotch/Views/SessionRowView.swift:89`, `lazynotch/lazynotch/Views/Components/ShortcutRecorderView.swift:27`, `lazynotch/lazynotch/Views/LocalServicesSettingsView.swift:185`, `lazynotch/lazynotch/Views/PanelSettingsView.swift:240,422`, `lazynotch/lazynotch/Views/SettingsRowViews.swift:216,361`, `lazynotch/lazynotch/Views/AssistantTextRowView.swift:81`, `lazynotch/lazynotch/UI/QuestionPromptView.swift:254,265,448`, `lazynotch/lazynotch/Services/SignalStore.swift:97`, `lazynotch/lazynotch/Views/Components/ScreenPickerRow.swift:78`
- **Category:** Platform Conformance / Adaptivity
- **Impact:** `.panelIcon` scales by `panelScale` (`1.25x`) with `.system(...)`, whereas `.panelFont` scales by `1.125x` and applies the theme pack's `customFamily` (e.g., Chakra Petch or Serif), causing minor icon scale inconsistencies when enlarged.
- **Guideline:** Internal design system consistency (`UI/PanelStyle.swift:71`).
- **Fix:** Standardize all SF Symbol icons on `.panelIcon(size:weight:)`.
- **Suggested command:** `/impeccable polish`

#### [NF-27] `FileChipText.sizedIconCache` is an unbounded static dictionary
- **Location:** `lazynotch/lazynotch/UI/FileChipText.swift:356-365`
- **Category:** Performance
- **Impact:** Minor memory growth if many combinations of `pointSize` and asset names are rendered across sessions; trivial in practice given the small set of file extensions and two panel scales, but `NSCache` or a bounded cache matches `ClipThumbnailCache`.
- **Guideline:** `audit.native.md` §2.
- **Fix:** Cap or clear `sizedIconCache` when exceeding a small threshold (e.g., 64 entries), matching `CostReportMemo` / `fitCache`.
- **Suggested command:** `/impeccable optimize`

#### [NF-28] `IslandEars` passes `dozingTheme` (`inkDim = aliveFill`) with `onBand: true`, which ignores `inkDim`
- **Location:** `lazynotch/lazynotch/Views/Island/IslandEars.swift:69,89-93`
- **Category:** Appearance & Theming
- **Impact:** `FocusEars` constructs `dozingTheme` intending to keep the resting Focus creature in lime/alive color while eyes close, but passes `onBand: true`, causing `GlowPet` (`Views/GlowPetView.swift:269`) to read `palette.bandSlate` instead of `palette.inkDim`. In the final minute of Focus (`mood == .idle`), the closed-notch Focus creature turns slate instead of staying lime as intended.
- **Guideline:** Visual consistency with `PlannerFocusView.swift:170,188-192`.
- **Fix:** Also set `theme.palette.bandSlate = theme.palette.bandAlive` in `IslandEars.dozingTheme`.
- **Suggested command:** `/impeccable polish`

---

## Patterns & Systemic Issues

1. **`.buttonStyle(.plain)` strips keyboard focus across the panel (24+ sites):** Instead of adopting `PressableButtonStyle` everywhere, custom clickable rows (`FlockStrip`, `SessionRowView`, `QuestionPromptView`, `UsageBarView`, `DayStripView`, `HookHealthRow`, `SignalPills`, `GitBranchLabel`) drop down to `.buttonStyle(.plain)`, silently breaking Full Keyboard Access visibility across most interactive surfaces.
2. **Hard-coded `< 24pt` control frames in dense rows (10+ sites):** Inline icons and compact pills (`PageDots`, `SignalPills` close, `ShortcutRecorderView` reset, `HookHealthRow` Reconnect, `GitBranchLabel`, `diffSummary`, `DayStripView` capsules) size their frame to the glyph (`14–22pt`) without `.widenHitArea` or `minHeight: 24 * panelScale`.
3. **Daylight pack gaps from dark-first assumptions (5+ sites):** Daylight (`#eef2f9`) inherits Night's assumptions in `UserPromptBubbleView` (`onBubble` `#ffffff` -> `1.12:1`, `bubbleLink` `#9bf0ff` -> `1.15:1`), `PressableButtonStyle` (`primaryText` on `#000000` band -> `1.22:1`), `ClaudeAccountBadge` (`#d97857` -> `2.41:1`), `HeartbeatDot` (`1.38–2.77:1`), and `ThemeColours.applyColourOverrides` (`bandInk` overwritten by dark text).
4. **Fixed point sizes without Dynamic Type:** Every text modifier routes through `PanelTypography.font(size:)` with fixed `8–20pt` values and only a `1.125x` screen-size toggle.

---

## Positive Findings

- **Disciplined Reduce Motion support:** 50+ `@Environment(\.accessibilityReduceMotion)` checks and unified `Motion.press`/`select`/`pop` tokens in `Theme/Motion.swift` convert springs/slides/shimmers/particle arcs to crossfades or static poses across `GlowPet`, `MascotView`, `MorphingText`, `SynthVisualizer`, `NeoRail`, `EdgeGlowController`, and `CostChartSweep`.
- **System Increase Contrast integration:** `ThemeStore` observes `NSWorkspace.accessibilityDisplayOptionsDidChangeNotification` (`ThemeStore.swift:86-97`) and `ThemePalette.increasedContrast()` (`ThemePalette.swift:136-160`) algorithmically promotes `inkSecondary` (>= 7:1), `inkDimText` (>= 4.5:1), well contrast (>= 1.4:1), and forces `avatarRing`.
- **Rich chart & custom-control accessibility:** `CostDashboardView` and `AgentHoursView` implement `AXChartDescriptorRepresentable` + `accessibilityAdjustableAction` + keyboard arrow/Escape stepping; `ClipsView` rows implement `.focusable()`, `.onKeyPress`, and full `.accessibilityActions`; `MusicView` and `IslandPlayerView` scrubbers implement `accessibilityAdjustableAction`; `QuestionPromptView` automatically switches dangerous-command hold-to-allow into two-click confirmation when VoiceOver or Reduce Motion is active (`confirmsTwice`).
- **Off-main-thread heavy work & caching:** Startup probes (`AppDelegate`), `GitBranchReader` (`ExpandedPanelView`), `ApprovalLog` decoding (`ApprovalsSettingsView`), `AgentHoursScanner`, and chart caches (`CostReportMemo`, `fitCache`, `ClipThumbnailCache`) keep the main thread lean.
- **Native AppKit panel craft:** `NotchPanel` correctly tracks `ThemeStore.resolved.colorScheme` via `NSAppearance`, handles `QLPreviewPanel`, respects `KeyboardFocusMode`, and uses `NotchShape` / `SystemNotchShape` to continue the hardware notch seamlessly.

---

## Recommended Actions

1. **[P0] `/impeccable colorize`**: Fix Daylight's `UserPromptBubbleView` / `FileChipText` (`onBubble` 1.12:1, `bubbleLink` 1.15:1), `ClaudeAccountBadge`, `HeartbeatDot`, and `well`-failing tokens (`codexTone`, `planMode`, `gitBranch`, `pullRequest`), plus harden `ThemeOverrides` (`isLight` detection, `bandInk` decoupling, One Amber Rule enforcement).
2. **[P0] `/impeccable harden`**: Fix VoiceOver order (`accessibilitySortPriority`) and hide collapsed `headerRow` ear buttons when expanded; replace all 24 `.buttonStyle(.plain)` + `NoHighlightButtonStyle` + `RecoveryButtonStyle` buttons with an accessible focus-ring style that works on both `#000000` band and `ground`; scope `Up`/`Down` arrow keys to Fleet and route `Esc`/`Cmd+[` to Settings back; un-nest `UsageBarView.recoveryButton`.
3. **[P1] `/impeccable layout`**: Enforce `>= 24 * panelScale` hit targets on `FlockStrip.PageDots`, `DayStripView` capsules, `SignalPills`, `ShortcutRecorderView` reset, `HookHealthRow`, `GitBranchLabel`, `GitPullRequestLabel`, `SessionFeedView.diffSummary`, `LocalServiceLightsView`, and `QuestionPromptView` ("Answer in ...").
4. **[P1] `/impeccable typeset`**: Connect `PanelTypography` to macOS Dynamic Type / `@ScaledMetric` (with `IslandPlayerView.swift:83` using `.panelIcon`) so text scales for low-vision users.
5. **[P2] `/impeccable animate`**: Gate `GitBranchLabel`'s `.symbolEffect(.replace)` on Reduce Motion / `MotionStyle.still`.
6. **[P2] `/impeccable clarify`**: Add sound names to `SoundPickerView`'s Rename/Delete labels and `.isSelected` traits to `QuestionPromptView` multi-question options.
7. **[P2] `/impeccable optimize`**: Replace `WorkingIndicatorView`'s `.autoconnect()` timers with a paused `TimelineView` and bound `FileChipText.sizedIconCache`.
8. **[P3] `/impeccable polish`**: Replace `Settings { EmptyView() }` with a `Cmd+,` / Settings route, add hover feedback on unstyled buttons, standardize `.panelIcon` on SF Symbols, fix `IslandEars.dozingTheme`, and align custom SVG icons (`GitBranch`, `GitPullRequest`, `ProvidersBot`) with SF Symbols.
