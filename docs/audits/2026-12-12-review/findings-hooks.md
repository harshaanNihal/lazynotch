# Trust-boundary review (hooks, installers, socket server, envelope parser)

Read-only. Paths relative to lazynotch/lazynotch/. Overall the code is careful (0700 dir, 0600 socket, uid check in hook, symlink-aware atomic writes, refuses to rewrite unparseable JSON, Claude command guarded with `[ -x ] || exit 0`). Findings, ranked:

1. **bug/risk - Installers overwrite hook values they cannot cast, destroying user config.**
   Services/HookInstaller.swift:190-221, Services/CodexHookInstaller.swift:94-95, Services/DevinHookInstaller.swift:101-102 (and `json["hooks"] as? [String: Any] ?? [:]` at HookInstaller:174, Codex:85, Devin:97).
   `hooks[event] as? [[String: Any]]` fails for the whole array if any element is not a dictionary, or if the value is a different shape. The code then falls to `else { hooks[event] = config }` (Claude) or `?? []` (Codex/Devin), replacing the user's value.
   Input: `"PreToolUse": [{...}, "x"]` or `"hooks": []` in settings.json -> parses as valid JSON, so the "unparseable" guard passes -> user's entry is silently replaced with lazynotch's. Fix: if the key exists but has the wrong type, return nil (leave file alone), like `editableObject` does.

2. **risk - Claude "managed hook" detection is a substring match and rewrites user hooks.**
   Services/HookInstaller.swift:295-297 (`command.contains("lazynotch-hook.sh")`), used at :199-206 and by prune.
   Input: user hook `~/bin/my-lazynotch-hook.sh` or `tail -f log | grep lazynotch-hook.sh` -> `upsertHookSettings` sets that entry's command to lazynotch's command (line 205), and uninstall deletes it. Devin uses exact basename match (DevinHookInstaller.swift:136-142) -- Claude should match the same way (basename == lazynotch-hook.sh, or equals `hookCommand`).

3. **risk - Config read-modify-write has no lock/backup, and fully re-serializes the user's file.**
   Services/HookFile.swift:65-74; HookInstaller.swift:230-246; Codex:258-275; Devin:54-68; HookConfigJSON.swift:14-16.
   (a) Read at one moment, atomic write later: Claude Code itself rewrites settings.json (e.g. "always allow" permission, /hooks). A write between lazynotch's read and rename is lost (silent loss of the user's permission rule). Window is small but runs on every launch for every account.
   (b) JSONSerialization + `.sortedKeys` reorders all keys and reformats the file on first install (`"a" : 1` style), which churns dotfile repos; numbers like `1.0` become `1`. No `.bak` of the original is kept, so a bad rewrite is unrecoverable. Improvement: write `settings.json.lazynotch-bak` once before first modification; re-read and compare mtime/bytes immediately before rename.

4. **risk - Codex/Devin hook command is an unquoted absolute path.**
   Services/CodexHookInstaller.swift:30-32, DevinHookInstaller.swift:55 (`hookScriptURL.path`).
   Input: home directory with a space (`/Users/Mary Ann/.codex/hooks/lazynotch-codex-hook.sh`) -> if the agent runs the command through a shell, it is split at the space and the hook fails on every event (Codex shows hook errors). Claude's command correctly uses `$HOME` quoted (HookInstaller.swift:18-19). Use `HookFile.shellQuote` or the same guarded `[ -x ] || exit 0; exec` form (which also covers a missing script, which Codex/Devin currently report as a failing hook).

5. **risk - Events from separate hook processes can be applied out of order.**
   Services/SocketServer.swift:304-311 (`clientQueue` is `.concurrent`), IntegrationCoordinator.swift:106-117 (`enqueue` after decode on whichever worker finishes first). Envelope has no sequence number or timestamp (Models/HookEvent.swift:57-).
   Scenario: `PostToolUse` then `Stop` arrive within ms (parallel tool calls make many hooks at once); worker for `Stop` wins -> state `waiting_for_input`, then late `PostToolUse` -> `processing`; session stays "working" until the next event. Mitigation: hook stamps a monotonic `ts` (time.time_ns()), coordinator drops/reorders older than last applied per session; or serialize decode+enqueue on one queue and only fan out the blocking wait.

6. **risk - Unbounded payload, and the read timeout is per-read, not total.**
   Services/SocketServer.swift:368-404 (`allData.append` with no cap; poll timeout reset every successful read).
   A same-uid client (socket is 0600 in a 0700 dir, so not remote) that trickles 1 byte per 0.4s keeps a worker and growing memory forever; a runaway agent sending a huge `UserPromptSubmit.prompt` (hook sends `user_prompt` and `command` untrimmed, lazynotch-hook.sh:~195, 12-14) is buffered whole. Add a max size (e.g. 8 MiB) and an overall deadline.

