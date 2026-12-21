# Demand signals: what multi-agent developers say they want (2026-12-17)

Scope: public discussion from 2025 to 2026 about running several coding agents (Claude Code, Codex, Cursor, Copilot CLI, Grok Build) and what those developers complain about or ask for. Feeds the BRIEF's question: which features would genuinely improve Notchfly.

## Method and limits (read first)

- Done with WebSearch (about 14 queries) and WebFetch on primary pages. Results were mostly DEV Community, Product Hunt, GitHub, claudeissues.com mirrors of Claude Code GitHub issues, community.openai.com forum threads, and third-party blogs.
- No direct Hacker News, Reddit, or X threads came back. Several queries targeted them and returned nothing usable, so no HN or Reddit links below are cited. Treat the "counts" as distinct sources found in this search, not platform-wide volume. A follow-up pass with direct HN (Algolia) and Reddit search is needed before trusting the ranking to the decimal.
- Verified by fetch: Anthropic's auto-mode post, and GitHub issue #9878.
- Search snippets only (not fetched, treat as unverified): The Register (Jan 2026) and DevClass (Apr 2026) on usage limits, OpenAI's Codex mobile supervision (May 2026), the MacRumors rate-limit story (its fetch returned an unrelated article, so I did not rely on it), and the cost and notification figures in the blog posts.

## Themes ranked by how often they appear

Counts are distinct sources in this search. Weights are rough.

| # | Theme | Distinct sources | Strength of evidence |
|---|---|---|---|
| 1 | Agent is blocked or stalled and nobody notices (missed prompts, silent hangs) | about 20 | Strong, primary GitHub and forum requests |
| 2 | Approval fatigue, too many prompts to click | about 8 | Strong, Anthropic's own admission |
| 3 | Want to approve or answer from a phone or elsewhere | about 10 | Strong demand, many competing tools |
| 4 | Losing track of many parallel sessions, need one overview | about 8 | Medium to strong |
| 5 | Usage and rate limits hit without warning; cost surprises | about 8 | Strong, but several sources are snippets |
| 6 | Notch and menu-bar notifiers already exist, crowded field | about 13 products | Market signal: the space is contested |
| 7 | "What did the agent do while I was away" summaries and review | about 4 | Weaker, mostly blog-level |
| 8 | Context switching between terminal, tabs and worktrees | about 4 | Weaker |

## Evidence by theme

### 1. Blocked agents go unnoticed (strongest)

- Anthropic issue #9878, opened Oct 18, 2025, "Notifications for task completion and when awaiting user response". Opening line: "When delegating complex tasks to Claude Code, I often multitask (e.g., watching videos, working on other things) while Claude works. However, I need to constantly check back to see if..." It was closed as a duplicate of #6454. https://github.com/anthropics/claude-code/issues/9878 (fetched)
- Issue #30766 argues that without a notification dot, there is no way to know a task finished without checking back. https://github.com/anthropics/claude-code/issues/30766 (search snippet)
- Mirrored requests still open or recently active: "System notifications when Claude needs attention or completes tasks" https://claudeissues.com/issue/26581-feature-request-system-notifications-when-claude-needs-attention-or-completes-ta ; "Mobile push notifications when Claude Code finishes a task or requires input" https://claudeissues.com/issue/72348-feature-mobile-push-notifications-when-claude-code-finishes-a-task-or-requires-i ; "[FEATURE] Add default notification hooks for user input/approval states" https://claudeissues.com/issue/12124-feature-request-add-default-notification-hooks-for-user-input-approval-states (search snippets)
- Silent stalls: "[BUG] /btw command: permission prompts not displayed, agent hangs indefinitely" https://claudeissues.com/issue/33313-bug-btw-command-permission-prompts-not-displayed-agent-hangs-indefinitely ; "Background agents get stuck on permission denied instead of exiting cleanly" https://claudeissues.com/issue/20138-bug-background-agents-get-stuck-on-permission-denied-instead-of-exiting-cleanly (search snippets)
- Codex: issue #4998 asks for a native notification when a long task finishes, with a time threshold https://github.com/openai/codex/issues/4998 ; #8189 reports the notify command runs but desktop notifications often do not appear on WSL2, so approval prompts go unseen and sessions stall https://github.com/openai/codex/issues/8189 (search snippets)
- Codex forum: "Codex approval requests should trigger mobile push notifications" https://community.openai.com/t/codex-approval-requests-should-trigger-mobile-push-notifications/1381134 . Sound request: https://community.openai.com/t/codex-feature-request-make-a-sound-when-action-is-needed-from-the-user/1368402 (search snippets)
- Practitioner posts: "Claude Code kept getting stuck while I was AFK" https://dev.to/mdpp/claude-code-kept-getting-stuck-while-i-was-afk-heres-how-i-fixed-it-with-hooks-k9l ; "Stop babysitting Claude Code" https://dev.to/rashwanlazkani/stop-babysitting-claude-code-native-macos-notifications-for-the-vs-code-extension-2ceo . One post describes returning 40 minutes later to find the agent stopped three minutes in. (search snippets)
- Reported (single blog, unverified): macOS notification banners disappear after about 5 seconds, so a missed one is a missed prompt.

