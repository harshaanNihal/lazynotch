# 20 - "AI OS" / "agent OS" products and projects (research, 2026-12-17)

Scope: what "AI OS" means in practice in late 2026, and which recurring features Notchfly could take. Sources are cited inline. Where a page gave no date or star count I say so. Star counts come from WebFetch summaries of repo pages on the research date and are approximate.

## 1. What "AI OS" means right now

The phrase covers four different things. Only the last two matter much for Notchfly.

1. **Research kernel (AIOS, agiresearch).** An "OS" in the literal sense: a kernel that schedules LLM calls, manages context, memory, storage and tools for agents. About 6.6k stars; latest dated news item is July 2025 (COLM 2025 paper), so it is academically alive but not where the momentum is. Has a Rust rewrite scaffold. https://github.com/agiresearch/AIOS
2. **Always-on personal assistant runtime (OpenClaw, Merlin, Clor, Khoj, Letta Code).** A daemon on your own machine with memory, scheduled/background jobs, and "channels" (iMessage, Slack, Telegram, WhatsApp) as the UI. OpenClaw is the headline: about 396k stars, local Gateway, apps for macOS/iOS/Android with voice, Canvas, camera and screen nodes, skills marketplace (ClawHub). https://github.com/openclaw/openclaw . Also in this camp: Merlin (24/7 "agent OS" on persistent `claude -p` supervisors, markdown-playbook jobs, channels, memory store; the repo URL returned 404 on fetch, so treat as unverified beyond the search blurb), Clor ("claws" = background agents defined in one CLAW.md with schedule and ordered tasks, run by a local daemon; Show HN, undated, about 6 months old) https://hn.svelte.dev/item/48375347 , Khoj (about 38.5k stars; agents, scheduled automations, newsletters/notifications, reachable from browser, Obsidian, WhatsApp) https://github.com/khoj-ai/khoj , Letta (ex-MemGPT; now Letta Code harness with App Server and Slack/Telegram/Discord channels) https://github.com/letta-ai/letta .
3. **"Claude Code as your OS" setups.** A repo or vault where `CLAUDE.md` is the "kernel", slash commands are the apps, markdown/JSON files are the filesystem and memory, and cron runs a morning `/daily-sync` or `/daily-review`. Example: "Super Tobi" (CLAUDE.md kernel, 19 commands, 23 scripts, file-based memory, `/daily-sync` briefing) https://dev.to/tobysolutions/i-built-a-personal-operating-system-on-claude-code-and-open-sourced-it-2bg3 . Many "life OS"/second-brain templates follow the same pattern (Obsidian vault + daily/weekly review skills; cron-delivered briefing) per a search sweep (blog/newsletter sources, anecdotal), e.g. https://raw.githubusercontent.com/seandavi/lifeos-template/main/README.md .
4. **The agent inbox / attention layer.** The fastest-growing sub-category and the closest to Notchfly. The problem: you run N agents and the slow part is you finding which one needs you. Products: handup, petekp/inbox, AWS Pizza Bot, Foolscap, MailPilot, and the notch/menu-bar apps (Vibe Island, Vibe Notch, CodeIsland, Open Island, Agent Island). Details below.

Also note the big-vendor version: **ChatGPT Work** (July 9, 2026) replaced the Atlas browser (launched Oct 21, 2025; retired from July 9, 2026) with scheduled tasks (once, repeating, or watch-for-trigger), background Computer Use on desktop, and hours-long background projects you can step into. https://ppc.land/openai-kills-atlas-browser-folds-it-into-new-chatgpt-work-agent/ . One source gave Aug 9 as the Atlas stop date; July 9 is from the more detailed article. Comet (Perplexity) and Dia are still shipping per a roundup; I did not verify their sidebar features. The agentic-browser bet partly collapsed into "assistant app with scheduled background tasks".

