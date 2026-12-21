
# Notch app strategy: business and hard technical bets

## What the research says
- **The single-Mac notch monitor is a commodity.** At least eight rivals do monitor, approve and jump-to-terminal: Vibe Island (25 agents, SSH remote, $19.99 one-time), AgentPeek (about $9 one-time), Code Island (17 agents), Vibe Notch, Bezel, Chimlo, Pushary and Runnock. Sources: https://github.com/vibeislandapp/vibe-island, https://vibeisland.app/, https://www.producthunt.com/p/agentpeek/agentpeek-2, https://rifqiakrm.github.io/code-island/
- **The top complaint is missed prompts.** One developer running 3–4 sessions loses "which terminal is blocked on a permission prompt" for 10+ minutes; another says the shared git tree breaks first. Source: https://www.producthunt.com/p/vibecoding/running-3-4-claude-code-codex-sessions-at-once-what-breaks-first-for-you
- **Hooks are unstable.** PermissionRequest behaviour has regressed across Claude Code versions with no changelog note. Sources: https://claudeissues.com/issue/74256-bug-permissionrequest-hook-allow-for-exitplanmode-is-ignored-since-v2-1-199-plan, https://claudeissues.com/issue/54582-permissionrequest-hooks-silently-deny-in-remote-control-when-registered-with-no
- **The vendor is moving in.** Anthropic shipped a terminal agent view in May 2026, but it is Claude-only. Source: https://code.claude.com/docs/en/agent-view
- **Licence constraint.** The README credits an upstream GPL-3.0-only repo (`sk-ruban/notchi`), so this looks like a fork. If so, you cannot dual-license or sell closed add-ons inside the app. Revenue has to come from separate services that talk to it over a protocol (a relay, a phone app, team infrastructure) plus sponsorship.

General notch apps (NotchNook, Alcove, Boring Notch) compete on media and file shelves; my searches found no usable user complaints about them, only affiliate comparisons.

## Ranked ideas