Notchfly today: Fleet already shows permission requests and live state. The gap is reliability and reach (see 3 and 8).

### 2. Approval fatigue

- Anthropic's auto-mode post: "Over time that leads to approval fatigue, where people stop paying close attention to what they're approving." and "in practice users accept 93% of them anyway." (fetched) https://anthropic.com/engineering/claude-code-auto-mode . The 93% refers to manual prompts in default mode. A Digg summary repeats it, and the number has no published method beyond this post.
- Dev posts: "Continue? (y/n): why AI permission fatigue is the biggest UX crisis nobody's measuring" https://dev.to/akaranjkar08/continue-yn-why-ai-permission-fatigue-is-the-biggest-ux-crisis-nobodys-measuring-o5 ; one author reports pressing "y" 87 times in a 45-minute session, a figure from a dev post (unverified). https://dev.to/codekingai/my-coding-agent-asked-permission-for-every-tiny-step-4a07 (search snippet)
- Workarounds people reach for: allowlists in settings.json, auto mode, and `--dangerously-skip-permissions`. Allowlist guides: https://dev.to/echoforgex/stop-approving-every-claude-code-command-a-claudesettingsjson-1kce ; https://dev.to/codecoincognition/til-one-claude-code-hook-that-auto-approves-safe-commands-and-kills-the-yes-fatigue-5cn8 (search snippets)
- Permission fatigue framed as a security problem, not only UX: https://spin.atomicobject.com/permission-fatigue-claude-code/ (search snippet)

### 3. Approve or answer from anywhere

- OpenAI: mobile supervision for Codex in the ChatGPT app, reported 14 May 2026, to approve actions from a phone. Source is a news summary: https://yourstory.com/ai-story/openai-coders-approve-ai-work-from-anywhere (search snippet, unverified against OpenAI).
- OpenAI forum: a user asks for push notifications when a remote session stalls on a permission request. OpenAI replied it could not promise a timeline. https://community.openai.com/t/push-notifications-for-permission-requests-during-remote-sessions/1387205 (search snippet)
- Cursor forum: "Can't approve/reject agent actions from the iOS app" https://forum.cursor.com/t/can-t-approve-reject-agent-actions-from-the-ios-app/176268 (search snippet)
- Third-party answers, which show the demand is being met outside the vendors: Greenlight https://apps.apple.com/us/app/id6758998897 ; Leash https://apps.apple.com/app/id6781553106 ; Grass https://codeongrass.com/blog/approve-deny-coding-agent-action-mobile/ ; Nudge https://apps.apple.com/app/id6759253284 ; DIY hook via ntfy.sh https://dev.to/dan_288d398451d57/approve-claude-code-permission-requests-remotely-3bgm and https://dev.to/coa00/how-i-built-a-mobile-approval-system-for-claude-code-so-i-can-finally-leave-my-desk-1ida (search snippets)
- Claude Code channels: a post says channels cannot approve permissions from a phone, which suggests a gap. https://dev.to/yurukusa/claude-code-channels-cant-approve-permissions-from-your-phone-heres-what-can-5gb3 (search snippet)

### 4. Losing track of parallel sessions

- Product Hunt, asked of 3-4 concurrent sessions: "what breaks first for you?" The answer centres on losing track of which terminal is blocked and which spec each session follows. https://www.producthunt.com/p/vibecoding/running-3-4-claude-code-codex-sessions-at-once-what-breaks-first-for-you (search snippet)
- A user runs Claude Code, Cursor and Copilot and needs three separate tabs to see what is running. "There is no unified way to know what's happening across them." https://www.producthunt.com/p/general/how-do-you-stay-aware-of-what-your-ai-coding-agents-are-doing-2 (search snippet)
- Dev post: "Parallel agents need a dashboard, not chat" https://dev.to/tl77/parallel-agents-need-a-dashboard-not-chat-4ic3 (search snippet)
- Anthropic shipped Agent View (`claude agents`) on 11 May 2026, one screen for background sessions showing what is running and what needs input. https://claude.com/changelog/claude-code-agent-view ; docs https://code.claude.com/docs/en/agent-view . Its docs say subagents are not listed as separate rows, and interactive sessions in other terminals only appear after they are backgrounded. This is a gap a notch overview can cover.
- Critique of Agent View: reviews bottleneck is the real limit, not spawn capacity, and per-session cost is not live. https://dev.to/pickuma/claude-code-agent-view-why-developers-arent-sold-on-anthropics-new-cli-dashboard-4h4f (search snippet)
- Third-party dashboards: Grok Build "run 8 parallel agents from one screen" https://dev.to/akaranjkar08/grok-build-agent-dashboard-run-8-parallel-coding-agents-from-one-screen-32bf (search snippet)