**Takeaway:** in practice "AI OS" now means: persistent memory + scheduled/background agents + one place where their results and questions land + reach via the surface you already use. Notchfly already owns the last two for coding agents. The gaps are the inbox semantics and the scheduling/briefing loop.

## 2. Product notes (what it does, then fit)

### 2.1 Agent inbox / attention layer

- **handup** (dev.to, article dated "October 10", year not shown): one inbox for questions, decisions and completion notices from Claude Code and Codex, labelled by agent and project; swipe approve/deny on phone, Vim keys on desktop; previews of commands/diffs; replies become the agent's next instruction; approvals can become automatic rules; `handup log` shows decision history for suggesting more automation; Tailscale for phone. Agents get three MCP tools: `notify`, `ask_question`, `request_approval`; a generated `AGENTS.md` snippet tells agents when to use each. Author reports about 1,700 requests in 10 days across 22 projects (about half updates, about 470 questions, about 125 reviews, about 250 go/no-go). https://dev.to/arielf/one-inbox-for-all-my-agents-42lk
- **Inbox plugin (petekp/inbox)** for Claude Code, Codex, Herdr, omp: tabs Status / Asks / Finds / PRs. A separate model reads each agent reply and extracts items automatically; items auto-close when answered or fixed; "Finds" parks side-issues the agent noticed so the main task continues; answer buttons send a message in your name after a short Undo window; open items are shown to the agent even after compaction. https://github.com/petekp/inbox/wiki
- **AWS Pizza Bot** (open sourced Sept 2026, Apache 2.0, "community project, no AWS support"): email model for background agents. Finished work lands in Unread, runs needing a decision land in Action; activity panel with transcript; LangGraph checkpoints so a run paused for approval survives restarts; Windows/macOS/Linux, Ollama. Reportedly used by about 2,000 Amazonians before the rebuild. https://aws.amazon.com/blogs/opensource/introducing-pizza-bot-an-open-source-inbox-for-ai-agents-that-work-in-the-background/ (body truncated on fetch; details from the search summary of the same page, plus The Register 2026-09-15 and InfoQ 2026-10 coverage listed in the search results).
- **Vibe Island** (commercial, $19.99 one-time, native Swift, under 100 MB): approvals from the notch with inline diff preview and answering agent questions; plan review with Markdown rendering; jump to exact terminal tab/pane/tmux session; 8-bit sound alerts per event with custom packs; quota and reset times for Claude, Codex, Kimi, GLM, DeepSeek on the collapsed island or menu bar; SSH remote monitoring; 30 agents supported (README says 25); floating bar on non-notch displays. https://vibeisland.app/ . Open-source peers: Vibe Notch (approve/deny from the notch), lazyNotch (sk-ruban/notchi, activity feed and usage), Open Island, CodeIsland, Agent Island. https://github.com/vibeislandapp/vibe-island , https://github.com/sk-ruban/notchi
- **Fit:** this is Notchfly's home turf. Notchfly already has permission requests, usage/cost and jump-adjacent features; what competitors add is (a) persistent, typed items instead of transient alerts, (b) side-findings capture, (c) decision history and rules, (d) plan review and diff preview.

### 2.2 Scheduled / background agents

- **Screenpipe "pipes"**: scheduled agents defined as markdown with a prompt, a schedule and per-pipe permissions (app, window, content type, time range); built-ins meeting-summary, day-recap, standup-update, time-breakdown. 22.8k stars; source-available. Now pitched as workflow discovery from screen recordings. https://github.com/screenpipe/screenpipe
- **Clor claws / Merlin playbooks / Raycast scheduled agents (Raycast AI page) / ChatGPT scheduled tasks**: the same primitive, a markdown file + a schedule + a runner. Raycast also shipped a local MCP server (v2.13, Nov 18, 2026) so Claude/Codex can drive Raycast, and AI browser control (v2.14, Nov 27, 2026). https://www.raycast.com/changelog/macos/2-13 , https://raycast.com/changelog , https://9to5mac.com/2026/12/07/raycast-can-now-automate-tasks-across-websites-and-your-mac/
- **Fit for Notchfly:** Notchfly should not be the scheduler or the runner. It can be the *surface* for scheduled-agent output: a "ran at 07:30, 3 items need you" chip. It already has Dispatch (starts agents in Herdr/tmux) and `claude -p` for Rewrite, so a tiny "run this prompt file on a schedule via Dispatch" is plausible but scope-creepy.

