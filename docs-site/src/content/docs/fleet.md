---
title: "Fleet and agents"
description: "See every agent session, answer permission requests and questions, and read your usage from the Fleet tab."
---

See every agent session, answer permission requests and questions, and read your usage from the Fleet tab.

<dl class="glance">
<div><dt>What it is</dt><dd>The first panel tab. Every agent session, your answers to permission requests, and your usage.</dd></div>
<div><dt>Where it lives</dt><dd>Click the notch. Fleet is always the first tab.</dd></div>
<div><dt>Defaults</dt><dd>Sleeping sessions retire after 5 hours. Live quota is off. Hookless agents are listed.</dd></div>
<div><dt>Needs</dt><dd><a href="/lazynotch/docs/concepts/hooks.html">Hooks</a> (scripts agents run on each event) for Claude Code, Codex, Devin and, if you switch them on, Cursor, OpenCode, Gemini CLI and Copilot CLI. Apple’s Command Line Tools (developer tools including <code>python3</code>) for the hook script.</dd></div>
</dl>

## Creatures and their states {#creatures}

A creature stands for one agent session, and its colour is its mood: [the five states](/lazynotch/docs/concepts/agents-and-sessions.html#states).

## The Fleet tab {#top-to-bottom}

Fleet lists every agent session lazyNotch knows about and lets you answer them.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/fleet.png" width="1160" height="684" alt="The Fleet tab: a card with one agent’s question and its two answers, a list of three agents beside it, and a usage bar below.">
<figcaption>The Fleet tab. Notice the question on the card, the agents beside it and the usage bar below. Sample data.</figcaption>
</figure>

From the top down:

1. **The header bar.** A **Back** button on subpages, a bell to **Mute** or **Unmute** sounds, a pin to **Pin panel** or **Unpin panel**, **Settings** and **Close**.
2. **The page tabs.** **Fleet**, then a tab for each extension you have on.
3. **The headline.** **All quiet**, **N agents at work** or **N agents need you**. It turns amber while any agent needs you. A banner for a hook that stopped reporting sits under it.
4. **The flock.** A strip of creatures, one for each session.
5. **A Focus pill**, if the Day extension is holding finished-agent sounds.
6. **A file collision banner**, if two agents edit the same file.
7. **Signal pills**, if a script has sent any. See [Signals from scripts](#signals).
8. **The music strip**, if the Music extension is on and a track is loaded. It is hidden when you select a creature or only one session shows.
9. **The session list**, when two or more agents are active and you have not picked one. Otherwise **the session feed** for one agent, including any permission request or question.
10. **The usage footer.**

With no sessions, Fleet says **No agents yet** and **Start one in a terminal and it shows up here.** If no hooks are connected it says **lazyNotch needs its hooks to see your agents.** See [Connecting hooks](#hooks).

## Session rows and the feed {#sessions}

Click a creature or a row, or press <kbd>Up</kbd> or <kbd>Down</kbd>, to see that session.

An open conversation gets most of the panel’s height. The headline gives way to a short count beside the page tabs, such as **1 needs you · 1 busy**, and the flock shrinks to one line of small creatures with their names. **Approve N read-only** and the hook banner still show above it when they apply.

### Session rows

A row shows the session’s label and, in smaller type, your latest prompt. It also shows a preview of the latest tool or reply. With two or more Claude accounts enabled, a coloured badge shows which account it belongs to. Where lazyNotch knows how full the session’s context is, a short bar and a token count sit at the right.

Point at a row and a **✕** button appears. The bar and token count slide left, so you can read them beside it. The button’s tooltip reads **Dismiss from lazyNotch (the agent keeps running)**. It removes the row and nothing else.

### The feed

The feed reads as a chat. Your messages and your answers sit on the right in bubbles. The agent’s replies are plain text on the left, and each tool call takes one quiet line.

Above the conversation, one header line shows the session’s name, the provider and how long it has run, a small context ring (showing how full the session’s context window is; point at it for the numbers) and the mode, where it has one: **Plan Mode**, **Accept Edits**, **Auto**, **Don’t Ask**, **Bypass**, **Read Only**, **Default** or **Full Access**. Under it, as they apply:

- A **Finished** line with the time and a file or failure count.
- The Git branch and pull request badge, when **Show Git branch &amp; PR** is on.
- The number of running helpers.
- The uncommitted changes as lines added and removed. Point at it for the file count, or click it to show the repository in Finder.
- A **Cache cools in m:ss** countdown for an idle Claude session, in the last minute of its prompt cache (what Claude keeps ready for about 5 minutes, so the next message costs less).

The conversation itself holds:

- **N earlier messages**, once you have sent more than one. Click the line to read your last five messages before this one, each with the agent's last reply. They are kept in memory only, so they are gone after lazyNotch restarts.
- Your latest message. It shows up to ten lines while it is nearly alone in the feed, and five after that. Click it to read all of it.
- Replies. A closed reply shows about eight lines, and the newest shows more. Where one is cut, it fades and shows an arrow. Click it to open or close it.
- Tool calls. In an unbroken run, the newest two stay and older finished ones fold into **N earlier tool calls**, with any failures counted. Click the line to open it.
- Answers you gave from the card. They name the question’s short label where every question has one, and otherwise read **You answered** with your answer or the number of questions.
- Running helpers (subagents), and delegates from T3 Code.

When two agents edit the same file, a collision banner appears with **More options** and **Mute for this repo**. When a hook stops reporting, a banner names the agent. If the Command Line Tools are missing, it reads **Command Line Tools missing: hooks can’t run**. Run `xcode-select --install` in Terminal, then choose **Reconnect** in **Settings › Providers**.

### Reply and jump

Type in **Reply to this agent…** and press the arrow button (**Send to agent**), or press <span class="keys"><kbd>Cmd</kbd>+<kbd>R</kbd></span> to focus the field. Replies reach a session running in Herdr (an agent terminal tool), tmux (it keeps terminal sessions in panes) or WezTerm (a terminal with panes). While a request card is showing, the field says **Answer the request above first**. If an agent is waiting and lazyNotch has no card for it, **Answer in the terminal** appears beside the waiting line, and it jumps there. If delivery fails you see **Couldn’t send. Open the terminal (⌘J).** Press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span> to jump to the agent’s terminal tab or pane.

<details class="more">
<summary>Details: row and feed limits</summary>

A reply preview on a row is cut at 50 characters. The feed keeps the last 10 replies, last 20 tool calls and last 5 answers you gave. The prompt cache lasts 5 minutes.

</details>

## Permission requests and questions {#permissions}

When a Claude Code session needs a decision, a card appears in its feed. There are two kinds: a permission request (allow a tool call) and a question with options.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/permission.png" width="1160" height="876" alt="A permission request on a card: the command, a red note that it drops a table, and the Yes, No and Open terminal buttons. Four agents are listed beside it.">
<figcaption>A permission request. Notice the risk note and the key hints. Sample data.</figcaption>
</figure>

Every permission request is rated. A card labels Read-only, and labels Danger with its reason. A Review request has no label on the card. The three ratings:

| Rating | What it means |
| --- | --- |
| Read-only | The request only reads. It can be approved in a batch. |
| Review | Worth a look first. Reasons include **Shell command**, **Unknown workspace**, **Missing file path** and **Accesses files outside workspace**. |
| Danger | Needs a deliberate answer. Reasons include **Touches .env**, **Touches \~/.ssh**, **Runs as root (sudo)**, **Deletes files recursively**, **Writes outside workspace** and **Drops SQL table**. |

A `Write` or `Edit` request shows an inline diff. A plan request shows the plan in a scrollable box. Long commands scroll. A question shows numbered options from **1.** to **9.**, a **Type something** field for your own answer, and arrows with a count such as **(1/3)** when it asks several questions. If several agents wait, the feed says **1 of 3 waiting**.

lazyNotch sorts risk on your Mac and sends nothing anywhere to do it. A card too tall for its space scrolls, and its edge fades to show there is more. Long option names and descriptions wrap in full.

### When the card can no longer answer

The panel can answer a request for 285 seconds, just under five minutes. After that the card stays, so you can still read it, and says **This can’t be answered here anymore. Answer in the terminal.** Choose **Open terminal**, or press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span>.

All the questions show at once, with their options to read but not to click. A permission request shows no **Yes** or **No**. The agent still counts as needing you. The card goes when the agent moves on, for example when you answer, decline or interrupt it in the terminal.

If lazyNotch restarts while Claude Code waits for you, the question comes back in the same way: to read here, and to answer in the terminal. OpenCode asks again, so you can answer it here.

How long the hook itself waits is on [Hooks](/lazynotch/docs/concepts/hooks.html#permission).

## How to answer {#answering}

- **Allow or deny.** Click an option, or press <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> to allow once and <span class="keys"><kbd>Cmd</kbd>+<kbd>Delete</kbd></span> to deny. With **Show key hints on permission requests** on, the keys show on the card, except the allow key on a Danger request. Holding a key down answers once only.
- **Always allow.** Where the card offers it, the choice remembers the rule. The card then says **Allowed N times from the notch**.
- **Deny with a reason.** Type in **Reason for the agent**, then deny. The agent receives your note.
- **Danger requests.** A one-click allow is blocked. Press and hold **Yes** until it fills, and it allows when it completes. Let go early and nothing happens. With Reduce Motion, a Still theme, VoiceOver, or from the keyboard, click or press twice instead. The button then reads **Press again to allow**. Deny is always one press.
- **Approve read-only.** When two or more permission requests are waiting and at least one is read-only, a button reads **Approve N read-only**. Click it, or press <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span>, to allow all the read-only ones at once. Requests rated Review or Danger stay waiting. Requests from Claude accounts you excluded are skipped. One read-only request on its own has no batch button and the shortcut does nothing.
- **Questions.** Click an option, or press its number <kbd>1</kbd> to <kbd>9</kbd>. Numbers do not answer permission cards, do not answer when the panel opened by hover, and ignore key repeat.
- **Answer in the terminal.** Choose **Answer in Claude**, or press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span>, to answer where the agent runs.

If **After answering, go to the next waiting agent** is on (default), the panel moves on to the next waiting agent, but only when the **Next agent waiting** shortcut or double-tap opened it.

If the answer cannot reach the agent, the card says **Couldn’t send. Answer in the terminal (⌘J).**

**Settings › Agents &amp; data › Approval history** lists recent decisions with who made them (**you**, **via Approve all read-only** or **on collapse**) and the rules you are asked about most. See [Approval history](/lazynotch/docs/settings.html#approvals).

<details class="more">
<summary>Details: timings and limits</summary>

- On a Danger request, **Yes** fills over 0.6 seconds. In the double-press fallback, press twice within 3 seconds.
- Approval history keeps the 50 most recent decisions.

</details>

With [Talk to agents](/lazynotch/docs/extensions/voice.html#answer-by-voice) on, you can also speak your own answer to a question. A permission request can never be answered by voice.

## Alerts, sounds and haptics {#alerts}

See [Alerts and sounds](/lazynotch/docs/alerts.html).

## Agents lazyNotch sees {#agents}

What lazyNotch gets from each agent, and how helpers and delegates show, is on [Agents and sessions](/lazynotch/docs/concepts/agents-and-sessions.html#agents). Devin Cloud sessions are in the [Devin guide](/lazynotch/docs/guides/devin.html#cloud).

## Connecting hooks {#hooks}

lazyNotch sees hooked agents through a small script that the agent runs on each event. The script talks only to a local socket (a file programs on this Mac use to talk), owned by your user. It exits without output when the socket is missing or not owned by you, so an agent never waits on lazyNotch while the app is closed. Setup adds the hooks on first run: choose agents and click **Connect**. To add or remove them later, use **Settings › Providers**.

Each provider row shows a state: **Installed**, **Install**, **Not found**, **Error**, **Off**, **Needs approval** and so on, with a health line (**Last event** and a time, or **No events yet**) and **Reconnect** and **Copy diagnostics** actions. Codex needs a second approval inside Codex. lazyNotch turns on the `hooks` feature in the Codex config and will not write to a `hooks.json` it cannot parse. A Claude account marked **Never touch** is skipped.

Hooks need the Command Line Tools for their Python. See [Install options](/lazynotch/docs/install.html) for Setup and [What lazyNotch reads and sends](/lazynotch/docs/privacy.html) for exactly which files are edited. [Troubleshooting](/lazynotch/docs/troubleshooting.html) covers agents that do not show up.

## The usage footer and quota {#usage-footer}

The footer at the bottom of the panel shows how much of your limit you have used.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/usage.png" width="1160" height="876" alt="The Usage page on Claude: the cost of the last 30 days, a bar chart by day, and a card with today’s cost, the session and weekly limits and the top model.">
<figcaption>The Usage page. Notice the limits on the right, with the time until each resets. Sample data.</figcaption>
</figure>

- A bar for the provider, such as **Claude Usage**, with the percentage used and **Resets in** a time. Before the first reply it says the figure appears after the first reply.
- A pace tick: **On pace for 60% by reset**, or **On pace to run out before reset**, with a time-to-exhaustion.
- **Fast** and **Extra usage** badges when they apply.
- Buttons for the other limits, such as weekly.
- A note such as **Claude weekly at 95%** when another limit is at 80% or more and is not the one on the bar.
- For Devin, **No daily or weekly quota** or **No spending cap** when there is no limit.

Click the bar or the closed-notch ring to open the usage detail. The ring follows [the provider you choose for it](/lazynotch/docs/notch.html#usage), and this footer still warns about all of them. **Reload usage** refreshes it. On failure an action appears, such as **Retry**, **Reconnect** or **Open Claude Code**. **Main usage bar** in **Settings › Appearance** picks Session (default) or Weekly.

If a refresh fails, the last numbers stay visible, dimmed, until their window resets.

:::tip[Privacy]
Live quota is opt-in. It uses your Claude or Codex login, at your own risk. Token and cost charts from local files work without it. See [What goes over the network](/lazynotch/docs/privacy.html#network).
:::

<details class="more">
<summary>Details: refresh rate</summary>

Usage figures refresh about every 60 seconds and again when the Mac wakes.

</details>

## Signals from scripts {#signals}

Any script can put a small pill at the top of Fleet. A pill has a title, an optional detail and link, and a level of **info** or **alert**. Clicking a pill with a link opens it in your browser, and the cross dismisses it. A signal plays the alert sound, unless sounds are muted, a terminal is in front with **Quiet while a terminal is in front** on, or a Focus session holds sounds.

This needs the **Agent tools** extension, which is off by default. With it off, signals are refused. The message format and a worked example are on [Agent tools](/lazynotch/docs/extensions/agent-tools.html).

<details class="more">
<summary>Details: pill limits</summary>

lazyNotch keeps up to 4 pills and drops any older than 30 minutes. It accepts 10 signals a minute and drops the rest without a sound.

</details>

## Settings {#settings}

Each row and its default is in the [Settings reference](/lazynotch/docs/settings.html), mostly under [General](/lazynotch/docs/settings.html#general), [Appearance](/lazynotch/docs/settings.html#appearance), [Alerts](/lazynotch/docs/settings.html#alerts) and [What lazyNotch touches](/lazynotch/docs/settings.html#touches).
