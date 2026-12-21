# D5. NotchDeck MCP server: agents can use your day and talk to you

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-d5`, branch `gem/d5`. Runs after D3 and D2 are merged (it calls their APIs).

## Why
NotchOwl lets Claude add tasks and run the focus timer through a local MCP server. NotchDeck is agent-first: the agent should be able to put a pill in the notch ("tests green, PR ready"), add a follow-up task for the human, and check whether the human is in focus before interrupting.

## Behaviour
1. **Bridge executable mode**: the app binary run as `NotchDeck.app/Contents/MacOS/lazynotch --mcp` must not start the UI. In `lazyNotchApp`/`AppDelegate` startup, detect `CommandLine.arguments.contains("--mcp")` as early as possible and run `MCPBridge.run()` (blocking) instead of the normal launch, then `exit(0)`. The bridge speaks MCP over stdio (JSON-RPC 2.0, newline-delimited, protocol version "2025-06-18"): `initialize`, `notifications/initialized`, `tools/list`, `tools/call`, `ping`. Unknown methods → JSON-RPC error -32601.
2. **Tools** (each call is forwarded to the running app over the existing Unix socket as `{"mcp": {"tool": ..., "arguments": {...}}}`, and the app's JSON reply is returned as the tool's text content; if the app isn't running, return an MCP tool error "NotchDeck isn't running"):
   - `notify` (`title` ≤ 80 chars, optional `url` http(s) only, `level` info|alert): shows a signal pill (reuse `SignalStore`, same validation as `Signal.decode`).
   - `add_task` (`title` ≤ 200 chars): `PlannerStore.addTask(title:)` (dates parse). Returns the parsed due date if any.
   - `today` (no args): next events today (time, title) and open tasks due today (title, due). Read-only.
   - `focus_status` (no args): `{ "inFocus": bool, "minutesLeft": int? }` so an agent can hold non-urgent questions.
   Deliberately NOT exposed: starting/ending focus, completing or deleting tasks, reading notes, anything about other sessions. Rate-limit `notify` and `add_task` to 10 per minute per connection in the app.
3. **Socket side**: `SocketServer.handleClient` gains one branch before hook-envelope decoding: if the payload decodes as an MCP request, hand it to `MCPRequestHandler.handle(_:) async -> Data` on the main actor and write the reply back on the same socket before closing (today the socket is fire-and-forget; check how permission requests already keep a socket open for a reply and reuse that pattern).
4. **Connect from Settings**: Settings → Agents (the existing Claude accounts area) gets, per NotchDeck-enabled Claude account that is not "Never touch", a button "Add NotchDeck tools" / "Remove". It runs, without a shell, `claude mcp add --scope user notchdeck -- <app executable path> --mcp` (or `claude mcp remove --scope user notchdeck`) with `CLAUDE_CONFIG_DIR` set for that account exactly like `HerdrService.configDirEnvironment(for:home:)` does, using `ClaudeCLIResolver.resolveExecutablePath()`. Show the command's result. Never run it for excluded accounts (guard + test). Also add one line to the Privacy page: "Agents you connect can add tasks, read today's agenda and focus state, and show notch messages."
5. **Consent**: nothing is installed automatically; only the button installs.

## Design
New `lazynotch/lazynotch/MCP/MCPBridge.swift` (stdio loop + socket client, pure `MCPBridge.response(for request: Data, forward: (ToolCall) -> Data?) -> Data?` for testing), `MCP/MCPRequestHandler.swift` (app side, pure validation helpers), `MCP/MCPTools.swift` (tool schemas). Settings button in `Views/ClaudeAccountSettingsView.swift`.

## Owned files
New `MCP/*`, `Services/SocketServer.swift` (one branch + reply write), `lazyNotchApp.swift` or `AppDelegate.swift` (early `--mcp` exit only), `Views/ClaudeAccountSettingsView.swift` (one button per account), `Views/PrivacySettingsView.swift` (one line).

## Acceptance
- `MCPBridgeTests`: initialize result shape, tools/list lists exactly the four tools with JSON schemas, unknown method error, tools/call forwarding and the "isn't running" error.
- `MCPRequestHandlerTests`: title length limits, url validation (http(s) only), rate limit 10/min, unknown tool rejected.
- `MCPInstallTests`: argv for add/remove is exact (no shell string), excluded accounts refused, `CLAUDE_CONFIG_DIR` handling mirrors `configDirEnvironment`.
- Build passes; full suite passes.

## Risks for the reviewer
- Any local process that can reach the socket can already post signals; this adds add_task and read-only today/focus. Acceptable only with the limits above.
- `--mcp` early exit must not run any app startup side effect (hook install, migrations, LegacyCleanup).

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: the section "Rules for all five plans" (G1 to G4) and the block "Planner corrections (D5)". Every numbered correction there is binding. Also honour the merge-order table at the end of that file.