### 2.3 Memory and context capture

- Screenpipe: local screen + audio capture, accessibility tree first with OCR fallback, SQLite FTS5 search, REST on localhost:3030, MCP server for Claude Desktop/Cursor. Audio exclusions per app (macOS 14.4+). https://github.com/screenpipe/screenpipe
- Limitless (ex-Rewind) was acquired by Meta on Dec 5, 2025; pendant sales ended, Rewind app discontinued. Cautionary tale: cloud-dependent memory products die with their vendor; local-first survived (Screenpipe). https://9to5mac.com/2025/12/05/rewind-limitless-meta-acquisition/
- Letta: memory blocks and sleep-time agents are Letta's known concepts, but the repo page I fetched did not describe them, so I am not citing specifics. Super Tobi's lesson: plain files beat a database for agent-readable memory.
- **Fit:** screen/audio recording is low fit and high risk for Notchfly (permissions, battery, privacy, off-brand). What fits is *agent-session memory*, not life memory: "what was this agent doing yesterday", searchable across sessions Notchfly already sees through hooks.

### 2.4 Voice, proactive suggestions, OS-level assistants

- **Apple (WWDC, June 8, 2026):** Siri rebuilt on a second-generation on-device model with Gemini behind it, a dedicated Siri app, Dynamic Island-style UI, on-screen awareness and personal context, Mac integration with Spotlight, extensions API for third-party AI providers, App Intents 2.0 (secondary source, unverified); public release expected September; English first, not EU/China. https://9to5mac.com/2026/06/08/new-siri-whats-new/ , https://thenextweb.com/news/apple-wwdc-2026-siri-ai-gemini-ios-27 . Implication: OS-level natural-language command is being commoditised on Apple's side; Notchfly should expose its own state via App Intents/Shortcuts (read-only: "which agents need me", "start focus") rather than build voice.
- **OpenClaw nodes:** voice, camera, screen as device nodes. Heavy; not a fit.
- **Open Interpreter / 01:** Open Interpreter is now a Rust rewrite based on Codex, "a coding agent optimized for low-cost models", switchable harnesses (`/harness`: claude-code, kimi-cli, ...), ACP support (`interpreter acp`), 69.1k stars. Nothing found on the 01 device in this pass. https://github.com/openinterpreter/open-interpreter . Relevance: more harnesses means more things for Notchfly to recognise; ACP could be a cleaner event source than per-CLI hooks.
- **Fabric** (about 45k stars, Go): reusable markdown "patterns" run from CLI; closest relative of Notchfly's Rewrite chips. https://github.com/danielmiessler/Fabric . Fit: user-defined chips already exist; no need to take more.

### 2.5 Command palette / unified entry
Raycast (MCP server, AI commands, scheduled agents) and Siri-in-Spotlight are converging on "one box that can call tools". Notchfly's `>` prompt line in the Rewrite/Dispatch tab already is this, scoped to agents. Staying scoped is the product principle (not a general launcher).

## 3. Recurring feature ideas (frequency across sources)

