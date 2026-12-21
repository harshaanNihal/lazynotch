# Notchfly extensions and theme packs: plan v2 (2026-12-21, after Fable review)

Owner ask: core app = Fleet + two themes (Night, Daylight). Every other feature and every other theme is
an extension in this repo, all listed together on one Settings page, each turned on and off, and an off
extension costs no memory/CPU (its singletons are never touched, no timers/observers/pollers run).
Code stays compiled in (runtime code plugins are not viable with hardened runtime / SwiftUI ABI).

## Contract (already on planner, commit f2cc17c0; do not change names, you may add members)
- `Extensions/Host/ExtensionID.swift`: `enum ExtensionID` {day, music, screens, rewrite, dispatch, spend,
  mascots, edgeGlow, agentTools, localServices}; `.key` is the UserDefaults Bool key (legacy keys reused:
  showDaySection, showMusicSection, showClipsSection, showRewriteSection, showDispatchSection, mascotsEnabled,
  edgeGlowEnabled, agentToolsEnabled; new: extension.spend, extension.localServices); `isOn(in:)` nonisolated.
- `Extensions/Host/ThemeExtension.swift`: `ThemeExtension.all` (11 extensions; twins ship together),
  `.key` = "extension.theme.<id>", `isOn(in:)`, `owning(packId:)`, `isPackOn(_:)`, `corePackIds` = night, daylight.

## Core (not extensions)
Fleet sessions/hooks/socket, approvals + history, ears, hookless agents, keep-awake, Herdr agent discovery,
usage quota footer + ring (Claude/Codex/Devin local quota, Antigravity quota), Devin Cloud (Fleet members;
already inert without a token), providers, Night + Daylight, Customize, saved themes.

## Feature extensions (catalog order = Settings order)
1. day: Planner tab, calendar/reminders, focus timer + focus in the closed notch, notes, Agenda ear slot,
   hold-sounds-during-focus, Day App Intents and the 3 MCP planner tools refuse with "Turn on Day in Extensions".
2. music: Now Playing tab, Fleet music strip, now playing in the closed notch, NotchPanel space key.
3. screens: Clips tab + ClipStore.
4. rewrite: clipboard rewrite, ClipboardHistory, `>` commands, its global hotkey (do not register when off).
5. dispatch: Herdr/tmux agent start; shares the `.ask` prompt tab with Rewrite (tab shows while either is on;
   keep PanelPageTabs.promptTabTitle semantics); TmuxService.shared touched only when dispatch is on.
6. spend: cost history dashboard + CostHistoryStore (.shared/.sharedCodex/.sharedDevin) + ClaudeCostStores
   + Antigravity's costStore. Quota stays core. Capture mode keeps spend on.
7. mascots (mascotsEnabled). 8. edgeGlow (edgeGlowEnabled). 9. agentTools (MCP + Signals, agentToolsEnabled).
10. localServices: local service lights + LocalServiceMonitor; its settings screen moves under the extension.

## Theme extensions
`ThemePack.allPacks` stays the compiled catalog and `pack(id:)` keeps resolving every pack (saved mixes,
NOTCHDECK_THEME captures, tests). Only the gallery shows `night`, `daylight` and packs whose extension is on.
Turning a theme extension off while its pack is the current pick: if the pick has Customize overrides, keep
them as a saved mix (hidden while off, back when on), then `select` Night (or Daylight if the pick was light).
Saved mixes for off packs are hidden in the gallery, never deleted. Availability is injectable for tests.

## Defaults and migration (run once, after AppSettings.registerDefaults in AppDelegate)
- Marker key `extensionsMigrated`. New install (SetupState new-install branch): write marker, all extension
  keys false (remove today's "force Day on, Rewrite/Dispatch off"). Registered defaults for all extension keys
  become false; @AppStorage fallbacks become false.
- Existing install (marker absent, not a new install): write the effective old values explicitly before the
  new defaults matter: day true unless stored, music true unless stored, dispatch true unless stored, rewrite
  false unless stored, screens false unless stored, mascots true unless stored, edgeGlow false unless stored,
  agentTools false unless stored, spend true, localServices = stored list non-empty, every theme extension true.
  Then write the marker. Idempotent.
- Capture mode (DEBUG, skips setup): all extensions on unless `NOTCHDECK_EXTENSIONS=` lists ids
  (comma-separated, `none` for all off), so existing shots still find their pages.

## Settings
Settings index: the "Sections" row becomes "Extensions" (SettingsScreen.sections may be renamed .extensions).
Extensions screen: SectionDeckPreview on top, then "Features" and "Themes" lists. Row = symbol, name, one-line
summary, switch. When an extension is on and has settings, the row opens its settings screen
(`SettingsScreen.extension(ExtensionID)`). Dispatch row shows its requirement ("Needs Herdr or tmux") with the
switch disabled when no backend exists. Reuse existing row components and spacing; no new colours.
Feature-specific rows elsewhere (Appearance: now playing / focus in notch, mascots; Alerts: hold sounds during
focus, edge glow; General: Rewrite shortcut; Privacy: Clipboard/Screenshots/Calendar/agent tools switches;
the Local services screen) move into that extension's settings view. Privacy keeps read-only lines describing
what each ON extension touches. Every switch flip goes through one `Extensions.set(_:on:)` that writes the key
and runs activate/deactivate (replaces SectionServices.clipsChanged/rewriteChanged; Setup and Privacy use it).

## Off == no cost (every one of these must hold, with a test where practical)
- NotchContentView:299 FocusTimer at launch; AttentionPolicy:148 focus hold; QuietFocus; AgendaEar 300 s loop
  when a stored `.agenda` slot exists but day is off (slot falls back, picker hides it).
- NowPlaying retained by the island (NotchContentView:311-313) and Fleet strip only when music is on.
- PollBackoff.swift:51 and DispatchBackend.current must not create TmuxService unless dispatch is on.
- AppDelegate:185-187 cost stores, ClaudeCostStores.swift:47-51, PanelUsageFooter:25,32-33,
  ExpandedPanelView:79,582-585, DevinCloudService:67, AntigravityUsageStore costStore.start (:153) only when spend is on.
- FlockStrip:521, NotchPanel:105,159-168, PrivacySettingsView:114-118 guard extension singletons.
- activate/deactivate idempotent (toggle on twice = one timer).

## Boundary ratchet (P3)
Feature code moves to `Extensions/<Name>/`. Test: type names declared under `Extensions/<Name>/` that appear in
core files must be a subset of `Tests/ExtensionBoundaryAllowlist.txt`; the list only shrinks.

## Phases
P1a host (wip/ext-host) ∥ P1b themes (wip/ext-themes). P2 settings relocation + folder moves (one worker).
P3 ratchet test, Fable diff review, translations (orchestrator owns Localizable.xcstrings), 0.26.0, install, shots.