### 5. Usage limits and cost surprises

- Register, 5 Jan 2026: "Claude devs complain about surprise usage limits, Anthropic blames expiring bonus" https://www.theregister.com/2026/01/05/claude_devs_usage_limits/ (search snippet)
- DevClass, 1 Apr 2026: Anthropic admits users hit usage limits "way faster than expected" https://www.devclass.com/ai-ml/2026/04/01/anthropic-admits-claude-code-users-hitting-usage-limits-way-faster-than-expected/5213575 (search snippet)
- GitHub issues (via claudeissues mirrors): #27310 "Max 20 user: usage limits make sustained research work inaccessible" https://claudeissues.com/issue/27310-max-20-user-usage-limits-make-sustained-research-work-inaccessible-data-backed-f ; #20767 "Pro quota significantly reduced: limit reached in ~20 prompts per 5 hours" https://claudeissues.com/issue/20767-bug-claude-code-pro-quota-significantly-reduced-limit-reached-in-20-prompts-per ; #16270 usage limits bugged after double-limits expired https://claudeissues.com/issue/16270-bug-usage-limits-bugged-after-double-limits-expired-on-new-years (search snippets)
- Multi-agent cost: one guide says running four agents multiplies token spend by four, and the dashboard does not show per-session cost live. https://dev.to/pickuma/claude-code-agent-view-why-developers-arent-sold-on-anthropics-new-cli-dashboard-4h4f (search snippet). Another suggests tracking spend across sessions, not one. (search snippet)

### 6. Crowded notch and menu-bar field (market signal)

Products already doing some version of this, found in search: AgentBar https://github.com/jreed91/agentbar ; Nudgy https://github.com/Hamma111/nudgy ; ClaudeDot https://github.com/poorfish/ClaudeDot ; Muster (alert stays until answered, answer from notification) https://raw.githubusercontent.com/josefchen/muster/main/README.md ; Claude Status Bar https://github.com/m1ckc3s/claude-status-bar ; lazyNotch (characters, cost and quota over 30 days) https://github.com/sk-ruban/notchi ; Vibe Notch (approve or deny from the notch, macOS 15.6+) https://sourceforge.net/mirror/vibe-notch/ ; AgentNotch https://github.com/Kumario1/agentNotch ; AgentPeek https://www.producthunt.com/posts/agentpeek-2 ; Notchcode (glow when input needed, focus terminal) https://www.producthunt.com/p/notchcode/notchcode ; Chimlo (answer Claude's questions from the notch) https://www.producthunt.com/p/chimlo-agents-in-your-macbook-notch/chimlo ; NotchFox (file shelf and clipboard too) https://www.producthunt.com/products/notchfox (all search snippets).
Implication: "notch shows agent status" is table stakes. Differentiation has to come from reliability, answering in place, and cross-agent cost and limits.

### 7. What did the agent do

- LangChain forum: do people keep traces, task status and review outcomes together? No consensus. https://forum.langchain.com/t/how-do-you-track-the-lifecycle-of-multiple-ai-coding-agents/5609 (search snippet)
- Practice: ask the agent what it is doing when unclear; ask for HTML reports of test work. https://towardsdatascience.com/how-to-effectively-run-many-claude-code-sessions-in-parallel/ (search snippet)

### 8. Context switching and worktrees

- Practitioners name tasks after GitHub issues, one worktree per task. Summaries in dev posts such as https://dev.to/sahil_kat/coordinate-multiple-claude-code-sessions-on-a-shared-repo-1dh4 and https://dev.to/stravukarl/what-actually-breaks-when-you-run-5-claude-code-agents-in-parallel-1lbd (search snippets). Conflicting edits and duplicate work are the listed failures.

## Top 10 unmet needs, ranked by frequency

Frequency is the number of distinct sources above that raise the need (rough). Notchfly status is from PRODUCT.md.