| Idea | Seen in |
|---|---|
| One inbox/queue of things that need you, typed (ask / approve / review / FYI) | handup, Inbox plugin, Pizza Bot, Vibe Island, Foolscap |
| Approve/deny with context preview (diff, command, plan) | Vibe Island, Vibe Notch, handup, Inbox |
| Capture "side findings" without interrupting the main task | Inbox plugin |
| Decision history, turn repeated approvals into rules | handup |
| Scheduled markdown-defined agents and their results | Screenpipe pipes, Clor, Merlin, Raycast, ChatGPT Work, Khoj |
| Morning briefing / day recap | Super Tobi, life-OS templates, Screenpipe day-recap, Khoj newsletters |
| Persistent memory as plain files | Super Tobi, Merlin, life-OS templates, Letta |
| Local screen/audio capture and search | Screenpipe (Rewind/Limitless gone) |
| Channels (chat apps) as UI; phone approval | OpenClaw, handup (Tailscale), Letta, Khoj |
| Jump to exact terminal/tab/pane | Vibe Island |
| Quota and reset-time awareness across vendors | Vibe Island, Agent Island |
| Sound/haptic cues per event | Vibe Island |
| MCP server exposing the app to agents | Screenpipe, Raycast |
| Agent-to-human protocol (`notify`, `ask`, `request_approval`) | handup |

## 4. Candidate features for Notchfly (ranked)

Format per brief: name, source products, problem, fit, effort, risks. I have not read Notchfly's code beyond PRODUCT.md, so check each against existing behaviour before committing; some may already partly exist (jump-to-terminal, sounds, usage).

1. **Attention inbox on the Fleet tab (persistent typed items: Asks / Approvals / Done / Finds)**
   - Sources: Inbox plugin, Pizza Bot (Unread vs Action), handup, Vibe Island.
   - Problem: a permission request or finished run is transient; if you glance away you lose it, and "what happened while I was in a meeting" has no answer.
   - Fit: **high**. Glanceable (a count badge on the ear: needs-you vs done), directly serves "never lose track of whether an agent is blocked". Extends existing permission-request and state machine; no new permissions.
   - Effort: **M** (item model + persistence + list UI + auto-close on state change from existing hooks).
   - Risks: noise; needs strict auto-close and a quiet default, and an obvious "clear all". Do not use an LLM to extract items (Inbox plugin does; adds cost and privacy surface).

2. **Approval preview: inline diff / command / plan with approve-deny and optional "deny with reason"**
   - Sources: Vibe Island (diff preview, plan review), handup (denial reason fed back to agent).
   - Problem: approving blind from the notch is a trust problem; users still open the terminal to see what they are approving.
   - Fit: **high** (fits a drop-down panel; reduces terminal switches, the stated success metric).
   - Effort: **M** (depends on what the hook payload carries; diff rendering is the cost).
   - Risks: payload size, secrets visible on screen (screen sharing); allow hiding content when screen is shared or recorded.

3. **"While you were away" recap on open (per session, since last glance)**
   - Sources: Inbox plugin Status tab, Pizza Bot activity panel, Screenpipe day-recap, Super Tobi `/daily-sync`.
   - Problem: coming back to 5 agents, you do not know what each did.
   - Fit: **high** if built from data Notchfly already receives (state transitions, tool counts, durations, cost); **low** if it needs an LLM summary.
   - Effort: **S-M** deterministic; **M** with optional local `claude -p` summary, off by default like Rewrite.
   - Risks: summary cost and privacy if LLM-based; keep deterministic default.

