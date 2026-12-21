# Capture-mode privacy audit (2026-12-14)

Scope: every place the app reads machine or user state, and whether `CaptureMode.isOn` (`NOTCHDECK_CAPTURE=1`, Debug only) stops it. "Gated" means capture mode never reads the real source. Rows marked **fixed here** were ungated before this branch.

| Source | file:line | Gated? | What capture mode shows |
|---|---|---|---|
| lsof listening ports | Views/Settings/ListeningPorts.swift:61 | fixed here | 3000 node, 5173 vite, 8080 api-server; lsof never runs |
| Claude usage (keychain, OAuth, usage API, headers fallback) | Services/ClaudeUsageService.swift (applyCaptureSample), AppDelegate.swift:166 | fixed here | Sample 5-hour 38% and weekly 21% limits; no polling, keychain or network |
| Claude extra accounts' usage services | Services/ClaudeUsageServices.swift:58 | fixed here | Sample limits (61% / 33%); not polled |
| Codex usage (auth file, usage API) | Services/CodexUsageService.swift (applyCaptureSample), AppDelegate.swift:166 | fixed here | Sample 5-hour 27% and weekly 14% limits |
| Devin usage (sessions.db) | Services/DevinUsageService.swift:60 | fixed here (not started) | No Devin data; startPolling and cost store not run |
| Antigravity usage (statusline relay files) | Services/Antigravity/AntigravityUsageStore.swift:151,164,180 | fixed here | Not connected; nothing read |
| Cost scans of ~/.claude/projects, ~/.codex sessions, devin db, cost caches and ledgers, pricing fetch | Services/Cost/CostHistoryStore.swift:284 | fixed here | Deterministic 60-day sample history, in memory, no cache/ledger/network |
| Agent Hours (transcript scan) | Views/UsageDetailView.swift:589 | fixed here | Sample 7-day grid via `AgentHoursReport` |
| Claude account list | Services/ClaudeAccountStore.swift:76,91 | yes | `~/.claude` and `~/.claude-team` sample profiles; cost stores now get sample data |
| Screens / screenshot folder (Spotlight query) | Clips/ClipStore.swift:104 | yes (never started before) | Six generated gradients; now started in capture mode via Services/SectionServices.swift:19 |
| Focus run restored from preferences, Live ears setting | Services/AttentionPolicy.swift (context), Core/CaptureMode.swift (neutral) | fixed here | Focus never holds finishes, live ears off, unless `NOTCHDECK_FOCUS=1` / `NOTCHDECK_LIVE_EARS=1` |
| Hook health probes (hook files, python3, xcode-select) | Services/HookHealthService.swift:109,125 | fixed here | No hook health rows; no process spawned |
| Claude config folder resolution (may spawn the claude CLI) | Services/ClaudeIntegration.swift:45 | fixed here | Skipped |
| Local services polling (URLSession to watched URLs) | Services/LocalServiceMonitor.swift:70 | fixed here | No polling (list is empty in default prefs anyway) |
| Running music apps (NSRunningApplication) | Views/Music/MusicView.swift:370 | fixed here | None reported |
| Focused terminal pane (tmux, iTerm, herdr queries) | Services/FocusedPane.swift:66 | fixed here | Never asked |
| MCP install command (build path, home folder) | Views/ClaudeAccountSettingsView.swift:79,82 | fixed here | /Applications/Notchfly.app and /Users/sample |
| Now playing (MediaRemote adapter, AppleScript, artwork URLSession) | Services/NowPlaying/NowPlayingService.swift:40 | yes | Nothing, or the sample backend with `NOTCHDECK_MEDIA_SAMPLE=1` |
| Process discovery (ps, ~/.claude activity) | Services/SectionServices.swift:12,30 | yes | Not started |
| Herdr polling | AppDelegate.swift:58 | yes | Not started |
| Clipboard history / Rewrite clipboard (NSPasteboard) | Ask/ClipboardHistory.swift:30, Ask/AskStore.swift:65,127 | yes | Sample text |
| Calendar and Reminders (EventKit) | Planner/PlannerStore.swift:600 (sample at ~110) | yes | Sample events and tasks; only the authorization status class is read |
| Saved sessions, approvals log | AppDelegate.swift:52, Services/PermissionPolicy.swift:405 | yes | Start empty, never saved |
| Hook, Codex and Devin installers (~/.claude*, ~/.codex, ~/.config) | Services/HookInstaller.swift:38,63,72,79; CodexHookInstaller.swift:37; DevinHookInstaller.swift:45; AppDelegate.swift:156 | yes | Nothing read or written |
| Setup first-run detection | AppDelegate.swift:28 | yes | Skipped; `NOTCHDECK_SETUP=1` shows setup |
| Hook socket | Services/SocketServer.swift (`NOTCHDECK_SOCKET`) | yes (by script) | Private capture socket; only fixtures reach it |
| Session transcript readers (name, last prompt, conversation parser, file watchers) | Services/ClaudeSessionNameReader.swift, ClaudeLastPromptReader.swift, ConversationParser.swift:44, LazyNotchStateMachine.swift:345 | not by mode | Keyed by fixture session id and cwd; fixtures use `/Users/sample/projects/...`, so nothing real matches |
| Git branch / PR lookups (git, gh) | Services/GitBranchReader.swift, GitPullRequestResolver.swift:209 | not by mode | Run in the fixture cwd, which does not exist |
| Frontmost app (NSWorkspace) | Services/TerminalFocusDetector.swift:31, NotchPanelManager.swift:225 | not by mode | Used only for sound/fullscreen logic, never displayed |
| Fullscreen detection (CGWindowList) | Services/DisplayPolicy.swift:93 | not by mode | Used only to hide the notch; never displayed |
| Launch at login (SMAppService), accessibility flags | Views/SettingsGeneralView.swift:12, Theme/ThemeStore.swift:63 | not by mode | Shows the machine's toggle state, no personal data |
| Setup page app detection (Codex installed) | Views/SetupView.swift:375, Services/SetupState.swift | not by mode | `setup.png` shows which agents this Mac has; no names or paths |
| User-initiated actions: jump to terminal, AppleScript, tmux/wezterm/herdr, Claude ask runner, copy buttons, open in Finder | Services/TerminalBackends.swift, Ask/ClaudeAskRunner+Live.swift, Views/* | not by mode | Only on a click; the capture script never clicks |
| Sound playback on finish and needs-you | Services/SoundService.swift | not by mode | Plays the selected sound; not data |

## Residual risks
- Settings pages that show this Mac's launch-at-login state or whether Codex is installed are machine state, not personal data. Treat as acceptable.
- `scripts/fire_state.sh` fixtures still use sample project names sample-frames, project-a, sample-agents and handshake. Confirm they are not real client or project names.
