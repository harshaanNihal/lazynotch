# Notchfly feature inventory (2026-12-17)

Source: `../lazynotch-shots-island`, branch `polish/shots-island`, v0.20.1 (`MARKETING_VERSION` in `lazynotch/lazynotch.xcodeproj/project.pbxproj`), bundle id `com.lazynotch.app`, ~65k lines of Swift in `lazynotch/lazynotch`, 187 test files (~41k lines) in `lazynotch/Tests`. Read alongside `PRODUCT.md`, `DESIGN.md`, `README.md`. All paths below are relative to `lazynotch/lazynotch/` unless they start with `/` or name a repo-root doc. Findings come from reading the code; nothing was run. Where I inferred rather than read, it says so.

Entry point: `lazyNotchApp.swift` (`@main NotchDeckMain`). With `--mcp` on the command line the binary becomes the MCP stdio bridge and exits (`MCP/MCPBridge.swift`); otherwise it starts the SwiftUI app with an `.accessory` activation policy (no Dock icon, `LSUIElement`). There is no Settings window: Settings is a page inside the panel.

---

## 1. Surfaces

### 1.1 Closed notch and ears
Files: `NotchContentView.swift`, `NotchPanel.swift`, `NotchShape.swift`, `NSScreen+Notch.swift`, `Core/NotchHitTestView.swift`, `Models/EarModel.swift`, `Views/Ears/*`, `Views/AgendaEar.swift`, `Services/EarReadout.swift`, `Views/Signatures/*`, `Views/NotchWakeGlow.swift`.

A borderless `NotchPanel` (full screen width, anchored to the top) draws the black notch band. `NotchPanelManager` (`Services/NotchPanelManager.swift`) owns geometry, hover, pin, island and expand state. `ScreenSelector` (`Core/ScreenSelector.swift`) picks the display. Non-notch screens get an optional "pill" (`usePillOnNotchlessScreens`, off by default).

What the closed notch shows (priority from `Views/Island/ClosedNotchMode.swift`): needs-you, then Focus, then music playing, then the two configurable slots.
- **Slots:** left and right ear each pick one of `latest` agent creature, `ring` (usage ring), `line` (usage line), `agenda` (focus plus next meeting), `claude`/`codex`/`devin` sprite, or `nothing` (`Models/NotchSlotContent.swift`; defaults left=latest, right=ring). Conflicts are auto-resolved.
- **Creature ears:** one glowing creature (or optional mascot) per agent. Moods: working, idle, sleeping, compacting, waiting (`Models/PetMood.swift`). A waiting agent's creature is forced into an ear (D1 rule in `EarModel`).
- **Roll call dots:** the rest of the fleet as small mood-coloured dots beside the lead creature (`Views/Signatures/RollCallDots.swift`); count badge when 2+ agents wait.
- **Live ears (off by default):** a project name on the left and a status word on the right ("needs you", "done", "failed", or the ask such as "Allow Bash?"; `Services/EarReadout.swift`, `Views/Ears/EarReadoutOverlay.swift`). Preview button in Settings > Alerts.
- **Agenda ear:** running focus timer, or an imminent meeting, else a paused or just-finished focus (`Views/AgendaEar.swift`).
- **Usage ring / line:** the tightest fresh quota window across providers; click opens the Usage page on that provider (`Views/Components/UsageRingView.swift`, `UsageLineView.swift`).
- **Wake glow:** one lime bloom at launch (`Views/NotchWakeGlow.swift`); **needs-you leak:** amber light under the ear when an agent starts waiting with the panel closed, Night theme only (`Views/Signatures/NotchNeedsYouLeak.swift`).
- **Signal pills:** local-script messages (section 4) (`Services/SignalStore.swift`, `SignalPills`).
- User actions: click opens the panel (or the island player when music shows); hover expands only from the middle of the notch (setting `expandOnHover`, off by default; ears are buttons and do not open on hover); click on a creature selects that session; Esc/Cmd-W collapse; a "hide in fullscreen" option (`hideInFullscreen`, off) uses `Services/DisplayPolicy.swift` (CGWindowList to detect fullscreen; the notch returns for needs-you; held finishes replay when fullscreen ends via `AttentionDelivery`).

### 1.2 Island (compact player / focus)
Files: `Views/Island/IslandEars.swift`, `IslandPlayerView.swift`, `IslandProgressLine.swift`, `PanelPresentation.swift`.
- While music plays the closed notch grows ears: album art on the left, a synth-style 5-bar visualiser on the right, thin progress line along the band outline. During Focus the ears show the focus creature and a mm:ss countdown, with a draining line.
- A direct click while music shows opens the **island player**: a compact card under the notch with art, title, scrubber and Prev/Play-Pause/Next (`IslandPlayerView.swift`). Space toggles play/pause while it has the keyboard (`NotchPanel.swift`). Needs-you folds the island back to the needs-you ears. Pin keeps it open. Toggles: `showNowPlayingInNotch`, `showFocusInNotch` (both default on).
- Tint comes from the artwork (`Services/NowPlaying/ArtworkTint.swift`, `ArtworkCache.swift`).