4. **Decision history + "always allow this" rule suggestions**
   - Sources: handup (`handup log`, approvals to rules), Inbox (resolved items stay visible).
   - Problem: approving the same safe command repeatedly is the main tax of multi-agent work.
   - Fit: **med-high**. Aligns with permission-request handling; must respect "Never touch" profiles.
   - Effort: **M** (history store; suggestion UI; writing allow rules into the agent's own settings is the risky part, so start with show-only suggestions).
   - Risks: security (auto-approving is a footgun); only write rules with explicit confirmation and show the exact rule text.

5. **Scheduled-run results surface (read-only) for agents the user already schedules**
   - Sources: Clor, Merlin, Screenpipe pipes, Raycast, ChatGPT Work scheduled tasks.
   - Problem: scheduled agents run off-screen and their output is lost in logs or a chat app.
   - Fit: **med**. Notchfly shows results of runs it can detect (a Dispatch-launched run or a hook-reporting session) without becoming the scheduler.
   - Effort: **M**; **L** if it also schedules.
   - Risks: scope creep into a job runner; recommend "surface only" or a minimal "run this Dispatch preset daily" later.

6. **Shortcuts/App Intents surface (read-only status + start focus + dispatch preset)**
   - Sources: Apple Siri/App Intents 2.0 (WWDC 2026), Raycast MCP.
   - Problem: voice and natural-language access without Notchfly building a voice stack; also lets Spotlight/Siri answer "does any agent need me".
   - Fit: **med-high** (cheap leverage on OS investment, no new UI). Verify App Intents 2.0 details from Apple docs first; my source for it is secondary.
   - Effort: **S-M**.
   - Risks: exposing agent state to other apps; keep read-only counts, no content.

7. **Typed "agent-to-human" protocol snippet (notify / ask / request_approval) and reading it**
   - Sources: handup MCP tools and generated AGENTS.md snippet.
   - Problem: today agents either block on permission prompts or finish silently; no way for an agent to say "I need a decision, not a permission".
   - Fit: **med**. It would make the inbox (item 1) richer, but requires user to add an instruction to their CLAUDE.md/AGENTS.md or install an MCP tool; Notchfly writes into "Never touch" profiles never.
   - Effort: **M-L** (MCP server inside the app plus docs).
   - Risks: new surface area; adoption friction. Defer until item 1 exists.

8. **Cross-agent "finds" parking lot (side-issues the agent noticed)**
   - Sources: Inbox plugin Finds tab.
   - Problem: agents surface unrelated bugs mid-task and the note scrolls away.
   - Fit: **low-med**. Needs extraction (LLM or protocol, see item 7); good idea, wrong layer for a glanceable notch.
   - Effort: **L**. Risks: LLM cost, noise.

9. **Per-event sound packs and quiet-hours / focus-aware routing**
   - Sources: Vibe Island (sound alerts, custom packs), handup (mute routine updates).
   - Problem: alert fatigue with many agents; wanting only "blocked" to ring while in a meeting or during Focus.
   - Fit: **med**; complements "quiet until it matters". Check what Notchfly already does.
   - Effort: **S**. Risks: low. Respect system Focus modes via public API.

10. **Remote/SSH session monitoring**
    - Sources: Vibe Island SSH Remote, handup (agents on other machines, Tailscale).
    - Problem: agents on a Mac mini or VM are invisible.
    - Fit: **med** (real for agent-heavy devs, but large).
    - Effort: **L** (transport, auth, reconnect). Risks: security, support burden. Keep as later.

### Explicitly not recommended
- **Screen/audio recording memory (Screenpipe, Rewind-style):** against the privacy principle, battery and permission cost, and off-product. Rewind/Limitless shutting down shows the vendor risk too.
- **Chat-app channels / phone relay (OpenClaw, handup phone):** compelling but a separate product; revisit only as a push-to-phone for "agent blocked", opt-in.
- **Voice assistant / general command palette / browser agents:** Apple and Raycast are commoditising these; Notchfly should stay agent-scoped.
- **Being the scheduler or memory store:** let Claude Code/Clor/cron own it; Notchfly shows results.

## 5. Caveats

- Star counts and "latest release" are from page fetches without dates; the OpenClaw page said nothing about heartbeat/cron, and the Merlin repo link 404'd, so Merlin claims rest on a search snippet.
- The Pizza Bot AWS page body was truncated on fetch and The New Stack returned 403; feature list comes from the search-result summary of those pages.
- The Siri/App Intents 2.0 and extensions-API claims come partly from secondary sources (one dev.to post flagged as speculative). Verify against Apple developer docs before building.
- handup's article date shows only "October 10"; the year was not visible.