### 1. Relay: approvals across machines and on your phone (ambitious bet)
- **What it is:** Pair the Mac with a phone and with remote hosts (SSH boxes, dev containers, a second Mac). Agents running anywhere appear as creatures in one notch, and blocked prompts follow you to the phone when the Mac is idle. Traffic is end-to-end encrypted through a relay that is free to self-host and paid when hosted.
- **Evidence:** A cluster of single-purpose tools exists for exactly this (https://github.com/yuuichieguchi/claude-remote-approver, https://guides.happier.dev/how-to-approve-claude-permissions-from-your-phone). Vibe Island already sells SSH remote. Anthropic's Remote Control only covers Claude.
- **Fit:** `SocketServer` already sits behind the `AgentHookEventSource` protocol, so add a `RelayEventSource` that feeds the same `AgentHookEnvelope`. Remote hosts run the existing `Resources/lazynotch-hook.sh` against an SSH-forwarded socket. Use `Network.framework` and `CryptoKit` for pairing; the phone app and relay are separate programs, so GPL does not block charging for them.
- **Effort:** L. **Risk:** a remote "approve" is a remote code execution button, so one security bug ends trust in the product.

### 2. Approval policy with an audit trail
- **What it is:** Local rules answer low-risk requests automatically (read-only tools, allow-listed commands per repo) and queue the rest as one batch card. Every automatic and manual decision goes into a searchable log. A repo can ship a shared policy file.
- **Evidence:** Permission fatigue is widely written about; one hook author reports about 60% fewer prompts (https://dev.to/codecoincognition/til-one-claude-code-hook-that-auto-approves-safe-commands-and-kills-the-yes-fatigue-5cn8, https://spin.atomicobject.com/permission-fatigue-claude-code/). Claude's auto mode solves this for Claude only (https://www.anthropic.com/engineering/claude-code-auto-mode).
- **Fit:** The socket handler already returns a reply (`AgentHookEnvelopeHandler` returns `Data?`), and `HookEvent` carries `tool`, `toolInput`, `permissionMode` and `permissionSuggestions`. Add a `PolicyEngine` consulted in `LazyNotchStateMachine` before a request surfaces.
- **Effort:** M. **Risk:** one wrong auto-allow of a destructive command; default to deny-on-doubt and no shell wildcards.

### 3. Hook health check and compatibility feed (quick win)
- **What it is:** On launch and after any CLI update, the app sends a test event through each installed hook and shows a clear status per agent: working, degraded or broken, with the CLI version. A small signed compatibility file, fetched alongside the Sparkle feed, flags known-bad CLI versions before users hit them.
- **Evidence:** The hook regressions above. Silent failure is the worst case for a tool whose promise is "you won't miss a prompt".
- **Fit:** Extend `AgentHookInstallStatus` in `AgentProviderAdapter.swift` with a degraded case. `ClaudeCLIResolver.resolveVersion` and `CodexHookStatusService` already exist; `UpdateManager` handles the feed.
- **Effort:** S. **Risk:** an ongoing maintenance treadmill, though that treadmill is also what sponsors would pay for.

### 4. Collision warnings (quick win)
- **What it is:** When two live agents share a working tree, or one is about to edit a file another touched in the last few minutes, their creatures show a link and the panel names the file. One click opens both panes.
- **Evidence:** "The first thing to break is the git tree" (Product Hunt thread above); https://dev.to/stravukarl/what-actually-breaks-when-you-run-5-claude-code-agents-in-parallel-1lbd
- **Fit:** `SessionStore.sortedSessions` has each `cwd`, `GitBranchReader` resolves the tree, and PreToolUse events carry file paths in `toolInput`. Reuse `TerminalJumpService` for the jump.
- **Effort:** S. **Risk:** false alarms in monorepos; needs a per-repo mute.

### 5. Open adapter format for new agents
- **What it is:** Publish the hook envelope as a versioned spec and let an agent be added by a declarative adapter file (event name mapping, hook install location, transcript path) instead of a Swift type. Ship a test kit so community adapters can be verified.
- **Evidence:** Rivals advertise 17–25 agents against this app's four. A small team cannot win that count alone; a community can.
- **Fit:** `NormalizedAgentEvent` already holds per-provider mapping tables (`codexEvent`, `devinEvent`), and `HookConfigJSON`/`HookFile` handle installs. Generalise them into a `DeclarativeProviderAdapter`.
- **Effort:** M. **Risk:** low-quality adapters damage the "it just works" reputation; gate them with the health check from idea 3.

### 6. Team pack
- **What it is:** Organisations push settings and a baseline policy by MDM, and the app exports approvals, session counts and cost as OpenTelemetry to the company collector. Sold as a support contract with signed builds and the hosted relay, not as a licence.
- **Evidence:** Teams already build Grafana dashboards for this, and client-side cost estimates do not match billing (https://grafana.com/grafana/dashboards/25340-claude-code/, https://code.claude.com/docs/en/analytics). I found tooling, not direct manager complaints, so demand here is inferred.
- **Fit:** Managed `UserDefaults` keys for `AppSettings`; an OTLP/HTTP exporter over `URLSession` fed by `CostHistoryStore` and the audit log from idea 2.
- **Effort:** M. **Risk:** developers reading it as surveillance; export aggregates only, never prompts.

## Business model
- **Core app:** free, GPL, signed, distributed by DMG and Homebrew.
- **Individuals:** sponsorship plus a hosted relay subscription of a few dollars a month.
- **Teams:** per-seat support and relay contract.
- **Avoid:** a one-time licence. Rivals have already priced that at $9–$20, and anyone can rebuild GPL source.

## My #1 pick: Relay
It is the only idea that:
- creates a paid component GPL cannot commoditise (hosted infrastructure and a phone app);
- answers the best-evidenced complaint (prompts missed for ten minutes);
- stays valuable when Anthropic improves its own Claude-only views, because it spans agents and machines.

Ideas 2 and 3 should ship first, because remote approval is only safe on top of a policy layer and a trustworthy hook status.

## One thing to stop
Stop probing Claude subscription limits with the user's OAuth token. `ClaudeUsageService.swift` reads the Claude Code credential, calls `api/oauth/usage`, and as a fallback posts a one-token message to `v1/messages` with a user agent taken from `ClaudeCLIResolver.resolveUserAgent()`. Anthropic banned subscription OAuth use by third-party tools in February 2026 (https://www.theregister.com/2026/02/20/anthropic_clarifies_ban_third_party_claude_access). I did not find a case of a usage tracker being blocked, but a shipped product should not bet its users' accounts on it. Derive usage from local transcripts, which `ClaudeCostScanner` already reads, or from an official endpoint.