7. **risk - Blocking waits occupy GCD workers.**
   SocketServer.swift:339-351 (MCP `semaphore.wait`, 5s) and :364 (`eventHandler` blocks in `waitForResponse` up to 300s, IntegrationCoordinator.swift:114-117, HookInteraction.swift:4) both run on the concurrent `clientQueue`. Each pending permission request pins a thread for minutes; many parallel agents/subagents asking at once can exhaust the ~64-thread GCD pool and stall ordinary events and MCP calls. Also the hook gives up at 290s (lazynotch-hook.sh:238) while the app waits 300s -- harmless, but the Claude settings entries set no `timeout` (HookInstaller.swift:166), so the 290s wait relies on Claude's default command-hook timeout; verify it is >= 290s, otherwise Claude kills the hook mid-wait and the app answers a dead socket.

8. **risk - Listener start gives up permanently after ~2s.**
   SocketServer.swift:34-35, 89-94, 472-499: when an existing listener answers, it retries 8x250ms then logs and returns; nothing re-arms. Relaunch during update, or a dev build next to a release build, where the old process takes >2s to quit -> new app never listens, hooks exit 0 silently, UI shows no sessions. Also `.failed(errno)` from the probe connect (line 224-225, e.g. EAGAIN on a busy listener) aborts without retry. Add a slower periodic retry.

9. **improvement - Per-event cost and no connect/send timeout in hooks.**
   lazynotch-hook.sh:234-235, codex:247-248, devin:196-197: `socket.connect`/`sendall` have no timeout (only the PermissionRequest read does). If the app process is stopped (debugger, SIGSTOP) with a full accept backlog, or the socket file is stale but connect blocks, every PreToolUse/PostToolUse (`matcher "*"`, HookInstaller.swift:167) blocks the agent. Add `sock.settimeout(1)` before connect. Separately each event costs bash + python3 startup (tens of ms) synchronously on every tool call, and `/usr/bin/python3` is the Command Line Tools stub: installers (HookInstaller.swift:36-56 etc.) do not gate on it, so on a Mac without CLT every hook invocation can pop the "install developer tools" dialog (HookHealthService.swift:199-224 detects this only afterwards). Codex also sleeps up to 4x50ms plus transcript reads inside UserPromptSubmit (codex hook:184-190).

10. **improvement - One bad field drops the whole event; Codex `[features]` edit can produce invalid TOML.**
   (a) Models/HookEvent.swift:97-120: non-optional `try container.decode/decodeIfPresent` for `interactive`, `claude_process_id`, `status`, `tool_input` etc.; a single type mismatch (e.g. agent version sends `tool_input` as a string/array, or `status` non-string since the hook passes `input_data.get('status')` through, lazynotch-hook.sh:~50) throws, SocketServer.swift:359-362 logs "Failed to parse event" and the entire event is lost. `terminal`, `agent_id`, `agent_type` already use `try?`; apply the same to non-essential fields.
   (b) CodexHookInstaller.swift:111, 115-123: only a literal `[features]` header is recognized. If config.toml uses dotted keys (`features.foo = true`) or an inline table (`features = { ... }`) it appends a second `[features]` table -> duplicate key, Codex fails to load its config. Detect and bail out (return false) instead.

## Checked and fine
- Shell quoting: python bodies in the three scripts contain no `$`, backtick, `\`, or `"` (verified by grep), so the double-quoted `python3 -c "..."` is safe; socket path substitution uses `shellQuote`.
- Socket: dir 0700 + uid check + lstat (not symlink), socket chmod 0600, hook checks `-O`, SO_NOSIGPIPE set on listener, stale vs active probe.
- Config writes: atomic, follow symlinks, preserve mode; invalid JSON is never overwritten.
- App not running: hooks exit 0 immediately when the socket is absent; stale socket gives fast ECONNREFUSED.

## Relevant files NOT read (or only skimmed)
- Services/ClaudeAccountStore.swift, ClaudeConfigDirectoryResolver.swift (account discovery, `CLAUDE_CONFIG_DIR` handling)
- Services/Uninstaller.swift, SetupState.swift, HookHealthService.swift (only python3 check lines), CodexHookStatusService.swift
- Services/ClaudeProviderAdapter.swift, CodexProviderAdapter.swift, DevinProviderAdapter.swift (normalize())
- Services/HookInteraction.swift / HookInteractionResponseBroker (response path; session state machine ordering handling)
- MCP/MCPBridge.swift, MCPRequestHandler, Signal.decode (second protocol on the same socket)
- Services/Antigravity/AntigravityStatusline.swift (separate python relay), Resources/lazynotch-codex-hook.sh lines 1-119 (process-context helpers), lazynotch-devin-hook.sh lines 60-190
- Tests/
