# C1. Jump, reply and dispatch beyond Herdr: tmux, iTerm2, Kitty, WezTerm, Ghostty

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-c1`, branch `gem/c1`.

## Why
Most users don't run Herdr. Clicking an agent should land on its exact tab/pane in whatever terminal it runs in, and Reply/Dispatch should work where the terminal allows it.

## 1. Capture the terminal identity in the hooks
In all three hook scripts (`notchi/notchi/Resources/notchi-hook.sh`, `notchi-codex-hook.sh`, `notchi-devin-hook.sh`), next to the existing `HERDR_PANE_ID` block, add a `terminal` object containing only these environment variables when set and non-empty: `TERM_PROGRAM`, `TMUX` (socket path is the part before the first comma), `TMUX_PANE`, `ITERM_SESSION_ID`, `KITTY_WINDOW_ID`, `KITTY_LISTEN_ON`, `WEZTERM_PANE`, `WEZTERM_UNIX_SOCKET`. Send as `output['terminal'] = {...}` only if non-empty. Decode it in `AgentHookEnvelope` (`Models/HookEvent.swift`, key `terminal`, `[String: String]?`), carry it on `HookEvent` (init param defaulted to nil, placed right after `herdrPaneId`), pass it in the three provider adapters, and store it on `SessionData` with `updateTerminal(_:)` that keeps the last non-nil value (same pattern as `updateHerdrPane`). One-line call in `SessionStore` next to `session.updateHerdrPane(event.herdrPaneId)`.

## 2. Backends
New `notchi/notchi/Services/TerminalBackends.swift` with a pure resolver:
`enum TerminalTarget { case herdr(paneId: String), tmux(socket: String, pane: String), kitty(listenOn: String, windowId: String), wezterm(socket: String?, pane: String), iterm(sessionId: String), appOnly }` and `static func target(herdrPaneId: String?, terminal: [String: String]?) -> TerminalTarget` (precedence: herdr, tmux, kitty, wezterm, iterm, appOnly).

Every operation runs a CLI with an argv array (never a shell, never a concatenated command string) via `runProcessWithTimeout` (3 s), using a resolved absolute executable (search `/opt/homebrew/bin`, `/usr/local/bin`, `/usr/bin`, `~/.local/bin`; for Kitty/WezTerm also `/Applications/kitty.app/Contents/MacOS/kitty` and `/Applications/WezTerm.app/Contents/MacOS/wezterm`).
- **focus**:
  - tmux: `tmux -S <socket> select-window -t <pane>` then `tmux -S <socket> select-pane -t <pane>`; then activate the host terminal app as today.
  - kitty: `kitty @ --to <listenOn> focus-window --match id:<windowId>` (needs the user's remote-control setting; ignore failure).
  - wezterm: `wezterm cli activate-pane --pane-id <pane>` (with `WEZTERM_UNIX_SOCKET` in the child env if known).
  - iterm: AppleScript via `NSAppleScript` selecting the session whose `unique id` equals the part of `ITERM_SESSION_ID` after the colon. Validate the id against `^[A-F0-9-]{36}$` and refuse otherwise before building the script. macOS asks for Automation consent the first time; that's expected.
  - appOnly (Ghostty, Terminal.app, others): today's behaviour (activate the host app).
- **reply** (one line of text, then Enter):
  - herdr: existing `HerdrService.prompt`.
  - tmux: `tmux -S <socket> send-keys -t <pane> -l <text>` then `tmux -S <socket> send-keys -t <pane> Enter`.
  - kitty: `kitty @ --to <listenOn> send-text --match id:<windowId> <text + "\r">` (one argv element).
  - wezterm: `wezterm cli send-text --pane-id <pane> --no-paste <text>` then the same with `"\r"`.
  - iterm and appOnly: no reply (hide the reply box).
  Sanitise reply text: replace newlines with spaces and drop every other control character, so text can't inject extra Enter keys.
- `TerminalJumpService.jump(to:)`: keep host activation, then call the backend's focus. Replace the Herdr-specific branch with the backend (Herdr becomes one backend).
- Reply box (`AgentReplyField`, in `Services/HerdrService.swift`): take a `TerminalTarget` and use the backend's reply; show it only when the backend supports reply, keeping the existing "only one session shares this pane" rule in `ExpandedPanelView`.

## 3. Dispatch without Herdr
If Herdr is unavailable but tmux ≥ 3.0 is installed and a server is running (`tmux list-sessions` succeeds), Dispatch runs `tmux new-window -d -c <dir> -e CLAUDE_CONFIG_DIR=<configDir> -n <label> <claudePath> <task>`, where `<claudePath>` is the resolved absolute `claude` (reuse `ClaudeCLIResolver`) and `<task>` is ONE argv element (tmux ≥ 3.0 runs multiple command arguments directly without a shell; check `tmux -V` and refuse below 3.0). Keep `configDirEnvironment` semantics (omit the variable for plain `~/.claude`). The Dispatch tab shows when Herdr OR tmux is available. Never dispatch under an excluded account (keep the existing guard).

## Owned files
The three hook scripts, `Models/HookEvent.swift`, the three provider adapters, `SessionData.swift` (additive), one line in `SessionStore.swift`, new `TerminalBackends.swift`, `TerminalJumpService.swift`, `HerdrService.swift`, `DispatchView.swift`, `PanelPageTabs.swift` (visibility condition), `ExpandedPanelView.swift` (reply-box condition only).

## Acceptance
- `TerminalBackendsTests`: target precedence; tmux socket parsed from `TMUX`; iTerm id validation rejects non-UUIDs; reply sanitisation; exact argv arrays for each backend (no element is a whole shell command).
- Hook envelope decodes `terminal`.
- tmux dispatch refuses tmux < 3.0 and excluded accounts (unit-test the decision function).
- Build passes; full suite no new failures.
