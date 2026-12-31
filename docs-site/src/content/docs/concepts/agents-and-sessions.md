---
title: "Agents and sessions"
description: "What an agent, a session, a helper and a creature are, and which states a session can be in."
---

You learn the words lazyNotch uses, and what each state tells you to do.

## Four words {#words}

| Word | Meaning |
| --- | --- |
| Agent | The tool you run: Claude Code, Codex, Devin, Cursor, or another coding agent. |
| Session | One run of an agent, usually one terminal or one chat. Two terminals give two sessions. |
| Helper | A subagent that a session starts. It shows inside its session, not as a session of its own. |
| Creature | The small character that stands for one session. |

## Hooked and hookless {#hooked}

A **hooked** session comes from an agent with lazyNotch connected: Claude Code, Codex, Devin, Cursor, OpenCode, Gemini CLI or Copilot CLI. It reports its own events. A **hookless** agent is one that lazyNotch only finds running, such as `aider` or `goose`. It has no permission cards, and you cannot answer it from the notch. [Agents lazyNotch sees](#agents) lists what you get from each.

## Agents lazyNotch sees {#agents}

| Agent | What lazyNotch gets |
| --- | --- |
| Claude Code | The full set: states, permission and question cards, helpers, transcripts, and one badge per Claude account when you use several config folders (colours Orange, Blue, Green, Purple, Pink, Teal). |
| Codex | States, transcripts, permission mode, compaction (shortening the conversation to free up context), and the jump to Codex Desktop. Some permission requests show as **needs you**. Answer them in Codex. |
| Devin | States and tool activity from the Devin CLI, and Devin Cloud sessions if you connect a key in **Settings › Providers**. No permission cards. Cloud polling talks to `api.devin.ai` and the key is kept in your Keychain. |
| Cursor | Off until you switch it on. Prompts and tool calls from the Cursor app. No permission cards, and it cannot show Cursor waiting. See [Cursor](/lazynotch/docs/guides/cursor.html). |
| OpenCode | Off until you switch it on. Prompts, tool calls, permission cards and questions. You can answer both. |
| Copilot CLI | Off until you switch it on. Prompts, tool calls and permission cards you can answer. Its questions are answered in the terminal. |
| Gemini CLI | Off until you switch it on. Prompts, tool calls and waits. Answer in the terminal. See [OpenCode, Gemini CLI and Copilot CLI](/lazynotch/docs/guides/opencode-gemini-copilot.html). |
| Hookless agents | Agents without hooks that lazyNotch finds running on this Mac: `claude`, `codex`, `gemini`, `opencode`, `copilot`, `aider`, `cursor-agent`, `amp`, `goose` and `qwen`. An agent that can be connected shows here until it is. |
| Antigravity | No hooks. Its quota comes from its status line, and its token counts from its transcripts. |
| Herdr panes | lazyNotch runs `herdr agent list`, only when Herdr is installed, and shows an agent in a pane as working, needs you or idle. A Claude Code, Codex or Devin pane with no hooked session does not show as a pane. The exception is a Claude pane whose activity **Agent activity** can read. |

A hookless agent has no permission cards and cannot be answered from the notch. Click it to see its folder and mood. If **Agent activity** is on, you also see the last prompt and reply, for Claude only, read from its session files on this Mac. That setting is off by default. **Show agents without hooks** is on by default. A process or Herdr pane that belongs to a hooked session is listed once, under the hooked session.

Jumping works with 22 terminal and editor apps, and reaches the exact pane in Herdr, tmux, WezTerm and Kitty. **Terminal tabs** (on by default) lets lazyNotch pick the exact iTerm2 or Terminal tab, and macOS asks for Automation permission once.

<details class="more">
<summary>Details: how hookless agents are found</summary>

lazyNotch reads the process list every 10 seconds, slowing to every 30 while it finds nothing. A process using more than 2% CPU counts as working, otherwise idle.

</details>

### Antigravity {#antigravity}

Antigravity has no hooks. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on the Antigravity row in **Settings › Providers**. The row shows when `~/.gemini/antigravity-cli` exists. Tokens are counted for every run, but the quota is only known after an interactive chat. It changes one Antigravity setting, after a backup: see [What is added](/lazynotch/docs/concepts/hooks.html#added).

### T3 Code delegates {#t3}

In T3 Code (an app that runs Claude chats), a chat’s delegates run as Claude sessions of their own. lazyNotch shows each delegate as a row in the feed of the chat that started it. A delegate that needs you also gets its own creature. The chat’s finish is announced only once it hands back its final result. If lazyNotch missed the start of a delegation, it looks the delegate up once in T3 Code’s local database `~/.t3/userdata/statev2.sqlite`.

## Helpers {#helpers}

A session’s helpers (subagents) show as rows in that session’s feed, not as sessions of their own. Claude Code reports them through its hooks. For Codex, lazyNotch follows each helper’s own session file in the same `~/.codex/sessions` folder. For how Devin's helpers are read, see the [Devin guide](/lazynotch/docs/guides/devin.html#helpers).

On a creature, up to three small dots, then **+N**, are a roll call of its running helpers.

## The five states {#states}

| State | The creature | What it means | What you do |
| --- | --- | --- | --- |
| Working | Lively | A turn is running. | Nothing. |
| Waiting, shown as **needs you** | Glowing amber | A permission request or a question is open. | Answer it. |
| Compacting | Lively | The agent is shortening its conversation to free up context. | Nothing. |
| Idle | Dim, resting | The turn is over. | Send the next prompt. |
| Sleeping | Dark, asleep | No events for 5 minutes. | Nothing. It wakes on the next event. |

<figure class="not-content">
<svg role="img" viewBox="0 0 320 340" width="320" style="max-width:100%;height:auto;display:block;margin:0 auto" font-family="inherit">
<title>The states of a session</title>
<rect x="10" y="4" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="25" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Sleeping</text>
<text x="160.0" y="44" font-size="13" text-anchor="middle" fill="currentColor">asleep</text>
<line x1="40" y1="56" x2="40" y2="88" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 87L40 94L44 87Z" fill="currentColor"/>
<line x1="280" y1="94" x2="280" y2="62" stroke="currentColor" stroke-width="1.5"/>
<path d="M276 63L280 56L284 63Z" fill="currentColor"/>
<text x="50" y="72" font-size="13" text-anchor="start" fill="currentColor">next event</text>
<text x="270" y="88" font-size="13" text-anchor="end" fill="currentColor">5 quiet minutes</text>
<rect x="10" y="96" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="117" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Idle</text>
<text x="160.0" y="136" font-size="13" text-anchor="middle" fill="currentColor">resting</text>
<line x1="40" y1="148" x2="40" y2="180" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 179L40 186L44 179Z" fill="currentColor"/>
<line x1="280" y1="186" x2="280" y2="154" stroke="currentColor" stroke-width="1.5"/>
<path d="M276 155L280 148L284 155Z" fill="currentColor"/>
<text x="50" y="164" font-size="13" text-anchor="start" fill="currentColor">you send a prompt</text>
<text x="270" y="180" font-size="13" text-anchor="end" fill="currentColor">the turn ends</text>
<rect x="10" y="188" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="209" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Working</text>
<text x="160.0" y="228" font-size="13" text-anchor="middle" fill="currentColor">lively</text>
<line x1="30" y1="240" x2="30" y2="276" stroke="currentColor" stroke-width="1.5"/>
<path d="M26 275L30 282L34 275Z" fill="currentColor"/>
<line x1="70" y1="282" x2="70" y2="246" stroke="currentColor" stroke-width="1.5"/>
<path d="M66 247L70 240L74 247Z" fill="currentColor"/>
<line x1="250" y1="240" x2="250" y2="276" stroke="currentColor" stroke-width="1.5"/>
<path d="M246 275L250 282L254 275Z" fill="currentColor"/>
<line x1="290" y1="282" x2="290" y2="246" stroke="currentColor" stroke-width="1.5"/>
<path d="M286 247L290 240L294 247Z" fill="currentColor"/>
<text x="80" y="256" font-size="13" text-anchor="start" fill="currentColor">asks / answered</text>
<text x="240" y="274" font-size="13" text-anchor="end" fill="currentColor">compacts</text>
<rect x="4" y="284" width="152" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="80.0" y="305" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Needs you</text>
<text x="80.0" y="324" font-size="13" text-anchor="middle" fill="currentColor">waiting</text>
<rect x="164" y="284" width="152" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="240.0" y="305" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Compacting</text>
<text x="240.0" y="324" font-size="13" text-anchor="middle" fill="currentColor">shortens its chat</text>
</svg>
<figcaption>The five states of one session, and what moves it between them.</figcaption>
</figure>

The moves between them:

- Your prompt starts **working**. The end of the turn brings **idle**.
- A request or a question brings **needs you**. Your answer brings **working** back.
- **Compacting** starts when the agent compacts, and **working** returns after it.
- After 5 minutes with no events, a session **sleeps**. A session that needs you does not fall asleep, and neither does one with a finish you have not seen.

## Finished and failed {#finished}

**done** and **failed** are not states. They are short readouts for a turn that ended. A small tick (finished) or cross (failed) then stays under the creature until you look, if the session is interactive and its terminal was not in front.

## When a session goes away {#retire}

A sleeping session leaves the flock after **Retire sleeping sessions**, 5 hours by default. It returns when it sends its next event. The **✕** button on a row removes it from the list and does not stop the agent.