1. **Know the moment an agent is blocked, even when the terminal is out of view and the prompt is persistent.** About 20 sources. Notchfly today: partly covered (permission requests in Fleet). Gap is persistence and missed prompts.
   - Feature: persistent "needs you" state on the closed notch ear, cleared only on answer. Source pattern: Muster. Fit high: exactly the glanceable principle. Effort S. Risk: notification fatigue; keep it quiet unless blocked.
   - Feature: per-event sound and alert toggles (permission, question, finished). Source: Nudgy, Codex sound requests. Fit high. Effort S. Risk: none significant.

2. **Stop missing prompts and silent hangs.** Covered by 1 in sources, separate in failures (#33313, #20138, Codex #8189). Notchfly already uses hooks; the gap is detecting "waiting but no prompt shown."
   - Feature: stall watchdog, "no activity for N min while waiting" flag on the agent creature. Fit high. Effort M. Risk: false positives on long tool runs; make the threshold a setting.
   - Feature: delivery self-test in Settings (fires a test alert and reports whether it arrived). Fit med. Effort S.

3. **Approval fatigue: fewer, smarter prompts.** About 8 sources, Anthropic's own 93% figure.
   - Feature: "always allow this pattern" suggestion shown beside a permission request, with the exact command. Source: allowlist guides, auto mode. Fit high, since it reduces clicks without hiding risk. Effort M. Risk: over-broad rules; show the exact pattern before saving, never auto-save.
   - Feature: batch view of several low-risk requests with one approve. Fit med. Effort M. Risk: approving something unread; keep destructive commands out of batch.

4. **Approve or answer from anywhere (phone, watch).** About 10 sources, multiple vendors shipping it. Notchfly sits on the Mac, so remote is outside its core scope.
   - Feature: forward a permission request to the user's own phone via a self-hosted relay (ntfy-style). Fit low-med: it contradicts "local-first" unless it is user-hosted and opt-in. Effort L. Risk: security, credentials, data leaving the machine. Recommend deferring; do not build an approval relay by default.

5. **One overview of all parallel sessions.** About 8 sources. Agent View covers the CLI, so Fleet has to beat it on glanceability.
   - Feature: Fleet list sorted by blocked time first, then by repo and branch, with elapsed time. Fit high. Effort S. Risk: none.

6. **Usage and rate-limit warnings before the wall.** About 8 sources.
   - Feature: 5-hour window meter with time-to-reset and a burn-rate forecast ("at this pace you hit the limit in about 40 min"). Fit high, since Fleet already shows usage. Effort M. Risk: wrong forecasts; label the estimate. Data is real only (PRODUCT.md principle).

7. **Cost surprises, cross-agent.** About 6 sources.
   - Feature: per-session spend and one combined total, with an optional budget alert. Fit high. Effort M. Risk: pricing accuracy across providers; show "estimated" and source.

8. **Notifications that do not disappear and that work across terminals.** About 5 sources, plus Codex WSL and the 5-second banner report.
   - Feature: notifications that stay until acknowledged in the notch, not as transient banners. Fit high. Effort S. Risk: needs care with Focus modes; check system-level permission.

9. **Jump to the right window or pane from the notch.** About 4 sources (Notchcode, Herdr/tmux). Notchfly already has Herdr and tmux awareness.
   - Feature: click an agent to focus its Herdr tab or tmux window, or its terminal app. Fit high. Effort S-M. Risk: Accessibility permission for window focus.

10. **Answer agent questions in place (multiple choice).** About 3 sources (Muster, Chimlo, Vibe Notch).
    - Feature: answer AskUserQuestion-style prompts from the notch without opening the terminal. Fit med-high. Effort M. Risk: wrong answer sent to the wrong agent; show the agent name and question text.

Lower-ranked, noted but not in the top 10: "what did the agent do while away" digest (theme 7, about 4 sources; fit med, effort M, risk: sending transcripts to a model, keep it local or make it opt-in). Shared-repo conflict warnings (theme 8, about 4 sources; fit low, it is beyond a notch surface).

## Read-across for Notchfly

- The strongest, most repeated demand is reliable "blocked" signalling (1 and 2). It fits the notch best and is the most direct fit for PRODUCT.md's "quiet until it matters".
- Competitors already occupy "status in the notch" and "approve in the notch". Differentiation: reliability, persistence, stall detection, cross-agent cost and limits, and general (not owner-tuned) settings.
- Remote approval (4) conflicts with local-first and should be deferred or opt-in.
- Anthropic's Agent View and OpenAI's mobile supervision are moving the first-party platform toward some of the same needs. Re-check before building features that the CLI may ship.

## Follow-ups (not done here)

- Direct HN (Algolia) and Reddit searches for r/ClaudeAI, r/ChatGPTCoding, r/cursor, r/macapps. The search tool returned none, so the counts above are not platform-wide.
- Fetch the Codex #4998 and #8189 pages and the Agent View docs to confirm status before citing as shipped.
