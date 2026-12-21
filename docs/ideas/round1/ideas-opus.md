# Ideas from Opus

## 1. Attention ear (quick win, closed notch)

**What it is.** A new closed-notch slot shows one number, the count of sessions waiting on you for a permission or a question, across Claude, Codex and Devin. The number takes the colour of the account that is waiting. While the Planner focus timer runs, the same ear shows the mm:ss countdown instead, and completion sounds go quiet. Permission sounds still play.

**Why it matters.** With many agents in Herdr, "who is blocked on me" is the question that matters at a glance, and six sprites don't answer it.

**How.** Add `case attention` to `Models/NotchSlotContent.swift`. `AppSettings.notchLeftContent` and `notchRightContent` already let the user pick it. Count sessions in `SessionStore` whose state is waiting for input after a `PermissionRequest`, and take the colour from `ClaudeAccount`'s `ClaudeAccountColor`. `FocusTimer.shared` is a singleton that only `PlannerView` reads today. Read its `remaining(at:)` in the ear, and have `SoundService.playNotificationSound` skip non-permission sounds while the timer's `phase` is running.

**Effort / risk.** S. The ear is narrow, so a number plus a countdown has to fit in about 30pt.

## 2. Herdr-aware sessions

**What it is.** Clicking a session row lands on the exact Herdr pane that agent runs in, not only the terminal app. Antigravity (`agy`) agents running in Herdr also appear as mascots, with idle, working, blocked and done states, even though `agy` has no hooks.

**Why it matters.** The owner runs Claude Code and `agy` side by side in Herdr. lazyNotch sees only the Claude half, and a jump only raises the terminal app.

**How.** Herdr sets `HERDR_PANE_ID` in every pane it manages, and hook subprocesses inherit it. `Resources/lazynotch-hook.sh` forwards it the same way it forwards `CLAUDE_CONFIG_DIR`. Add the field to the hook envelope in `Models/HookEvent.swift` and to `SessionData`. `TerminalJumpService.jump(to:)` first tries `herdr agent focus <pane-id>`, then falls back to its current `activateProcess` path. For `agy`, poll `herdr agent list` through `ProcessRunner` every few seconds and map its states to `LazyNotchState` under a new `AgentProvider` case. Resolve `/opt/homebrew/bin/herdr` the way `ClaudeCLIResolver` finds `claude`, because GUI apps don't get the shell's PATH.

**Effort / risk.** M. I did not check whether the herdr CLI reaches the server from outside a Herdr pane, where there is no inherited socket context. That is the first thing to test. The list output format may also change between Herdr versions.

## 3. Desk ear for Project A and Project B

**What it is.** When an Project A run is in progress, one ear shows a small progress ring with the ticker, filling over the usual 13 to 18 minutes. When the run ends, a sound plays and the ear shows the rating (Buy, Hold, and so on) for a few seconds. Clicking it opens the run at `127.0.0.1:4900`. The expanded panel gets a "Local" row with paper equity from Project A and a reachability dot for Project B at `:4477`.

**Why it matters.** Project A runs are long and cost credits, and the owner works on something else meanwhile.

**How.** Project A has `GET /api/job`, which returns `status`, `request`, `events` and `startedAt`. It also has an SSE stream at `/api/job/events` that sends `{type: "done", runId, order}` or `{type: "failed"}`. Its server accepts the `127.0.0.1:4900` Host header. Poll with `URLSession` every 10 seconds; move to SSE only if stage names matter. Use `GET /api/paper` for equity. For Project B, a request with a 1-second timeout is enough. Read-only GETs only.

**Effort / risk.** M. It depends on a private API the owner can change without noticing that lazyNotch uses it. I haven't checked the exact shape of `order`.

## 4. Command bar (ambitious bet)

**What it is.** The Option-Cmd-R box becomes the owner's Spotlight for agents. Plain text keeps today's `claude -p` behaviour. `@lazynotch fix the tooltip delay` opens a new Herdr pane in that repo, starts Claude Code there and sends the prompt. `run RELIANCE` shows a confirmation, then starts an Project A run. `open project-b` opens the tool. Four built-in verbs, no plugin system.

**Why it matters.** Raycast is gone, and "start an agent on repo X with this prompt" is the action the owner repeats most. Today it takes a terminal, a split and a paste.

**How.** Parse the input in `Ask/AskStore.swift` before it reaches `ClaudeAskRunner`. Take repo names from the `cwd` values `SessionStore` has already seen, so no repo config is needed. For `@repo`, run `herdr pane split`, then `herdr agent start --kind claude`, then `herdr agent prompt`. The new `claude` must get `CLAUDE_CONFIG_DIR` set to the account `ClaudeAskRunner` already picks, which excludes `~/.claude`. `run` POSTs `/api/runs` with `content-type: application/json` only after an explicit confirm, because each run spends LLM credits.

**Effort / risk.** L. The risk is scope creep into a launcher framework. Keep the verbs hardcoded and stop at four. It also depends on the open Herdr question in idea 2.

## 5. Rename and own mascot

**What it is.** Rename the app and bundle, and replace the three borrowed sprite families with one personal mascot coloured by account.

**Why it matters.** The owner asked for an app that represents them.

**How.** A new sheet for `SpriteSheetView`. Move `SocketServer.resolvedSocketPath` and `HookInstaller` to the new Application Support folder, and remove the old hook entries from `~/.claude-personal` only, never `~/.claude`.

**Effort / risk.** S for the rename, M with art. Moving the hook path can leave orphaned hooks in a profile.

## #1 pick

The attention ear. Approving and denying from the notch already works (`SessionStore` sends the `allow`/`deny` reply over the socket), so the one missing piece is knowing, with the notch closed, that a request is waiting. It is a single slot case on top of code that already exists.
