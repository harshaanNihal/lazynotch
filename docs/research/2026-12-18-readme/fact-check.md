# Fact-check of README draft f1fca73 (branch docs/readme)

Checker: readme-scout (not the writer). Method: awesome-readme stage 5, read-only. Every claim opened against the code in `../lazynotch-readme` (paths below are relative to `lazynotch/lazynotch/` unless stated). Run checks: `gh api repos/harshaanNihal/lazynotch`, one `curl -I` of the repo and issues URL, the README's line-length / punctuation / anchor scan, and a view of `assets/theme-gallery.png`. Nothing else ran: no build, no app launch, no screen capture, no signal sent. "Read" means confirmed by reading only.

## Corrections the writer must apply (wrong or overstated)

| # | README line | Problem | Exact replacement |
|---|---|---|---|
| C1 | 44, 158 (and CONTRIBUTING.md line 9) | `gh api repos/harshaanNihal/lazynotch` returns `private: true`. An anonymous `curl` of the repo and `/issues` returns 404. The clone command and the issue link fail for every reader until the repo is public. | No text change. Lead: make the repo public before merge, or remove the clone URL and issues link. Re-run `curl -sI https://github.com/harshaanNihal/lazynotch` and expect 200. |
| C2 | 88 | "Notchfly installs nothing for it" is wrong once the link is on: `AntigravityStatusline.connect` writes the relay script `~/.notchdeck/agy-statusline.py` and a backup `settings.json.notchdeck-backup` (`Services/Antigravity/AntigravityStatusline.swift` 46-59, `relayURL`, `backupURL`). It also changes `statusLine.command`, not a bare key. And the Providers row shows when the folder `~/.gemini/antigravity-cli` exists (`isAvailable`, line 62), not when "the CLI is found". | "Antigravity has no hooks. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on its link, which Settings, then Providers, shows when the folder `~/.gemini/antigravity-cli` exists. Turning the link on copies `settings.json` to a backup, changes the `statusLine` command in `~/.gemini/antigravity-cli/settings.json`, and writes a relay script to `~/.notchdeck/`. Turning it off restores the old value." |
| C3 | 71 | Drag-to-prompt is conditional. `ScreenHandoff.target` (`Clips/ScreenHandoff.swift` 4-10) returns nil unless the creature has a known terminal or Herdr pane, and always for a creature that needs you. | "Click one to copy it. Drag it onto an agent's creature to type its path into that agent's prompt. This works only for an agent in a terminal Notchfly can type into, or a Herdr pane, and not while the agent waits on a question." |
| C4 | 128 | The `claude mcp add` command is on the Claude profile's own screen under the row **Claude Code tools** (`Views/ClaudeAccountSettingsView.swift` 86-110). The sub-screen is titled with the account name, not "Account". PrivacySettingsView line 391 uses "Providers → Account", so the app disagrees with itself. | "Settings, then Providers, then your Claude account, shows the `claude mcp add` command under **Claude Code tools**." |
| C5 | 139 | Row says clipboard text goes to Anthropic when "Rewrite on". The clipboard is read every second while Rewrite is on (`Ask/ClipboardHistory.swift` 37, hint "Reads the clipboard every second (memory only, skips password managers)"). It goes to Anthropic only when you run a rewrite (`Ask/ClaudeAskRunner.swift`, `claude -p --model haiku`). | Split the row: "Clipboard text | **Rewrite** on | Read every second into memory on this Mac" and "Text you rewrite | You run a rewrite | Anthropic, through your own `claude` CLI". |
| C6 | 149 | "lists each read and each host" is wrong. The Privacy screen lists the Anthropic, ChatGPT and models.dev hosts, `gh`, and Local services (`Views/PrivacySettingsView.swift` 326-345). It has no line for the Spotify artwork download (`Services/NowPlaying/AppleScriptBackend.swift` 187). | "Settings, then What Notchfly touches, lists most reads and hosts, with the time of the last contact. It does not list the Spotify artwork download." |
| C7 | 109 | The hook waits only for an interactive Claude session, and at most 290 seconds (`Resources/lazynotch-hook.sh` 211-223: `should_wait_for_response`, `settimeout(290)`). | "For a Claude Code permission request in an interactive session, the hook waits up to 290 seconds while you answer in the notch." |
| C8 | 136 | Music is system-wide Now Playing through a bundled adapter, not only Music and Spotify (`Services/NowPlaying/MediaRemoteBackend.swift`; `THIRD_PARTY.md` line 5 says macOS 15.4 and later for the adapter). Line 70 has the same gap. | Line 70: "The track playing in any app that reports Now Playing, with playback controls. Music and Spotify also work through AppleScript." Optional: say system-wide Now Playing needs macOS 15.4. |
| C9 | 136, 134-145 omission | Table omits Show Claude account (asks `api.anthropic.com/api/oauth/profile`, off by default, `Services/ClaudeProfile.swift` 50, `PrivacySettingsView.swift` 231) and Terminal tabs (AppleScript to iTerm2 and Terminal). Not a false statement, but the table is a trust table. | Add a row "Claude account name | **Show Claude account** on | `api.anthropic.com`" and, if wanted, "Terminal tabs | **Terminal tabs** on | Stays on this Mac". |

