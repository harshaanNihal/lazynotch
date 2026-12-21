# Interrogate verdict + performance review — polish/shots-island vs planner (2026-12-16)

Reviewers: Opus xhigh (11 findings, completed). Fable max: 2 dropouts (network ENOTFOUND). Codex: dropout (runner needs `bun`,
not installed). Grok: dropout (CLI not installed). Single-model review — no cross-model agreement signal.
(Original report files were lost when /private/tmp was cleared by a macOS update; this is the lead's record of them.)

## Act on (before merge)
1. Capture mode reads real Day notes: `PlannerNotes.shared` always uses ~/Library/Application Support/lazyNotch/planner-notes.md; the
   `day-notes` shot would photograph it (Planner/PlannerNotes.swift:36-46,95-98). No notes file exists on this Mac, so nothing leaked.
   Fix: `PlannerNotes(fileURL:)` with a neutral sample file in capture mode.
2. Uninstall from a capture build edits ~/.codex/hooks.json and the Devin config and deletes App Support:
   `CodexHookInstaller.uninstall()` (:69-79) and `DevinHookInstaller.uninstall()` (:78-86) are not gated (Uninstaller.swift:62,68,151,236).
3. shots.sh *moves* sessions.json into a mktemp dir; a crash/reboot mid-run loses the owner's sessions. Capture mode already never
   restores/saves sessions, so the shuffle is redundant. Fix: drop it, or copy into design/shots-state/.
4. ClaudeAccountSettingsView passes home=/Users/sample while capture accounts are built from the real home, so the MCP command shows
   the real `CLAUDE_CONFIG_DIR` path in hand-taken captures (:78-83 vs ClaudeAccountStore.applyCaptureSample :146-158).
5. Fullscreen fix (DisplayPolicy:73-83) rests on one fixture. Verify with real window lists: zoomed Chrome, true fullscreen
   (menu bar auto-hidden), and fullscreen with the menu bar set to always show — if the last shows a level-24 bar, hide-in-fullscreen
   would never hide.

## Consider
- Capture mode is ~45 `CaptureMode.isOn` checks over 25 files; ungated paths remain (wake → CodexUsageService.refreshFromAPI,
  DevinUsageService.refresh, retry/connect buttons). Better: choose capture dependencies at each `static let shared`
  (the pattern ApprovalLog/CostHistoryStore.makeStore already use) and keep one launch sequence.
- Rewrite default off silently removes the page and its shortcut for upgraded users who never touched it — owner asked for it;
  say so in release notes (or use the `hasPriorDefaults` pattern to keep it for upgraders).
- Four scroll-fade implementations: move SessionFeedView (FeedEdges), Settings (settingsScrollFade) and Clips onto the edge-aware
  `panelScrollFade`; delete dead Themes top-10 and Day bottom-16 margins.
- `PanelDataText` vs `tabular: true`: two numeral conventions; ~13 sites left on the old one (Neo Mirai looks inconsistent).
- SessionRowView:121 `.fixedSize()` on the file name defeats `.tail` truncation (long names overrun); DispatchChipLabel has a dead
  truncation branch; capped Profile value `.frame(maxWidth:110).fixedSize` unverified with a long name.

## Noted
Three route vocabularies (shots.sh route_name ↔ captureName via String(describing:)); tests restating formulas (EarStatusGapTests,
header row test, Claude tab test never touches the env var); uneven `#if DEBUG` around capture code; `CaptureMode.neutral` copies the
environment per call in Release; `design/shots-state/` ignored only via .git/info/exclude and leaves a plaintext prefs copy.

## Performance — whole codebase (Fable high), ranked
1. HIGH — `HookHealthService.noteEvent` → `refresh()` on every hook event: synchronous reads + JSON parse of every settings file
   (~140 KB here) on the main thread, and `statuses` always changes (lastEventAt) so the closed ears re-render per event.
   Fix: refresh only when a row isn't healthy; read lastEventAt from `lastEventAtByProvider`.
2. MED — sessions.json rewritten on main ~1 Hz while agents work (lastActivity always differs). Fix: round lastActivity to the minute.
3. MED — Herdr `agent list` spawned every 5 s forever; `ps -axo` every 10 s; tmux 2 spawns / 30 s. Fix: back off when empty/asleep;
   replace `ps` with proc_listallpids.
4. MED — AppleScript now-playing polls 1 Hz on the main actor while nothing plays (60 wakeups/min idle). Fix: 5–10 s when no player
   runs; skip unchanged updates; root reads only presence/isPlaying.
5. MED — hidden-in-fullscreen sets opacity 0 but creature/music animations keep rendering. Fix: pause when hidden.
6. MED — root NotchContentView re-evaluates on every event of the ring's Claude session (lifecycle not Equatable).
7. MED — waiting creature TimelineView at 30 fps indefinitely; drop to 15 fps and ~8 fps after the 300 s arc.
8. MED — cost scans every 90 s per store (~1,380 stats here) with nobody looking; scan when the panel opens, 15 min otherwise.
9. LOW/MED — MediaRemote payloads (with base64 artwork) parsed on main.
10. LOW — full CGWindowList on every app switch even with hide-in-fullscreen off.
11. LOW — agenda ear 1 Hz for minute labels; global mouse-down monitor always on; 2 s kill(pid,0) liveness polling; sqlite3 spawns
    for Codex; transcript cursor sets grow per session; markdown parsed in body.
Clean: startup, memory caps, compact idle, expanded animations, edge glow, hit testing, scroll geometry, observers.
Idle wakeups/min with defaults + Herdr: ~60 (AppleScript) + 12 (Herdr) + 6 (ps) + 2 + 4 + 3.
