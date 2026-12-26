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

A **hooked** session comes from Claude Code, Codex, Devin or Cursor with lazyNotch connected. It reports its own events. A **hookless** agent is one that lazyNotch only finds running, such as `gemini` or `aider`. It has no permission cards, and you cannot answer it from the notch. [Agents lazyNotch sees](/lazynotch/docs/fleet.html#agents) lists what you get from each.

## The five states {#states}

| State | The creature | What it means | What you do |
| --- | --- | --- | --- |
| Working | Lively | A turn is running. | Nothing. |
| Waiting, shown as **needs you** | Glows | A permission request or a question is open. | Answer it. |
| Compacting | Lively | The agent is shortening its conversation to free up context. | Nothing. |
| Idle | Resting | The turn is over. | Send the next prompt. |
| Sleeping | Asleep | No events for 5 minutes. | Nothing. It wakes on the next event. |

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

**done** and **failed** are not states. They are short readouts for a turn that ended. A small tick or cross then stays under the creature until you look, if the session is interactive and its terminal was not in front.

## When a session goes away {#retire}

A sleeping session leaves Fleet after **Retire sleeping sessions**, 5 hours by default. It returns when it sends its next event. The **✕** button on a row removes it from the list and does not stop the agent.