## Claim table

Verdicts: C = confirmed by reading, R = confirmed by running, W = wrong or overstated (correction above), U = unverifiable here.

| # | README line | Claim | Verdict | Evidence |
|---|---|---|---|---|
| 1 | 3, 7 | Tagline wording is the app's own Setup sentence | C | `Views/SetupView.swift` 114 |
| 2 | 7 | Watches Claude Code, Codex, Devin through hooks it adds to their config | C | `Services/HookInstaller.swift`, `CodexHookInstaller.swift`, `DevinHookInstaller.swift`; `Services/IntegrationCoordinator.swift` 44 |
| 3 | 7 | Lists other agent processes it finds running | C | `Services/ProcessDiscoveryService.swift` 48-58 |
| 4 | 7 | Closed notch shows one creature per session | C | `Services/SessionStore.swift`, `Views/Fleet/FlockStrip.swift` (by reading) |
| 5 | 7 | Needs-you colour is amber in default Night | C | `Theme/ThemePacks.swift` 376 (`#FFB454` reserved amber); `Theme/ThemeStore.swift` 168, 204 (default `.night`) |
| 6 | 7 | Panel tabs Fleet, Day, Music, Screens, Rewrite | C | `Views/PanelPageTabs.swift` 80-91 (Dispatch shows as the last tab's name when only Dispatch is on) |
| 7 | 7 | Most of what it shows is read on this Mac, exceptions listed below | C | Privacy table rows checked below |
| 8 | 7, 29 | No download, no self-update, build from source | C (download: U) | No `Sparkle` in `lazynotch/` (grep empty). No release page is checkable: the repo is private (C1). |
| 9 | 11 | Gallery image: 8 cards named Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet, Linen | C | `Theme/ThemePacks.swift` 14 `allPacks`; image opened, 736x910, eight cards, sample text only ("Refactor auth flow", "3 tools · 2m"), no name or path |
| 10 | 11 | Each card: three creatures, working, needs you with alert mark, resting | C | `Views/ThemesSettingsView.swift` 180, 226 (`.working, .needsYou, .idle`); image shows glow, orange with "!", dim |
| 11 | 13 | Image drawn offscreen by `scripts/theme-previews.sh`, not a screen capture | C | `scripts/theme-previews.sh` header and `ThemePreviewRenderTests` call |
| 12 | 19 | Use when several sessions and want to see which waits | C | `Models/AgentProvider.swift`, roster, needs-you state |
| 13 | 20 | Answer a Claude Code permission request from the notch | C | `HookInstaller.swift` 194 `PermissionRequest`; none in Codex/Devin installers (grep) |
| 14 | 21 | Calendar and Reminders | C | `Info.plist` 7-12 |
| 15 | 22 | Not for signed download or auto-update | C | see 8 |
| 16 | 23 | Shares bundle ID with upstream lazyNotch | C | `scripts/build-local.sh` 31 (`com.lazynotch.app`); `Services/Uninstaller.swift`, privacy list |
| 17 | 24, 33 | macOS 15 or later | C | `project.pbxproj` `MACOSX_DEPLOYMENT_TARGET = 15.0` (4 targets) |
| 18 | 25 | Other agents show as present, or by pane state through Herdr | C | `ProcessDiscoveryService.swift`; `Services/HerdrService.swift` 19-21 |
| 19 | 29 | To update, pull and rerun the script | C | script has no updater |
| 20 | 34 | Xcode and git needed; project created with Xcode 26.0 | C | `project.pbxproj` 135, 138 `CreatedOnToolsVersion = 26.0`. The 26.0 figure is a creation record, not a minimum. |
| 21 | 34 | ZIP download does not build because git supplies the commit count | C | `scripts/build-local.sh` 15 under `set -euo pipefail` (not run) |
| 22 | 35 | At least one of Claude Code, Codex, Devin | C | Setup's "available" tests are folder existence: `~/.claude` (or resolved config dir), `~/.codex`, `~/.config/devin` (`HookInstaller.swift` 284-296, `CodexHookInstaller.swift` 292, `DevinHookInstaller.swift` 95). No process or CLI check. |
| 23 | 36 | Herdr or tmux only for Dispatch | C | `Views/DispatchStore.swift` 19-25 |
| 24 | 38 | Notchless screen draws a notch-shaped band, or a pill with the **Pill** option | C | `NSScreen+Notch.swift` 21-35, `Views/SettingsAppearanceView.swift` 56-58 ("Notch" default, "Pill") |
| 25 | 38 | Setting is under Settings, then Appearance, **On screens without a notch** | C | `SettingsAppearanceView.swift` 56 |
| 26 | 41 | `--install` deletes `/Applications/lazyNotch.app` and `NotchDeck.app` | C | `scripts/build-local.sh` 38 |
| 27 | 41 | Same bundle ID and Application Support folder as upstream | C | `Services/SocketServer.swift` 33 (`Application Support/lazyNotch`); Uninstaller |
| 28 | 44-48 | Clone URL, commands, comments (Release build into `build/`, `build.log`, replace `/Applications/Notchfly.app`, launch) | C for script; W for URL (C1) | `scripts/build-local.sh` 15-20, 26-44. Clone not run. |
| 29 | 50 | Without `--install` the script only builds; launches with `CLAUDE_CONFIG_DIR` when set, else app finds the folder | C | `scripts/build-local.sh` 29-44 (`open --env`); folder resolution `Services/ClaudeConfigDirectoryResolver.swift` (not traced further) |
| 30 | 52 | Signs with "Notchfly Local Dev" if keychain has it, else ad hoc; permissions asked again each rebuild | C | `scripts/build-local.sh` 3-5, 16-19 |
| 31 | 56 | Setup opens on a new install | C | `Services/SetupState.swift` 72-94, `AppDelegate.swift` 28-34 |
| 32 | 56 | Setup lists each agent it finds; choose agents and sections | C | `Views/SetupView.swift` 120-170, 302-306 |
| 33 | 56 | **Show changes** previews the edit; **Never touch** Claude profile gets no hooks | C | `SetupView.swift` 254, 206; `Services/ClaudeAccountStore.swift` 274, 291 |
| 34 | 57 | **Connect** adds hooks only after this step | C | `SetupState.swift` 103-109 `shouldInstallHooksAtLaunch(setupCompleted:)`; `AppDelegate.swift` 156; `SetupView.swift` 528-540 |
| 35 | 57 | No agent found: button reads **Continue**; connect later in Settings, then Providers | C | `SetupView.swift` 354-357, 378 ("Settings › Providers") |
| 36 | 58 | Codex: run `/hooks`, approve; ignored until then | C | `SetupHookTest.swift` 62-70 message ("runs hooks only after its own /hooks approval") |
| 37 | 59 | **Check the connection**, **Send a test**, shows "Event received" | C | `SetupView.swift` 421-428; `SetupHookTest.swift` 62-64. Full text is "Event received: <agent>'s hook reached Notchfly." |
| 38 | 59 | Test covers Claude Code and Devin, not Codex | C | `SetupHookTest.swift` 16-19, 22-27; Antigravity has no script either |
| 39 | 59 | Codex creature wakes on first real event | C | `SetupHookTest.swift` 65-66 |
| 40 | 60 | First prompt makes a creature appear | C | `Services/SessionStore.swift` 199-205: bare `SessionStart` stays pending, later events with context call `createSession`. Not run. |
| 41 | 62 | No Dock icon; click notch or open from Spotlight | C | `project.pbxproj` 357 `LSUIElement = YES`; `AppDelegate.swift` 42; `SetupView.swift` 459 |
| 42 | 68 | Fleet: Claude Code permission requests answered here | C | see 13 |
| 43 | 66-73 | After-install defaults: Fleet on, Day on, Music on, Screens off, Rewrite off, Dispatch off | C | `Services/SetupState.swift` 83-87 (Day true, Rewrite false, Dispatch false); `Core/AppSettings.swift` 259 Music true; `PanelPageTabs.swift` 93 `showClips = false` |
| 44 | 69 | Day: Calendar read only, Reminders add and complete, focus timer, notes | C | `Info.plist` 7-12; `Planner/FocusTimer.swift`, `Planner/PlannerNotes.swift` |
| 45 | 70 | Music: playback controls | C | `Services/NowPlaying/AppleScriptBackend.swift` 80-84, `MediaRemoteBackend.swift` 34-36 |
| 46 | 70 | Music shows only Music or Spotify | W (understated) | C8 |
| 47 | 71 | Screens: click to copy | C | `Clips/ClipsView.swift` 56, 314 |
| 48 | 71 | Screens: drag onto creature types path | W (overstated) | C3 |
| 49 | 72 | Rewrite runs `claude -p` on Haiku | C | `Ask/ClaudeAskRunner.swift` 37-38, 62-63 |
| 50 | 73 | Dispatch starts Claude in a Herdr tab or tmux window; shares the Rewrite tab's place | C | `Views/DispatchStore.swift` 19-51; `PanelPageTabs.swift` 63-66 |
| 51 | 73 | Rewrite tab shows (named Dispatch) when only Dispatch is on and a backend exists | C | `PanelPageTabs.swift` 63-66, 98 (`canDispatch: DispatchBackend.current != nil`) |
| 52 | 75 | Setup and Settings, then Sections change sections | C | `SetupView.swift` 302-303; `Views/PanelSettingsView.swift` 134, 196 |
| 53 | 75 | Cost and token figures from agents' local session files, 7 days to all time | C | `Models/CostUsageModels.swift` 37-45 (`last7` ... `allTime`); `Services/Cost/` scans local files (by reading) |
| 54 | 78 | Settings, then Appearance, then Theme picks the look | C | `SettingsAppearanceView.swift` 14-20; `PanelSettingsView.swift` 138, 172 |
| 55 | 78 | **Match system appearance** and **Save as theme** are on the same screen as the picker | C | `Views/ThemesSettingsView.swift` 40, 78; `Views/ThemeCustomizeSection.swift` 26, included at line 40 |
| 56 | 78 | `DESIGN.md` holds theme rules | C | file exists; it covers theme contract (not read in full) |
| 57 | 78 | Languages: English, Japanese, Korean, Vietnamese, Simplified and Traditional Chinese; follows system language | C | `Localizable.xcstrings` keys en, ja, ko, vi, zh-Hans, zh-Hant; `knownRegions` in `project.pbxproj` 146-153. Whether every string is translated is not checked. |
| 58 | 84 | Hooks level: Claude Code, Codex, Devin; live activity; only Claude sends permission requests | C | see 13 |
| 59 | 85 | No-hooks names: claude, codex, gemini, opencode, aider, cursor-agent, amp, goose, qwen | C | `ProcessDiscoveryService.swift` 48-58 (nine names, same order) |
| 60 | 85 | Reads process list, names and folders; on by default; label **Show agents without hooks** | C | `AppSettings.swift` 261 (`showHooklessAgentsKey: true`); `PrivacySettingsView.swift` 254 |
| 61 | 85 | **Agent activity**: last prompt and reply, Claude only; off by default | C | `AppSettings.swift` 262; `ProcessDiscoveryService.swift` 473 (`agentName == "claude"`) |
| 62 | 86 | Herdr: runs `herdr agent list` only when installed; states working, needs you, idle | C | `HerdrService.swift` 19-21, 78, 103 |
| 63 | 88 | Antigravity has no hooks | C | `Services/AntigravityIntegration.swift` 17 |
| 64 | 88 | Antigravity appears when Herdr reports it | C | `AgentRoster.swift`, `HerdrService.swift` (generic Herdr agents) |
| 65 | 88 | "Notchfly installs nothing for it"; link changes one key; Providers shows it when CLI found | W | C2 |
| 66 | 88 | Backup before change; off restores old value | C | `AntigravityStatusline.swift` 45-49, 65-79 |
| 67 | 92 | Agent hook passes event to a Unix socket the app owns | C | `Resources/lazynotch-hook.sh` 4-9; `SocketServer.swift` |
| 68 | 96-105 | Mermaid nodes: hook script `/usr/bin/python3`; socket path; `SocketServer`; `ProviderIntegration.normalize`; `LazyNotchStateMachine`; `SessionStore`; `AgentRoster`; `herdr agent list`; process scan; creatures and panel | C | `lazynotch-hook.sh` 11; `SocketServer.swift` 33; `IntegrationCoordinator.swift` 103, 135 call `normalize`; `LazyNotchStateMachine.swift` 97-110 calls `sessionStore.apply`; `AgentRoster.swift` 17-60 merges hooked, Herdr, process. Diagram edge "Hook script" uses `/usr/bin/python3` for all three hook scripts (`grep` of `Resources/*.sh`). Mermaid parse not run. |
| 69 | 108 | Hook exits without output if socket missing or not owned by you | C | `[ -S ... ] && [ -O ... ] \|\| exit 0` in all three scripts (`lazynotch-hook.sh` 7, `lazynotch-codex-hook.sh` 6, `lazynotch-devin-hook.sh` 5) |
| 70 | 109 | Hook waits while you answer a permission request | W (overstated) | C7 |
| 71 | 110 | Herdr panes and scanned processes join the roster; a hooked session hides its own pane and process | C | `Services/AgentRoster.swift` 28-60 |
| 72 | 114 | Signals only with **Agent tools** on, Settings, then What Notchfly touches; off after a new install; refused when off | C | `Views/PrivacySettingsView.swift` 281; `AppSettings.swift` 342-343 (`defaults.bool`, no registration); `SocketServer.swift` 372-376 |
| 73 | 116-119 | The one-liner works as written | C | Same JSON shape as `Services/SignalStore.swift` 5 and `Signal.decode`. Not run (live socket). |
| 74 | 121 | `title` required, cut at 80 | C | `SignalStore.swift` 36, 33 (`title.isEmpty` rejects) |
| 75 | 122 | `detail` optional, cut at 200 | C | `SignalStore.swift` 37 |
| 76 | 123 | `url` http or https only, opens on click | C | `SignalStore.swift` 32-34; click opens `signal.url` (by reading) |
| 77 | 124 | `level` info (default) or alert; alert is the fault colour, red; amber reserved | C | `SignalStore.swift` 38, 80 (`TerminalColors.red`) |
| 78 | 126 | Keeps latest 4 for 30 minutes, plays the alert sound for each | C | `SignalStore.swift` 52-53, 58-61. The sound honours the user's sound settings (not traced). |
| 79 | 126 | Socket folder `0700`, socket `0600` | C | `SocketServer.swift` 28, 166 |
| 80 | 128 | Same setting lets Claude Code call `notify`, `add_task`, `today`, `focus_status`, `fleet_status` | C | `MCP/MCPTools.swift` 11-15; `MCP/MCPRequestHandler.swift` 60, 95 |
| 81 | 128 | Command shown at Settings, then Providers, then Account | W | C4 |
| 82 | 134 | Hook events: local socket only, after Connect | C | see 34, 67 |
| 83 | 135 | Calendar and Reminders: Day on, default; stays on this Mac | C | `AppSettings.swift` 258 `showDaySectionKey: true`; EventKit use only (no network call found, see 100) |
| 84 | 136 | Playing track: Music on by default; Spotify artwork downloads from the address Spotify reports | C | `AppSettings.swift` 259; `AppleScriptBackend.swift` 179-190 (`url` from Spotify, `URLSession.shared.data`) |
| 85 | 137 | Process names and folders: on by default, stays on Mac | C | see 60; no network call in `ProcessDiscoveryService.swift` |
| 86 | 138 | Agent session files: **Agent activity** off by default | C | see 61 |
| 87 | 139 | Clipboard text goes to Anthropic through your own `claude` CLI when Rewrite is on | W | C5 |
| 88 | 140 | Screenshot folder: Screens on; stays on Mac | C | `PrivacySettingsView.swift` 247; no network in `Clips/` |
| 89 | 141 | Claude live quota: reads Claude Code login from Keychain; calls `api.anthropic.com`; fallback sends a one-token request to Messages API | C | `Services/ClaudeUsageService.swift` 70-71, 778-790 (`max_tokens: 1`, one `"x"` message); `PrivacySettingsView.swift` 227 |
| 90 | 142 | Codex login from `~/.codex/auth.json`; `chatgpt.com`; off after new install | C | `Services/CodexIntegration.swift` 12; `CodexUsageAPI.swift` 46; `AppSettings.swift` 251 (`hasPriorDefaults`) |
| 91 | 143 | Model price list from `models.dev` at launch, plain request | C | `Services/Cost/PricingCatalog.swift` 154-157; `CostHistoryStore.swift` 148-160 (first refresh when `pricingClock.lastRefresh == nil`, called from `start()`, `AppDelegate.swift` 173-174). Not run. |
| 92 | 144 | Pull request status via `gh`, default on | C | `AppSettings.swift` 256; `Services/GitPullRequestResolver.swift`; `PrivacySettingsView.swift` 338 |
| 93 | 145 | Local services URLs requested once you add them | C | `Services/LocalServiceMonitor.swift` 103 |
| 94 | 147 | New install with no change contacts models.dev at launch, asks `gh` about repo branches, downloads Spotify artwork while Spotify plays | C (reading only) | See 84, 91, 92. Whether `gh` runs depends on a session in a Git repo, which the sentence says. |
| 95 | 149 | Privacy screen lists each read and host with last contact time | W | C6 (time shown: `Views/PrivacySettingsView.swift` 352-355 `NetworkReceipts.receipt`) |
| 96 | 149 | **Uninstall Notchfly…** removes hooks, Keychain entries, Application Support folders, caches, preferences | C | `PrivacySettingsView.swift` 374-395, 402; `Services/Uninstaller.swift` 52-107 |
| 97 | 149 | Also removes upstream lazyNotch's settings (shared bundle ID) | C | `Uninstaller.swift` 105-107 (`removePersistentDomain` for the bundle ID `com.lazynotch.app`); `~/Library/Application Support/lazyNotch/` named in the dialog |
| 98 | 154-155 | `scripts/build-local.sh`, `scripts/test.sh` exist; test script runs tests | C | `scripts/test.sh` 17-21 (`focused` default, `all`) |
| 99 | 158 | `CONTRIBUTING.md` covers code style and pull requests | C | `CONTRIBUTING.md` (links also line 9 changed to harshaanNihal/lazynotch) |
| 100 | 158 | Issue tracker URL | W (private repo) | C1; `has_issues: true` per `gh api` |
| 101 | 160 | Old names: socket folder `lazyNotch`, bundle ID `com.lazynotch.app`, MCP server `notchdeck`, source in `lazynotch/` | C | `SocketServer.swift` 33; `MCPInstallCommand.swift` 36 (`claude mcp add ... notchdeck`); `project.pbxproj`; repo tree |
| 102 | 160 | Called NotchDeck, began as fork of lazyNotch | C | script comments, `PRODUCT.md` |
| 103 | 164 | Fork of Notchi by sk-ruban, GPL-3.0 | C | `LICENSE`; unchanged upstream credit. Upstream licence not checked online. |
| 104 | 165 | Claude Island design inspiration | U | Name appears in docs/ideas as a competitor; "inspiration" is the owner's statement. No code evidence either way. |
| 105 | 166 | Aseprite for sprite design | U | Carried over from the old README. Not in `Mascots/CREDITS.md`. |
| 106 | 167-169 | Gopher, Egon Elbre CC0, Ferris CC0, mascots from lazyNotch GPL-3.0 | C | `lazynotch/lazynotch/Mascots/CREDITS.md` 8-10, 14-17 |
| 107 | 170 | Neo Mirai inspired by the Impeccable Neo Mirai world | U | Carried over. No file states it. |
| 108 | 171 | Link to `lazynotch/lazynotch/Mascots/CREDITS.md` | C | file exists |
| 109 | 172 | mediaremote-adapter BSD 3-Clause, `THIRD_PARTY.md` | C | `THIRD_PARTY.md` 3-6 |
| 110 | 173 | Icon licences in `docs/third-party-licenses.md` | C | file lists Pierre file icons (Apache-2.0) |
| 111 | 173 | Azeret Mono and Chakra Petch bundled under SIL OFL | C | `Resources/Fonts/OFL-AzeretMono.txt`, `OFL-ChakraPetch.txt` (the Chakra file states "SIL Open Font License, Version 1.1"; Azeret file is a copyright header followed by licence text, not read to the end) |
| 112 | 177 | GPL-3.0-only, see `LICENSE` | C | `LICENSE` first lines (GPL) |
| 113 | 5 | Jump-link anchors resolve | R | `#install`, `#what-is-in-the-panel`, `#which-agents-it-sees`, `#how-it-works`, `#what-notchfly-reads-and-sends`, `#development` all match headings (grep of `^## `) |
| 114 | n/a | No em dash, en dash or semicolon in prose; code lines under 95 chars | R | awk scan printed no `punct` or `wide` lines. README is 177 lines. |

## Items from the writer's "not confirmed" list, resolved

| Writer's item | Result |
|---|---|
| Clone URL and issues URL | Fail for the public: repo is private (C1). |
| F4 languages beyond the six names | Six regions in `knownRegions` and `Localizable.xcstrings`. Translation completeness not checked. Unverifiable beyond that. |
| "Match system appearance" and "Save as theme" on the theme picker screen | Confirmed, rows 55. |
| Rewrite tab when only Dispatch is on and a backend exists | Confirmed, row 51 (tab titled Dispatch). |
| Which processes Setup treats as found | None. It tests folder existence only (row 22). Line 56's "finds on this Mac" is fine. |
| Quick start and build script change | Confirmed by reading; not run. |
| First-run steps incl. creature on first prompt | Confirmed by reading (row 40). |
| "Event received", test covers Claude Code and Devin | Confirmed (rows 37-38). |
| Antigravity link and Settings path | Path confirmed (Settings, then Providers); wording wrong (C2). |
| Mermaid nodes | All nine exist and connect as drawn (row 68). Parse not run. |
| Hook waits for permission answer | Overstated (C7). |
| Socket permissions | Confirmed (row 79). |
| Privacy rows and defaults | Confirmed except rows 87 and 95 (C5, C6), plus the omission C9. |
| Spotify artwork download | Confirmed (row 84). |
| Quota fallback one-token request | Confirmed (row 89). |
| Uninstall removes upstream lazyNotch settings | Confirmed (row 97). |
| "Never touch means no hooks" (Rewrite/Dispatch untraced) | Hooks confirmed. Rewrite also excluded (`ClaudeAskRunner.swift` 51-53) and Dispatch also excluded (`HerdrService.swift` 148). The README says only "no hooks", which is true and narrower. |
| Screens click-to-copy and drag | Copy confirmed; drag conditional (C3). |
| Music controls (Info.plist wording) | Confirmed from code, not only plist (row 45). Source scope understated (C8). |
| Day notes | Confirmed: `Planner/PlannerNotes.swift`, `PlannerNotesView.swift`. |
| "created with Xcode 26.0" | Confirmed (row 20). |
| OFL fonts | Confirmed from licence files (row 111). |

## Totals

- Checked: 114 claim rows.
- Confirmed: 103 (by reading; 2 by running: anchors and punctuation scan, plus the gallery image view and `gh`/`curl` repo check, counted within rows 9, 113, 114, 100).
- Wrong or overstated: 7 rows (rows 46, 48, 65, 70, 81, 87, 95), plus 1 row wrong because the repo is private (row 100). Corrections C1 to C9 above, where C9 is an omission.
- Unverifiable: 3 (rows 104, 105, 107: credits carried over from the old README).

## Code and process problems seen (not README errors)

1. `scripts/build-local.sh` line 5 still mentions an "embedded Sparkle framework"; the project has none.
2. `PrivacySettingsView.swift` 391 says "Providers → Account" but the screen is titled with the account name.
3. The in-app Privacy screen has no line for the Spotify artwork host.
4. Upstream files remain: `docs/appcast.xml`, `docs/CNAME`, `docs/release-notes/`, `scripts/create-release.sh`.
5. Repo visibility: private, so the README's public links do not work.

## Not done

- No build, no `--install`, no app launch, no signal sent, no screen capture.
- Stage 4 render check (Mermaid parse, preview shots) not run by me. The anchors and line-length scan above ran.
- No fetch of README-linked external URLs (lazyNotch, Claude Island, Aseprite, rustacean.net), per the offline rule.
