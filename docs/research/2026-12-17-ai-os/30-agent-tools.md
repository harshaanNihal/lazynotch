# 30 - Coding-agent dashboards, orchestrators and companion tools (2026-12-17)

Scope: what the current leaders do that a notch command surface could adopt. Method: web search plus fetches of primary pages where possible. Many sources are vendor pages or comparison blogs, so claims are self-reported. Where I could not confirm a claim I say so. Nothing here was installed or run.

## 1. Landscape in one page

Four layers, each with different relevance to Notchfly.

1. Notch / menu-bar approval apps. Direct competitors. There are at least seven. Notchfly is not alone here.
2. Worktree orchestrators (Conductor, Claude Squad, Orca, Vibe Kanban, Crystal/Nimbalyst, Sculptor). Heavy windows. Notchfly should link into them, not copy them.
3. Cloud agent HQs (GitHub Agent HQ, Cursor Cloud Agents, Codex cloud, Devin, Claude Code cloud routines). They define the vocabulary (mission control, review queue, PR as the unit of done).
4. Hook-based glue (remote approvers over ntfy, cost guards, session replay viewers, handoff files). Small repos that prove which hook events people actually want.

Naming note: a free open-source "NotchDeck" already exists at notchdeck.app (https://www.notchdeck.app/). Notchfly is the renamed product, so no clash, but expect search confusion with older material.

## 2. Direct competitors: notch and menu-bar approval apps

Primary comparison (publisher is a competitor, so it favours itself; dated 3 Dec 2026): https://www.tokens4breakfast.app/alternatives/notch-approval-apps-compared

| App | Notable features (self-reported) | Price/licence | Source |
|---|---|---|---|
| Vibe Island | Allow/Deny card, answers AskUserQuestion by click, plan review with Markdown and feedback from the notch, precise jump to tab/pane/tmux across 20+ terminals, quota for Claude/Codex/Kimi/GLM/DeepSeek, per-event 8-bit sounds with custom packs, about 30 agents | $19.99 one-time; free mode keeps single session, notifications, usage | https://vibeisland.app/ |
| Coucou | Allow/Deny/Always for Claude Code, Allow/Deny for Codex, answers questions, phone approval (iPhone with Face ID, Android), Claude/Codex limits | MIT, optional cloud $9/mo | tokens4breakfast page above |
| CodeIsland | Approve/deny/always, multi-question prompts, jump to terminal, phone approval incl. Apple Watch app, opt-in 5-hour and weekly limits | MIT | same |
| Claude Notch | Enter allows / Esc denies, Touch ID for destructive commands, always-allow per session or per exact command, plan-limit bars with projections, estimated cost per session (today and 7 days), spend caps | PolyForm Noncommercial | same; repo https://github.com/rawsun007/claude-notch |
| Open Island | Approvals, Claude/Codex usage panel; Codex approval hook off by default | GPL-3.0 | same |
| notchcontrol | Claude Code, Codex, Copilot, Gemini CLI; allow once / deny / allow for the rest of the session; tasks, focus timer, music, clipboard, shelf. This is close to Notchfly's own section list | open source | https://github.com/tariqp/notchcontrol |
| Notch Agents, AgentNotch, Pushary Isle, Burnstate, Tokens 4 Breakfast | Variations: follow Codex/ChatGPT read-only; budgets on Pro; fallback bar below menu bar on Macs without a notch | mixed | https://github.com/htgabriel/notch-agents, https://www.agentnotch.app/, https://pushary.com/mac-notch-app |

Takeaways:
- Table stakes now: Allow/Deny/Always, answer AskUserQuestion, jump to the right terminal pane, quota bars. If Notchfly lacks any, that is the first gap.
- Differentiators seen only once or twice: plan review inside the notch, Touch ID gate for destructive commands, exact-command always-allow, spend caps, phone approval, Watch app.
- Nobody is credibly doing: diff/PR/CI glance, "done" summaries, scheduled-agent status, or cross-agent handoff in the notch. Open space.

## 3. Orchestrators (what they teach, not what to copy)

- Conductor (Mac, closed, joined Meta per its changelog title "Conductor is joining Meta"). Runs Claude Code, Codex, Cursor, OpenCode in worktrees. The Checks tab (v0.31.1, 16 Jan 2026) gathers git status, deployments, CI, comments and to-dos into one pre-merge view; later versions added Actions logs, an editable PR page with merge (v0.73.0, 7 Jul 2026), and a setting to treat optional checks as blocking (v0.72.0). Changelog: https://www.conductor.build/changelog/0.73.0-pr-page and https://www.conductor.build/changelog/0.76.0-bug-squashathon. Lesson: "ready to merge" is a single boolean built from CI, comments, deployment and git state. That boolean is notch-sized.
- Claude Squad: tmux plus worktree per agent, AGPL-3.0, `--autoyes` experimental. Lesson: the unit is a named session; auto-yes is a feature people want and a risk. Source: https://www.augmentcode.com/tools/open-source-agent-orchestrators
- Vibe Kanban: board with To Do / In Progress / Review / Done, MCP-driven card creation, 10+ agents. The company behind it announced shutdown on 10 Apr 2026; the project continues community-maintained (same Augment page). Lesson: kanban is loved, but the vendor model failed. Do not build a board; show the four counts.
- Crystal: deprecated Feb 2026 in favour of Nimbalyst (same page). Lesson: standalone worktree GUIs churn fast.
- Sculptor: could not confirm status or features from the sources I reached. Treat as unverified.
- Orca (stablyai, MIT): multiple agents each in own worktree, one prompt fanned out to several agents then pick best, SSH to remote machines, and a mobile companion to monitor agents and get notified on finish. https://github.com/stablyai/orca. Lesson: fan-out and compare is the new dispatch pattern; the phone companion confirms remote notify is expected.
- Herdr (Rust multiplexer): states are blocked (needs input/approval), working, done (finished, unseen), idle (done and seen). Detected via foreground process and terminal output patterns; socket API lets integrations report state; scripts can wait for blocked/done and send the next prompt. https://github.com/ogulcancelik/herdr and https://betterstack.com/community/guides/ai/herdr-ai-agent/. Lesson: "done but unseen" versus "idle" is a good glance semantic Notchfly should mirror exactly, since it is already Herdr-aware.

## 4. Cloud agent HQs

- GitHub Agent HQ / mission control (announced Oct 2025): one dashboard to see all active sessions, start new ones, watch progress, review results across web, VS Code, mobile and CLI; branch controls decide when checks run on agent-created code. https://github.blog/news-insights/company-news/welcome-home-agents/ and https://github.blog/ai-and-ml/github-copilot/how-to-orchestrate-agents-using-mission-control/. Launch-era coverage only; I did not find a late-2026 status update.
- Cursor Cloud Agents (renamed from background agents; one source says Cursor 3.5, 20 May 2026; another says Cursor 3.0 on 2 Apr 2026 introduced the Agents Window; sources conflict). Triggered from Slack, Linear, GitHub or editor. https://dev.to/jangwook_kim_e31e7291ad98/cursor-3-review-background-agents-and-the-agent-first-ide-7me
- Codex cloud tasks: IDE/CLI/web to sandbox to diff or PR. Devin: web, CLI, Slack, Teams, Linear, Jira. Overview: https://resources.rework.com/tools/ai-coding/best-background-coding-agents-2026. I found no source on their notification or review UX; unverified.
- Claude Code cloud scheduled tasks (formerly routines): saved prompt plus repos plus connectors, run on cron, one-time, API or GitHub triggers; also desktop scheduled tasks and in-session `/loop`. https://code.claude.com/docs/en/web-scheduled-tasks and https://code.claude.com/docs/en/routines. Lesson: scheduled agents exist and run while the laptop is closed, so the notch has no process to watch locally; it must poll or receive pushes.
- Claude Code Remote Control: connects claude.ai/code or the mobile app to a local session (v2.1.51+, research preview). https://code.claude.com/docs/en/remote-control. A user-filed request says the push has no actionable Approve/Deny buttons: https://claudeissues.com/issue/62458-feature-request-actionable-approve-deny-on-mobile-push-for-permission-prompts (status may have changed). That gap is why the third-party approvers exist.

## 5. Hook glue worth studying

- Remote approve over ntfy: claude-remote-approver uses a PermissionRequest hook, publishes to a random 128-bit ntfy topic with Approve / Always Approve / Deny buttons, waits on a response topic, defaults to 120 s (300 s for plan approval), and on failure or timeout returns `ask` so the normal terminal prompt appears. AskUserQuestion options become buttons. Caveat: commands and paths transit ntfy.sh unless self-hosted. https://github.com/yuuichieguchi/claude-remote-approver. Others: claude-ntfy-hook (adds "always" to permissions.allow) https://adrian-gomez.github.io/claude-ntfy-hook/, Forge Remote (shows risk level) https://apps.apple.com/dk/app/forge-remote/id6760141378.
- Cost guards: no built-in dollar cap in Claude Code hooks. Official option is gateway spend limits (warn at 75% and over 95%, 429 at cap) https://code.claude.com/docs/en/claude-apps-gateway-spend-limits. Community: PreToolUse budget gates (cost-gate https://socket.dev/npm/package/cost-gate), claude-session-budget (5-hour block, estimates), agent-bill-guard local proxy for Claude Code and Codex (authors argue hooks cannot reliably know session spend) https://paprika-org.github.io/agent-bill-guard/. Usage monitors: ccusage-based menu bar apps (CCUsageMenu, Burnt with daily budget bar, Pacer with "at this pace today ends at about $X" projection) https://github.com/uakihir0/CCUsageMenu, https://github.com/mafex11/burnt, https://ericandrechek.github.io/Pacer/.
- Session replay: claude-replay (HTML replays across Claude Code, Cursor, Codex, Gemini, OpenCode, Kimi) https://pypi.org/project/claude-replay/, Apache SkyWalking AI Sessionizer (Sep 2026) https://skywalking.apache.org/blog/2026-09-03-ai-sessionizer-first-look/, claude-code-history-viewer https://github.com/jhlee0409/claude-code-history-viewer. All are windows or browser tools. Not notch material beyond a "open replay" link.
- Handoff: file-based, e.g. `.agent-handoff/latest.md` (https://github.com/TStansel/handoff), handoff-agent on PyPI, and the AGENTS.md canonical plus CLAUDE.md import pattern (https://dev.to/pederaa/agentsmd-vs-claudemd-which-context-file-should-your-coding-agents-use-in-2026-2ngb). No official cross-agent handoff exists; secret leakage in transferred transcripts is unaddressed.
- Hooks API: PermissionRequest, Notification, Stop, SubagentStop and others are documented at https://code.claude.com/docs/en/hooks. A PermissionRequest hook returning allow answers on the user's behalf, which is what every approver relies on. The docs now appear to fold plugin hooks into a "mods" concept; I could not verify marketplace mechanics.
- Voice: Claude Code has built-in `/voice` dictation (hold or tap; rolled out from 3 Mar 2026; not in SSH or web) https://code.claude.com/docs/en/voice-dictation and https://techcrunch.com/2026/03/03/claude-code-rolls-out-a-voice-mode-capability/. System-wide dictation tools (Wispr Flow, superwhisper, Spokenly) already cover terminals. Voice streams audio to vendors. Not a notch job.

## 6. Feature extraction by requested theme

| Theme | Best existing example | Notch-sized slice |
|---|---|---|
| Approvals and policies | Claude Notch (exact-command always-allow, Touch ID), Vibe Island plan review | Per-command and per-session always-allow, risk label, optional Touch ID for destructive patterns |
| Queues / kanban | Vibe Kanban, Herdr states | Four counters (blocked, working, done-unseen, idle), no board |
| Diff / PR glance | Conductor Checks tab and PR page | One line: files changed, +/-, CI state, review state; click opens the PR |
| Test / CI status | Conductor, Agent HQ branch checks | CI dot per agent branch via `gh` |
| Cost guards | Claude Notch caps, Pacer projection, cost-gate | Daily soft budget with projection and a warning; hard stop only via opt-in hook |
| Session replay | claude-replay, Sessionizer | Out of scope; link out |
| Handoff | handoff files, AGENTS.md | "Hand off to..." writes a brief and dispatches via existing Dispatch |
| Notifications and routing | Vibe Island sound packs, Orca mobile, ntfy | Per-event sound/quiet rules, route to phone only when away |
| "Agent done" summary | Agent HQ review results | Last assistant message, files changed, test result, in one card |
| Context sharing | AGENTS.md, handoff dirs | Skip (see below) |
| Scheduled agents | Claude routines, Codex automations (unverified) | Read-only "next run / last run" row |
| Remote approve | claude-remote-approver, Coucou, CodeIsland | Optional self-hosted ntfy or local-network relay with timeout fallback to terminal |

## 7. Ranked candidate features for Notchfly

Format per brief: name; source products; problem; fit; effort; risks. Fit is judged against PRODUCT.md principles (glanceable, quiet until it matters, optional sections, local-first). I did not re-read PRODUCT.md beyond the brief's summary.

1. **Fleet state taxonomy: blocked / working / done-unseen / idle**
   - Sources: Herdr, Vibe Island.
   - Problem: glance answer to "which agent needs me" without opening anything.
   - Fit: high. It is the core glance and already Herdr-aware.
   - Effort: S (if Notchfly already tracks "seen"; otherwise M).
   - Risks: state detection drift per agent; keep it hook- and Herdr-socket-driven, not screen scraping.

2. **Exact-command and per-session "always allow" with a risk label**
   - Sources: Claude Notch, Coucou, CodeIsland, notchcontrol, claude-ntfy-hook.
   - Problem: approval fatigue, which drives people to unsafe auto-yes flags.
   - Fit: high. Table stakes plus a safety story.
   - Effort: S to M.
   - Risks: writing allow rules into settings is a persistence side effect; show what was added and make it revocable.

3. **"Agent done" card: summary, files changed, test result**
   - Sources: Agent HQ review results, Conductor PR page.
   - Problem: finishing is the moment the user returns; today it is a bare notification.
   - Fit: high.
   - Effort: M (Stop hook plus last assistant message plus `git diff --stat`).
   - Risks: reading transcripts is private; keep local, truncate, never upload.

4. **PR and CI glance per agent branch (ready-to-merge dot)**
   - Sources: Conductor Checks tab, Agent HQ branch controls.
   - Problem: knowing whether the agent's branch is mergeable without opening GitHub.
   - Fit: high; unique among notch apps.
   - Effort: M (`gh` polling, cache, rate limits).
   - Risks: needs GitHub auth the user already has; battery from polling, so poll only for branches with a live agent.

5. **Answer questions and review plans in the notch (AskUserQuestion, ExitPlanMode)**
   - Sources: Vibe Island, CodeIsland, Coucou, claude-remote-approver.
   - Problem: plan approval and multi-choice questions are the other big blockers besides permissions.
   - Fit: high if not already shipped.
   - Effort: M (Markdown rendering in a small panel).
   - Risks: long plans do not fit 185pt; open a drop-down panel, not the notch.

6. **Daily budget with pace projection and soft warning**
   - Sources: Pacer, Burnt, Claude Notch spend caps, Tokens 4 Breakfast.
   - Problem: runaway cost and limit surprise; Notchfly already shows usage and cost.
   - Fit: high (extends existing Fleet usage).
   - Effort: S to M.
   - Risks: cost is estimated from local logs; label as estimate. Do not claim a hard cap without a proxy or hook.

7. **Jump to exact pane (Herdr/tmux/terminal) from any agent row**
   - Sources: Vibe Island (20+ terminals), CodeIsland.
   - Problem: seeing a blocked agent is useless without landing on it.
   - Fit: high; Herdr and tmux give a real edge over terminal-agnostic apps.
   - Effort: S for Herdr/tmux, L for the long tail of terminals.
   - Risks: Accessibility/AppleScript permissions; keep to Herdr/tmux first.

8. **Phone approve via self-hosted or local relay, with terminal fallback**
   - Sources: claude-remote-approver, Coucou, CodeIsland, Forge Remote, Orca mobile.
   - Problem: approvals block agents when the user leaves the desk.
   - Fit: medium. Wanted, but it brings a server and a security model.
   - Effort: L.
   - Risks: commands and paths leave the machine via ntfy.sh unless self-hosted; spoofed approvals; always timeout to `ask`. Opt-in only, off by default.

9. **Per-event notification rules (quiet hours, sound per event, only-when-away)**
   - Sources: Vibe Island sound packs, Orca notify-on-finish.
   - Problem: "quiet until it matters" needs routing, not just volume.
   - Fit: medium to high.
   - Effort: S.
   - Risks: setting sprawl; ship three presets, not a matrix.

10. **Scheduled agents: read-only next/last-run row**
    - Sources: Claude Code routines and desktop scheduled tasks, Codex automations (unverified).
    - Problem: cloud runs have no local process, so users do not know they failed.
    - Fit: medium. Fits Day plus Fleet.
    - Effort: M to L (no stable local API found; may require polling an undocumented surface).
    - Risks: depends on APIs I could not confirm; defer until a documented endpoint exists.

11. **Fan-out dispatch: one prompt to N agents in separate worktrees, compare**
    - Sources: Orca, Claude Squad, Conductor.
    - Problem: "try it with Claude and Codex and pick the better result".
    - Fit: medium. Extends Dispatch; risks becoming an orchestrator.
    - Effort: L.
    - Risks: worktree management is a product in itself; consider calling Herdr, Orca, or Conductor instead of owning it.

12. **Handoff: "continue this in Codex" writes a brief file and dispatches**
    - Sources: TStansel/handoff, handoff-agent, AGENTS.md pattern.
    - Problem: switching agent when one hits a quota or stalls.
    - Fit: medium. Niche but sticky once used.
    - Effort: M.
    - Risks: transcripts can contain secrets; summarize rather than copy, and show the brief before sending.

13. **Touch ID gate for destructive commands**
    - Sources: Claude Notch.
    - Problem: a stray Enter can approve `rm -rf`.
    - Fit: medium. Cheap safety signal.
    - Effort: S (LocalAuthentication).
    - Risks: friction; only for a short built-in destructive pattern list.

Not recommended:
- Kanban board, session replay viewer, shared agent memory store, built-in voice, Android/Watch apps. Each is a window-sized or service-sized product that other tools do better, and each moves Notchfly away from glanceable and local-first. Link out (replay tools, system dictation, AGENTS.md) rather than build.
- Auto-yes style blanket approval. Claude Squad's `--autoyes` is flagged experimental by its own review; Notchfly's value is a safer path than that.

## 8. Open questions and unverified items

- Sculptor, Terragon, Factory, Amp and OpenCode were not reached in this pass; no claims made about them.
- Codex cloud and Devin notification/review UX and Codex automations: only secondary sources.
- Conductor changelog index and archive disagree on the latest version (0.78.0 in July vs 0.92.0 in October 2026); I cite only entries with stated dates.
- Cursor release naming conflicts across sources.
- Whether the official Claude mobile app can approve tool permissions: no official confirmation either way; a user-filed issue says no.
- Competitor feature claims come from their own sites; check by trial before treating any as a gap in Notchfly.