### 1.3 Edge glow
Files: `Views/EdgeGlow/EdgeGlowController.swift`, `EdgeGlowSettings.swift`, `EdgeGlowSettingsView.swift`, `Theme/EdgeGlowPalette.swift`, `Services/AttentionPolicy.swift`.
Siri-style light pouring from the notch along the notch outline, the menu bar's lower edge, or the full screen edge, drawn in Core Animation panels that exist only for the burst. **Off by default** (`EdgeGlowSettings.enabled = false`; defaults `onNeedsYou=true`, `onFinished=false`, `onFailed=false`). Settings: triggers (needs you / finishes / fails), "only when sounds are muted", areas, colour preset (mood/spectrum/...), intensity, thickness, duration, all screens, Preview. `AttentionPolicy` decides whether to interrupt; "stay quiet in pane" (`stayQuietInPane`, default on) turns the glow into a quiet dip when the agent's own terminal pane is frontmost (`Services/FocusedPane.swift`). Rate-limited. Legacy `edgeFlashEnabled` key is migrated.

### 1.4 Expanded panel
Files: `Views/ExpandedPanelView.swift`, `Views/PanelHeaderBar.swift`, `Views/PanelPageTabs.swift`, `Models/PanelRoute.swift`, `Views/PanelUsageFooter.swift`.
- Header: Back (Cmd-[, when a sub-page is open), Mute toggle (notification sounds), Pin ("keep the panel open"), Settings gear (Cmd-,), Close (Esc).
- Route model (`PanelRoute`): `fleet`, `session`, `hookless(memberId)`, `aux(AuxPage)`, `usage(request, over:)`, `settings(path, over:)`.
- Tabs (`PanelPageTabs`): Fleet, Day, Music, Screens, and one prompt tab named Rewrite or Dispatch. Control-1..5 jump to them in fixed order; Left/Right arrows move along visible tabs; Cmd-1..9 stay with Rewrite chips and Day sections. Tabs for disabled sections vanish. Panel size: automatic / sizes via `expandedPanelScale` (`Models/ExpandedPanelScale.swift`).
- Footer: main usage bar for the provider of the session in view (period session/weekly via `mainUsageBarPeriod`), with retry/reconnect states (`Views/SharedUsageBarState.swift`).
- Keyboard focus policy: `keyboardFocusWhenOpened` = when I open it (default) / never / always; automatic and hover opens never take focus.

### 1.5 Panel pages

**Fleet** (`Views/Fleet/*`, `Views/GlowPetView.swift`, `Views/SessionListView.swift`, `SessionRowView.swift`)
- **Flock strip:** every live agent as a creature on one baseline (needs-you larger and raised), with a time capsule under it (plan steps segment it), collision threads, pagination dots (`FlockStrip.swift`, `FlockRoster.swift`). Sources are hooked sessions, Herdr-only agents, and discovered processes (section 2).
- **Session feed** (`SessionFeedView.swift`): header (project, provider, elapsed, branch and PR chips, session name), activity rows (tool calls with status glyphs, file chips, assistant text, user prompt bubble with image attachments), context-window usage bar (`UI/ContextUsageViews.swift`), plan progress, prompt-cache warm countdown (`Services/Guardrails.swift`), running subagent helpers, touched-file diff peek (`Models/DiffPeek.swift`).
- **Permission and question cards** (`UI/QuestionPromptView.swift`): approve / allow-and-remember / deny, numbered option keys, Cmd-Return approve, Cmd-Delete deny, Shift-Cmd-Return approve-all-safe, plan preview for ExitPlanMode, diff preview for edits, free-text answers (`UI/InlineAnswerTextField.swift`).
- **Reply field** (`Views/AgentReplyField.swift`): types a line into the agent's pane (Cmd-R focuses it); only for Herdr, tmux and WezTerm targets.
- **Banners:** collision (two agents editing the same file or tree, `CollisionBanner`), hook-broken with Reconnect (`HookBrokenBanner`), Focus-held finishes pill (`QuietFocus`), empty state with a sleeping creature, music strip (`FleetMusicStrip`).
- **Hookless agent detail** (`Views/HooklessAgentDetailView.swift`): for agents found without hooks; activity only if the user opted into reading session files.
- Jump to terminal: Cmd-J or click (`Services/TerminalJumpService.swift`).

**Usage page** (`Views/UsageDetailView.swift`, `Views/UsageBarView.swift`, `UsageRows.swift`, `Views/Cost/*`): tabs per provider plus "All" (Antigravity tab when connected); limit windows with reset times and pace projection ("Guardrails" linear fit over 15 min, `Services/Guardrails.swift`); per-account Claude rows; cost dashboard with range tabs (7d/30d/month/all time), per-day hover and arrow-step, per-model stacks; Agent hours grid, 7 days by hour (`Models/AgentHours.swift`, `Views/Cost/AgentHoursView.swift`).

**Day** (`Planner/*`, route `.aux(.planner)`; Day/Focus/Notes switch with Cmd-1/2/3)
- *Today:* headline (event in progress / up next / clear), all-day line, timeline interleaving timed events and timed reminders, "Anytime" group, tomorrow's events after the day empties, task checkbox, add task with natural-language date (`Planner/TaskPhrase.swift`), "move unfinished to tomorrow" (skips repeating reminders), open in Calendar/Reminders, day strip with hover time (`DayStripView.swift`).
- *Focus:* start/pause/resume/reset timer, focus and break kinds, firefly dial, session river bar of today's runs, state persisted across relaunch, per-day history (`Planner/FocusTimer.swift`).
- *Notes:* plain markdown at `~/Library/Application Support/lazyNotch/planner-notes.md` (`Planner/PlannerNotes.swift`); "→" lines create linked Reminders (tick shows when done); Cmd-Shift-Return turns a line into a new Claude Dispatch task ("⇢").

**Music** (`Views/Music/MusicView.swift`): artwork backdrop, scrubber, transport, source label ("Playing in Chrome") with a switch between system source and Music/Spotify, permission nudge when Automation is refused.

**Screens** (`Clips/*`, off by default): newest screenshots from the macOS screenshot folder, list or grid layout, click to copy, drag into a terminal, Quick Look, hide per session, and hand-off: drop on a creature or pick one from a menu to type the file path into that agent's prompt (`Clips/ScreenHandoff.swift`; never while the agent is on a question).

**Rewrite / Dispatch** (`Ask/*`, `Views/DispatchView.swift`, `Views/DispatchStore.swift`): one prompt line.
- *Rewrite* (off by default): runs `claude -p --model haiku` on the clipboard text with built-in chips (Fix grammar, Clearer, Shorter, Formal, Bullets, Markdown), user chips from `rewrite-actions.json`, a follow-up chat, word-diff "Changes" pill (hold Option), copy result (Cmd-Shift-C), clipboard history entries Cmd-1..9 (`Ask/ClipboardHistory.swift`, in memory only).
- `>` commands typed in the line: `> task <text>` (Reminder), `> focus <minutes>`, `> open <url>` (`Ask/AskAction.swift`).
- *Dispatch* (on by default but needs Herdr or tmux): `> agent` or the Agent chip starts a Claude agent in a new Herdr tab or tmux window, with folder chip (live agents' folders then recent), profile chip, optional git worktree, step-by-step launch line, and the new session flies into the flock when its first hook event arrives.

### 1.6 Settings pages (`Views/PanelSettingsView.swift` and siblings; route `.settings([SettingsScreen])`)
Root groups: App (General, Appearance, Alerts, Sections), Connections (Providers, Live Claude quota, per-account rows), Agents & data (Local services, Approval history, What Notchfly touches), plus Run setup again, version, Quit.
- **General** (`SettingsGeneralView.swift`): global shortcuts (toggle panel, Rewrite, next agent waiting), advance-to-next-waiting after answering, key hints on cards, double-tap modifier open (needs Accessibility), keyboard-focus mode, expand on hover, show hookless agents, launch at login (`SMAppService`), menu-bar item, keep Mac awake while agents work, retire sleeping sessions after N, screen picker.
- **Sections:** Day, Music, Screens, Rewrite, Dispatch toggles.
- **Appearance** (`SettingsAppearanceView.swift`): Theme (six packs + Customize + chart palette, `ThemesSettingsView.swift`, `Theme/*`), Agent mascots (`Mascots/MascotSettingsView.swift`), Git branch and PR labels, hide in fullscreen, ears when idle, Now Playing / Focus in the notch, notch-less screen pill, panel size, main usage bar, left/right ear content with live preview (`Views/Settings/ClosedNotchPreview.swift`).
- **Alerts** (`SettingsAlertsView.swift`): sound picker with custom imported sounds (`Views/Components/SoundPickerView.swift`), hold finished sounds during Focus, stay quiet in pane, one-time wait reminder (3/5/10 min), Live ears, Edge glow sub-screen.
- **Providers:** hook install/health per provider, Codex hook approval walk-through (`Views/CodexHookSetupView.swift`), Antigravity statusline connect, live quota switches, Claude account list; per-account screen (`ClaudeAccountSettingsView.swift`): name, colour, folder, "Never touch", MCP add/remove command copy.
- **Local services** (`LocalServicesSettingsView.swift`): watched URLs and suggested listening ports.
- **Approval history** (`ApprovalsSettingsView.swift`): 24-hour decision strip and list read from `approvals.jsonl`; Reveal in Finder.
- **Privacy / What Notchfly touches** (`PrivacySettingsView.swift`): each data source with its own switch, a ledger of last network contact per host (`Services/NetworkReceipts.swift`), files written, and full Uninstall (`Services/Uninstaller.swift`).

### 1.7 Setup (first run)
`Views/SetupView.swift`, `Services/SetupState.swift`, `Views/Settings/SetupHookTest.swift`. Numbered steps: pick detected agent CLIs and see exactly which config lines will be written; Connect; per-agent creature stays asleep until the first real hook event lands; "Send a test" runs the installed hook script and waits for its event through the socket; choose sections; finish. First-run skip turns all hooks off. Re-runnable from Settings. Opens itself 2 s after launch (`AppDelegate.swift`). Debug-only env switches (`NOTCHDECK_SETUP`, `NOTCHDECK_OPEN`, `NOTCHDECK_DEMO`, ...) seed captures; `CaptureMode` (`Core/CaptureMode.swift`) is `#if DEBUG` and always false in Release.

---

## 2. Agent integration

### 2.1 Providers (`Models/AgentProvider.swift`, `Services/ProviderIntegration.swift`)
| Provider | Hooks | Permission prompts in notch | Transcript parsed | Usage source | Notes |
|---|---|---|---|---|---|
| Claude | yes, 10 events | yes | `claudeJSONL` | Anthropic OAuth usage API via Keychain login, with a "headers fallback" inference request | multi-account via `CLAUDE_CONFIG_DIR`, per-account "Never touch" |
| Codex | yes, 3 events (SessionStart, UserPromptSubmit, Stop) | no | `codexRollout` | `chatgpt.com/backend-api/wham/usage` using `~/.codex/auth.json` | thread title, archive and compaction signal read from Codex SQLite; permission mode read from transcript; CLI or Desktop origin |
| Devin | yes, 6 events | no | none | reads the Devin desktop app's `state.vscdb` (windsurfAuthStatus proto) | refreshes usage at turn end |
| Antigravity | none | no | none | statusline relay script samples | usage and cost display only; the app never normalises an envelope for it |

Adding a provider is one `ProviderIntegration` conformance (`Models/AgentProvider.swift` comment). Other CLIs (gemini, opencode, aider, cursor-agent, amp, goose, qwen) appear only through process discovery (below). Hook files: Claude `settings.json` per profile (`Services/HookInstaller.swift`), Codex `~/.codex/hooks.json` plus `features.hooks=true` in `config.toml` (`CodexHookInstaller.swift`), Devin `~/.config/devin/config.json` and a hooks folder (`DevinHookInstaller.swift`). Writes are atomic, symlink-aware, keep a `.lazynotch-bak` of the first overwritten file, and refuse to touch invalid JSON (`Services/HookFile.swift`, `HookConfigJSON.swift`). Hooks are bundled shell scripts (`Resources/lazynotch-hook.sh`, `lazynotch-codex-hook.sh`, `lazynotch-devin-hook.sh`) that run `/usr/bin/python3 -I`; without Xcode Command Line Tools the hooks cannot run and `HookHealthService` says so.

### 2.2 How events arrive
1. **Hooks to Unix socket (primary).** The hook script builds a JSON envelope (`AgentHookEnvelope`, `Models/HookEvent.swift`: provider, session_id, transcript_path, cwd, event, tool, tool_input trimmed to 2000 chars, tool_use_id, user_prompt, permission_mode, permission_suggestions, interactive flag, claude/codex/devin pid, `claude_config_dir`, `herdr_pane_id`, a `terminal` env map: TERM_PROGRAM, TMUX, TMUX_PANE, ITERM_SESSION_ID, KITTY_*, WEZTERM_*, Terminal.app tty; agent_id/agent_type for subagents) and sends it to `~/Library/Application Support/lazyNotch/lazynotch.sock` (fallback `~/.lazynotch/lazynotch.sock` if the path is too long). `Services/SocketServer.swift`: mode 0600 in a 0700 folder, 8 MB payload cap, 3 s read deadline, arrival-order gate so events apply in order, stale-socket detection. `IntegrationCoordinator` hands normalised `AgentObservation`s to `LazyNotchStateMachine`.
2. **Transcript tailing.** `Services/ConversationParser.swift` incrementally reads the Claude JSONL or Codex rollout, driven by a file-system watcher per session (`LazyNotchStateMachine.fileWatchers`). It yields assistant messages, interrupts, fast-mode, context-token usage, and plan events.
3. **Process discovery (no hooks).** `Services/ProcessDiscoveryService.swift` scans every 10 s (`sysctl`/`ps`, CPU delta for busy/idle, tty required) for `claude, codex, gemini, opencode, aider, cursor-agent, amp, goose, qwen`; also reads only the `CLAUDE_CONFIG_DIR` from a process's args. A tty-less `claude` is accepted under an Orca launcher parent. `AgentRoster` de-duplicates against hooked sessions and Herdr panes. Optional deeper read (`readHooklessAgentActivity`, default off): `<configDir>/sessions/<pid>.json` and the transcript tail (`Services/HooklessAgentActivity.swift`), never `sessions/*.key`.
4. **Herdr.** `Services/HerdrService.swift` polls `herdr agent list` and exposes pane focus, send-prompt and tab creation; the hook script forwards `HERDR_PANE_ID` so a click focuses the exact pane. Herdr is how Antigravity-type agents surface per PRODUCT.md, but the code just surfaces any Herdr agent kind.
5. **tmux and other terminals.** `Services/TerminalBackends.swift`: jump and send for Herdr, tmux (`%pane` via socket), kitty (`kitten @`), WezTerm (`wezterm cli`), iTerm2 (AppleScript session id), Terminal.app (AppleScript tty), else app-only activation. `supportsReply` is true only for Herdr, tmux, WezTerm. `TmuxService` also does Dispatch. A fixed list of ~22 terminal and IDE bundle ids (Ghostty, Warp, Alacritty, Hyper, Rio, Tabby, Wave, VS Code, Cursor, Windsurf, Zed, JetBrains, T3 Code, ...) in `Services/TerminalFocusDetector.swift` is used for focus detection and app-level jump.
6. **Restore.** `SessionPersistence` saves `sessions.json` (identity and runtime only, never prompt text), 0600, atomic; a corrupt file moves to `.bad`.

### 2.3 State tracked per session (`Models/SessionData.swift`, `SessionLifecycle.swift`, `Services/SessionReducer.swift`, `SessionStore.swift`)
Provider, raw session id, cwd and derived project name, start time, interactive flag, task state (idle/working/waiting/sleeping/compacting), `waitingSince`, turn start/end, clean-turn streak (feeds mascot emotion), last 20 activity events, last 10 assistant messages, last 5 answers, last user prompt (2000 chars) with attachment flags and image thumbnails, permission mode, pending questions with response context, touched files (cap 200), running helper/subagent set, plan tracker (TodoWrite, Codex `update_plan`, TaskCreate/Update; Devin `todo_write`), process id plus start time (pid reuse check), Codex origin, Herdr pane, terminal env map, Claude config dir/account, context tokens vs window, fast mode, git branch and PR (`Services/GitBranchReader.swift`, `GitPullRequestResolver.swift` via `gh`), Claude session name (`ClaudeSessionNameReader`), Codex title and archived flag, host bundle id, diff summary (`MergeGuard`). Sleep after 300 s quiet, retired after a configurable age; exits detected by monitoring the process every 2 s.

### 2.4 Permission and approval flows
- Claude's `PermissionRequest` hook holds the connection open (the script waits up to 290 s, the app times out at 285 s) and the answer JSON is written back on the same socket (`Services/HookInteraction.swift`, `SessionStore+Approvals.swift`). Waiting is skipped for non-interactive (`-p/--print`) runs, detected from the process table. Decisions: allow once, allow and remember (writes back Claude's own `permission_suggestions`, shown as local/project/user scope), deny.
- Risk classifier (`Services/PermissionPolicy.swift`): `safe | review | danger` from tool, command and paths (danger strings such as `rm -rf`, `sudo`, `| sh`, force-push, `.ssh`, `.aws`; writes outside cwd; symlink-resolved path checks). Dangerous requests need an armed second press. "Approve all safe" only covers read-only requests.
- `AskUserQuestion` answers (options or free text) are returned as the hook response; `ExitPlanMode` shows the plan.
- Every decision is appended to `approvals.jsonl` (`ApprovalLog`, size-capped) and read back in Settings > Approval history.
- Codex and Devin have no notch-side approvals.

### 2.5 Attention
`Services/AttentionPolicy.swift` is the one place deciding whether to interrupt (never opens the panel). Devices: sound (per-session cooldown, `SoundService`), edge glow, ear readout, `AttentionAnnouncer` (groups bursts of 3+ within 2 s, 10 s per-session cooldown), one-time wait reminder (`WaitReminder`), Focus hold (`QuietFocus`: finished sounds held during a Focus run and released as one chime plus a summary pill), fullscreen hold, quiet-in-pane (`FocusedPane`: Herdr flag, tmux `display-message`, kitty `@ ls`, WezTerm `list-clients`, iTerm and Terminal AppleScript). "Next agent waiting" shortcut cycles waiting sessions; double-tap ⌃/⌥ does the same or just opens (`Services/ModifierDoubleTap.swift`).

### 2.6 Usage, cost and limits
- **Live quota** (all opt-in with a disclosure, `Services/ClaudeUsageService.swift`, `ClaudeUsageServices.swift`, `CodexUsageService.swift`, `DevinUsageService.swift`, `Antigravity/AntigravityUsageStore.swift`): 5-hour and weekly windows, plan name, extra-usage observation, back-off on 429, resume triggers after sleep or new prompts, optional Claude account profile fetch (`api.anthropic.com/api/oauth/profile`).
- **Cost from local logs** (`Services/Cost/*`): resumable scans of Claude `projects/*.jsonl`, Codex sessions (including archived), Devin, Antigravity relay samples; priced from bundled fallbacks (`Resources/*-pricing-fallback.json`) refreshed from `models.dev/api.json`; persisted ledger (`CostLedger`, `CostHistoryStore`, `Application Support/NotchDeck/CostLedger`); per-account Claude spend. Antigravity is token-based with an estimated API price.
- **Pace and cache:** projected minutes to 100% from recent samples; prompt-cache warm countdown.
- **Keep awake** (`Services/KeepAwake.swift`): `ProcessInfo.beginActivity` while a session works (monitored pid counts through silent builds); display sleep still allowed.

### 2.7 Dispatch
Described in 1.5. Backend: Herdr (`tab create`, `agent start --kind claude`, `agent prompt`) or tmux window (`TerminalBackends.swift`, `TmuxService.dispatch`). Starts **Claude only**. Profile restricted to accounts Notchfly is on for and not "Never touch". Optional worktree on a `notchdeck/`-prefixed branch (`MergeGuard.branchPrefix`); a failed launch leaves the worktree and names it. Used by the Rewrite/Dispatch line, Day notes ("⇢") and nothing else (no URL or Shortcuts entry point to dispatch).

---

## 3. Personal and ambient features

| Area | What it does | Files |
|---|---|---|
| Calendar | Today's and tomorrow's events (EventKit), headline, timeline, day strip, imminent-meeting agenda ear, open in Calendar | `Planner/PlannerStore.swift`, `DayHeadline.swift`, `TodayTimeline.swift`, `TomorrowAgenda.swift`, `Views/AgendaEar.swift` |
| Reminders | Read open reminders, add task with NL date, tick complete, roll unfinished to tomorrow, notes "→" links | `Planner/PlannerStore.swift`, `TaskPhrase.swift`, `PlannerNotes.swift` |
| Focus | Timer with focus/break kinds, persisted, creature dial, session river, notch island countdown, holds agent finish sounds | `Planner/FocusTimer.swift`, `PlannerFocusView.swift`, `Services/QuietFocus.swift` |
| Notes | One markdown scratch file, linked reminders, send line to agent | `Planner/PlannerNotes*.swift`, `NotesTextView.swift` |
| Music | System-wide Now Playing through the bundled `mediaremote-adapter` (perl + framework, killed with the app by `notchfly-adapter-guard.pl`), AppleScript fallback for Music and Spotify, transport and scrubber, artwork cache and tint | `Services/NowPlaying/*`, `Views/Music/MusicView.swift`, `Resources/MediaRemoteAdapter.bin`, `mediaremote-adapter.pl` |
| Screens | Spotlight query on the screenshot folder, thumbnails, Quick Look, hand-off to agents | `Clips/*` |
| Rewrite | `claude -p --model haiku` in a clean environment (only proxy/CA/provider vars inherited), streamed reply, chips, diff, history | `Ask/*` |
| Clipboard | 1 s poll, in memory only, skips password-manager types; only runs while Rewrite is on | `Ask/ClipboardHistory.swift` |
| Local services | Watch http(s) URLs every 30 s, up-to-down transition plays alert sound; light row on Fleet; port suggestions from `lsof` | `Services/LocalServiceMonitor.swift`, `Views/LocalServiceLightsView.swift`, `Views/Settings/ListeningPorts.swift` |
| Keep-awake | See 2.6 | `Services/KeepAwake.swift` |
| Signals | Any local script pushes a pill (title, detail, url, level) | `Services/SignalStore.swift` |
| Git | Branch and PR chip per session (`gh`) | `Services/GitBranchReader.swift`, `GitPullRequestResolver.swift` |
| Collision guard | Detects two sessions writing the same file in 15 min; creates worktrees | `Services/MergeGuard.swift`, `Views/Fleet/CollisionBanner.swift` |
| Sounds and haptics | Built-in system sounds, import custom sounds, mute, haptic taps | `Models/NotificationSound.swift`, `Services/SoundService.swift`, `HapticService.swift` |
| Themes and mascots | Six packs (Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern), per-element overrides, chart palette; optional mascots (Claude, Codex, Devin pixel art; Go gopher pixel/2-bit, Ferris, Bot, Owl) per agent slot | `Theme/*`, `Mascots/*` |
| Localisation | en, ja, ko, vi, zh-Hans, zh-Hant, ~1213 keys | `Localizable.xcstrings`, `InfoPlist.xcstrings` |

---

## 4. Extension points

- **Unix socket** `~/Library/Application Support/lazyNotch/lazynotch.sock` (0600, user-only folder). One JSON object per connection, three shapes:
  1. Hook envelope (agent events).
  2. `{"signal":{title, detail, url, level}}` puts a pill in the notch and plays the alert sound (`Services/SignalStore.swift`, documented in `../lazynotch-shots-island/README.md`). **Not gated by the Agent tools switch.** URL must be http/https.
  3. `{"mcp":{"tool":..., "arguments":{...}}}`: gated by `agentToolsEnabled` (default off), 10 calls/min per tool for notify and add_task, 5 s response timeout (`MCP/MCPRequestHandler.swift`).
- **MCP bridge:** `notchfly --mcp` is a JSON-RPC stdio server (protocol 2024-11-05, 2025-03-26, 2025-06-18) forwarding to the socket (`MCP/MCPBridge.swift`). Four tools only (`MCP/MCPTools.swift`): `notify`, `add_task` (Apple Reminders, NL dates), `today` (events and due tasks summary), `focus_status`. Install: Settings > Providers > Claude account shows `claude mcp add --scope user notchdeck -- <app>/Contents/MacOS/lazynotch --mcp` and the remove command (`MCP/MCPInstallCommand.swift`); only for Claude accounts, not available from a translocated app. Server name still `notchdeck`.
- **App Intents / Shortcuts** (`Intents/NotchDeckIntents.swift`): Add task, Start focus (minutes), End focus, What's on today (returns string), Which agents need me (returns string). Siri phrases registered for each. Nothing for approvals, dispatch, music, or session control.
- **URL schemes:** none. No `CFBundleURLTypes`, no `onOpenURL`, no `application(_:open:)` handler in the source. (Reopening the app from Finder or Spotlight expands the panel.)
- **Global shortcuts** (Carbon hot keys, `Services/GlobalShortcutService.swift`): toggle panel, Rewrite (opens Ask with clipboard loaded), next agent waiting. **All unset until the user records one** (`Core/AppSettings.swift`). Optional double-tap of Control or Option (needs Accessibility, `Services/ModifierDoubleTap.swift`). In-panel keys: Esc, Cmd-W, Cmd-[, Cmd-, , Cmd-J, Cmd-R, Cmd-Return, Cmd-Delete, Shift-Cmd-Return, Control-1..5, Up/Down session switch, 1..9 option answers, Cmd-1..9, Cmd-Shift-C, Space on island.
- **Menu bar item** (`Services/MenuBarController.swift`): optional (default off): Open Notchfly, Settings, Quit. Template SF Symbol; no status or agent info in it.
- **CLI:** only `--mcp`. No command-line control of the running app.
- **Hook scripts** are a de facto API: any program can emit an envelope with `provider` claude|codex|devin and a session id to make a creature appear. Antigravity statusline relay writes `~/.notchdeck/antigravity/samples.jsonl` and `last-status.json`.
- **User config files:** `rewrite-actions.json` (custom chips), `planner-notes.md`, `approvals.jsonl` (read-only history, usable by external tools), `sessions.json`.
- **What external tools can already do:** show a pill, add a Reminder, read today's agenda, read focus state, start/stop focus and list waiting agents (via Shortcuts), appear as an agent via the hook protocol, read the approval log. **They cannot:** read session state or fleet status over MCP/socket, answer a permission request, dispatch an agent, control music, change settings, or subscribe to events.

---

## 5. Data sources and permissions

| Source | Used for | Permission or switch |
|---|---|---|
| `~/.claude*/settings.json`, `projects/**/*.jsonl`, `sessions/<pid>.json` | hooks install, transcripts, cost scan, account discovery | file access (not sandboxed; `com.apple.security.app-sandbox=false` in `lazynotch.entitlements`) |
| `~/.codex/hooks.json`, `config.toml`, `auth.json`, sessions, thread SQLite (via `sqlite3`) | hooks, usage login, cost, thread metadata | file access |
| `~/.config/devin/*`, `~/Library/Application Support/Devin/.../state.vscdb` | Devin hooks, quota | file access |
| `~/.gemini/antigravity-cli/settings.json` (statusLine key only, with backup), `~/.notchdeck/` | Antigravity relay | opt-in connect; needs python3 |
| Keychain items of Claude Code logins (`Services/KeychainManager.swift`) | live Claude quota | opt-in "Live Claude quota" with disclosure; macOS Keychain prompt |
| `ps`, `sysctl KERN_PROCARGS2`, `lsof`, CGWindowList | process discovery, ports, fullscreen detection | none (no Screen Recording use; window list only for bounds); `showHooklessAgents` default on |
| EventKit calendar and reminders | Day, MCP `today`/`add_task`, Intents | `NSCalendars/RemindersFullAccessUsageDescription`, entitlement `personal-information.calendars` |
| Apple Events | iTerm2 and Terminal.app tab jump, Music and Spotify now playing | `NSAppleEventsUsageDescription`, entitlement `automation.apple-events`; `controlTerminalTabs` default on; -1743 denials are tracked and surfaced |
| MediaRemote (private) via bundled perl adapter | system Now Playing | none beyond running `/usr/bin/perl` |
| Accessibility (`AXIsProcessTrusted`) | double-tap modifier open only | opt-in |
| Pasteboard | Rewrite and clipboard history | only while Rewrite is on |
| Screenshot folder (`com.apple.screencapture location`, default Desktop) via `NSMetadataQuery` | Screens | Files & Folders (Desktop) prompt, `NSDesktopFolderUsageDescription`; off by default |
| Network | `api.anthropic.com/api/oauth/usage` and `/oauth/profile`, `api.anthropic.com/v1/messages` (headers fallback), `chatgpt.com/backend-api/wham/usage`, `models.dev/api.json` (pricing), GitHub through the user's `gh`, user's local service URLs, Anthropic through the user's `claude` CLI for Rewrite | each gated by the matching privacy switch; ledger in Settings > Privacy |
| Login item | `SMAppService` | user toggle |
| Screen capture / mic / camera / location | not used | none |

Writes: `Application Support/lazyNotch/` (socket, sounds, approvals.jsonl, sessions.json, planner-notes.md), `NotchDeck/CostLedger/`, `~/Library/Caches/CostUsage/`, UserDefaults `com.lazynotch.app`, agent hook configs, hook scripts. Uninstaller removes all of it and states that it shares a bundle id and folder with upstream lazyNotch.

---

## 6. Notable gaps and half-built features

1. **No default global shortcuts.** PRODUCT.md says Rewrite is "Opt-Cmd-R"; the code registers nothing until the user records one (`Core/AppSettings.swift`, `Services/GlobalShortcutService.swift`). I found no "Opt-Cmd-R" string in the source.
2. **README.md is stale.** It still lists only Claude Code and Codex, with a "Credits"/lazyNotch framing; omits Devin, Antigravity, Herdr, tmux, Day, Music, Screens, Rewrite, Dispatch, MCP, mascots, themes. Its Sparkle-era `../lazynotch-shots-island/docs/appcast.xml` (title "lazyNotch", the original update domain) is still in the repo although Sparkle code is gone.
3. **`site/` still exists** at repo root even though the 2026-12-12 decision (memory) was to remove it; PRODUCT.md calls it a base only.
4. **Rewrite and Screens are off by default**, so out of the box the visible tabs are Fleet, Day, Music, and Dispatch only when Herdr or tmux exists (`Core/AppSettings.swift` `registerDefaults`; commit `9ed71e2`). PRODUCT.md's capabilities list reads as if all are present.
5. **Dispatch starts Claude only**, not Codex, Devin or any other agent (`Services/HerdrService.swift` hard-codes `--kind claude`; tmux path likewise). It needs Herdr or tmux; no plain-terminal launch.
6. **Reply and send are limited** to Herdr, tmux and WezTerm panes (`TerminalTarget.supportsReply`). iTerm2, Terminal.app, kitty, and everything else is jump-only; Screens hand-off shares the same limit.
7. **Approvals only for Claude.** Codex and Devin permission requests are never surfaced (`ProviderCapabilities.permissionPrompts` is true only for Claude); Codex hooks are only three events, so Codex activity depends on transcript tailing. Devin has no transcript parser (`transcriptFormat: nil`): no assistant text or tool feed beyond hook events.
8. **Antigravity has no hooks**: it appears only in usage/cost and as a mascot slot (maps to the gopher). Live agy sessions show only if discovered as a process (`agy` is not in `knownAgentNames`, `gemini` is) or via Herdr.
9. **MCP surface is thin** (4 tools, writes limited to notify and add_task) and is Claude-only to install. Naming is stale: the server is registered as `notchdeck`; migration or rename not done. `MCPRequestHandler` says Agent tools are in "Privacy settings" while the socket's `signal` path bypasses that switch.
10. **No URL scheme, no CLI, no outbound webhooks, no fleet-state API.** Shortcuts expose only five intents. Nothing exposes approvals, dispatch or session control to other tools.
11. **Leftover names:** `NOTCHDECK_*` env vars, `notchdeck/` branch prefix, `NotchDeckShortcuts`, `.notchdeck` folder, `notchDeck*` notifications, `com.lazynotch.app` bundle id (intentional per PRODUCT.md), "lazyNotch" Application Support folder shared with upstream.
12. **Opt-in or off by default features:** edge glow, Live ears, expand on hover, hide in fullscreen, double-tap open, wait reminder, menu-bar item, keep-awake, hookless activity reading, agent tools (MCP), live Claude and Codex quota (fresh installs), mascots (I did not verify the default). Hover-open and fullscreen settings keep the notch quiet by design.
13. **Unverified or assumed in code:** the Antigravity statusline command being run directly vs. through a shell is noted "unverified" (`Antigravity/AntigravityStatusline.swift`); Codex hook trust state can be `.unverified` (`Services/CodexHookStatusService.swift`); Claude "headers fallback" sends a real inference request to read rate-limit headers.
14. **Known `ponytail:` ceilings:** all Claude accounts' dots breathe together (`PanelSettingsView.swift:366`); local-service probes run serially, up to 2 s each (`LocalServiceMonitor.swift:79`); cost log scanning assumes logs only grow (`Models/AgentHours.swift:661`); two Antigravity price tiers only (`AntigravityUsageStore.swift:100`); roster claim dedupes identical (provider, folder) pairs (`AgentRoster.swift:61`).
15. **Shipping gaps from PRODUCT.md:** no signed or notarised build, no auto-update, no App Store path, GPL-3.0 and upstream attribution obligations, own bundle id not chosen. The app is non-sandboxed, which blocks the Mac App Store as designed.
16. **Debug-only code paths** (`#if DEBUG`: capture mode, demo seeding, `NOTCHDECK_*` env hooks, `Services/DebugEarHooks.swift`) are dead in Release by design.
17. Only 4 TODO-style markers exist in source; the codebase is unusually free of half-finished stubs. Quality risk is breadth, not unfinished code.

---

## 7. One-page summary

State key: shipped, partial, flag-off (off by default or opt-in). Paths relative to `lazynotch/lazynotch/`.

| Feature | Files | State |
|---|---|---|
| Closed notch ears, slots, roll call | `NotchContentView.swift`, `Models/EarModel.swift`, `Views/Ears/*` | shipped |
| Live ears (name + status) | `Services/EarReadout.swift` | flag-off |
| Island: music ears, Focus ears, player | `Views/Island/*` | shipped |
| Edge glow | `Views/EdgeGlow/*` | flag-off |
| Expanded panel, tabs, header, footer | `Views/ExpandedPanelView.swift`, `PanelPageTabs.swift` | shipped |
| Fleet flock strip and session feed | `Views/Fleet/*`, `GlowPetView.swift` | shipped |
| Permission and question cards, approve-all-safe | `UI/QuestionPromptView.swift`, `Services/PermissionPolicy.swift`, `SessionStore+Approvals.swift` | shipped (Claude only) |
| Approval history | `Views/ApprovalsSettingsView.swift` | shipped |
| Claude hooks, multi-account | `Services/HookInstaller.swift`, `Resources/lazynotch-hook.sh` | shipped |
| Codex hooks and thread metadata | `Services/CodexHookInstaller.swift`, `CodexThreadSQLite.swift` | shipped, partial (3 events, no approvals) |
| Devin hooks and usage | `Services/DevinHookInstaller.swift`, `DevinUsageReader.swift` | partial (no transcript) |
| Antigravity usage via statusline relay | `Services/Antigravity/*` | partial (usage only, opt-in) |
| Hookless process discovery | `Services/ProcessDiscoveryService.swift` | shipped |
| Hookless activity reading | `Services/HooklessAgentActivity.swift` | flag-off |
| Herdr integration | `Services/HerdrService.swift` | shipped |
| tmux, kitty, WezTerm, iTerm, Terminal jump and reply | `Services/TerminalBackends.swift` | shipped, partial (reply on 3) |
| Dispatch (Herdr tab / tmux window, worktree) | `Views/DispatchStore.swift`, `DispatchView.swift` | shipped (Claude only, needs Herdr/tmux) |
| Usage page, limits, pace | `Views/UsageDetailView.swift`, `Services/Guardrails.swift` | shipped |
| Live quota (Claude / Codex) | `Services/ClaudeUsageService.swift`, `CodexUsageService.swift` | flag-off (opt-in) |
| Cost dashboard and agent hours | `Services/Cost/*`, `Views/Cost/*` | shipped |
| Day: Today, Focus, Notes | `Planner/*` | shipped |
| Music tab and system Now Playing | `Views/Music/*`, `Services/NowPlaying/*` | shipped |
| Screens and agent hand-off | `Clips/*` | shipped, flag-off by default |
| Rewrite, chips, `>` commands, clipboard history | `Ask/*` | shipped, flag-off by default |
| Local service lights | `Services/LocalServiceMonitor.swift` | shipped (user list) |
| Keep Mac awake | `Services/KeepAwake.swift` | flag-off |
| Focus hold of finish sounds | `Services/QuietFocus.swift` | shipped |
| Collision guard, worktrees | `Services/MergeGuard.swift` | shipped |
| Themes (6 packs + Customize), chart palette | `Theme/*` | shipped |
| Mascots add-on | `Mascots/*` | shipped, isolated |
| Sounds, custom sounds, mute | `Services/SoundService.swift`, `Models/NotificationSound.swift` | shipped |
| Global shortcuts (3) and double-tap | `Services/GlobalShortcutService.swift`, `ModifierDoubleTap.swift` | shipped, unset by default |
| Menu bar item | `Services/MenuBarController.swift` | flag-off |
| Socket signals | `Services/SignalStore.swift` | shipped (ungated) |
| MCP bridge (4 tools) | `MCP/*` | shipped, flag-off (Agent tools) |
| App Intents / Shortcuts (5) | `Intents/*` | shipped |
| URL scheme, CLI control, fleet-state API | none | absent |
| Setup wizard and hook test | `Views/SetupView.swift`, `Services/SetupState.swift` | shipped |
| Uninstaller and privacy ledger | `Services/Uninstaller.swift`, `Views/PrivacySettingsView.swift` | shipped |
| Auto-update, signed release | none | absent (Sparkle removed) |
| Localisation (6 locales) | `Localizable.xcstrings` | shipped |
