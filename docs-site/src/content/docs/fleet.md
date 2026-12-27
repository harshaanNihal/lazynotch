---
title: "Fleet and agents"
description: "See every agent session, answer permission requests and questions, and read your usage from the Fleet tab."
---

See every agent session, answer permission requests and questions, and read your usage from the Fleet tab.

<dl class="glance">
<div><dt>What it is</dt><dd>The first panel tab. Every agent session, your answers to permission requests, and your usage.</dd></div>
<div><dt>Where it lives</dt><dd>Click the notch. Fleet is always the first tab.</dd></div>
<div><dt>Defaults</dt><dd>Sleeping sessions retire after 5 hours. Live quota is off. Hookless agents are listed.</dd></div>
<div><dt>Needs</dt><dd>Hooks for Claude Code, Codex, Devin and, if you switch it on, Cursor. Command Line Tools for the hook script.</dd></div>
</dl>

## Creatures and their states {#creatures}

A creature stands for one agent session. Its colour is its mood.

| What you see | What it means |
| --- | --- |
| A glowing amber creature | Needs you. The agent is waiting on a permission request or a question. |
| A lively creature | Busy. The agent is working. |
| A dim creature | Resting. The agent is idle. |
| A dark creature | Asleep. Quiet for 5 minutes. |
| A small tick or cross under it | An unseen finish. The turn ended and you have not looked yet. A tick means it finished, a cross means it failed. |
| Up to three small dots, then **+N** | A roll call of its running helpers. |

Underneath, each session is in one of five states: idle, working, sleeping, compacting or waiting. A quiet session goes to sleep, unless it is waiting on you or has an unseen finish. A sleeping session leaves the flock after **Retire sleeping sessions** (5 hours by default) and returns the moment it sends its next event.

A finished turn stays marked as unseen if it was an interactive session and its terminal was not in front when it finished.

## The Fleet tab {#top-to-bottom}

Fleet lists every agent session lazyNotch knows about and lets you answer them.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/fleet.png" alt="The Fleet tab: a headline, a row of creatures, the session feed for the selected agent and the usage footer.">
<figcaption>The Fleet tab. Notice the headline, the flock of creatures, the feed below and the usage footer. Sample data.</figcaption>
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

Above the conversation, one header line shows the session’s name, the provider and how long it has run, a small context ring (point at it for the numbers) and the mode, where it has one: **Plan Mode**, **Accept Edits**, **Auto**, **Don’t Ask**, **Bypass**, **Read Only**, **Default** or **Full Access**. Under it, as they apply:

- A **Finished** line with the time and a file or failure count.
- The Git branch and pull request badge, when **Show Git branch &amp; PR** is on.
- The number of running helpers.
- The uncommitted changes as lines added and removed. Point at it for the file count, or click it to show the repository in Finder.
- A **Cache cools in m:ss** countdown for an idle Claude session, in the last minute of its prompt cache.

The conversation itself holds:

- Your latest message. It shows up to ten lines while it is nearly alone in the feed, and five after that. Click it to read all of it.
- Replies. A closed reply shows about eight lines, and the newest shows more. Where one is cut, it fades and shows an arrow. Click it to open or close it.
- Tool calls. In an unbroken run, the newest two stay and older finished ones fold into **N earlier tool calls**, with any failures counted. Click the line to open it.
- Answers you gave from the card. They name the question’s short label where every question has one, and otherwise read **You answered** with your answer or the number of questions.
- Running helpers (subagents), and delegates from T3 Code.

When two agents edit the same file, a collision banner appears with **More options** and **Mute for this repo**. When a hook stops reporting, a banner names the agent. If the Command Line Tools are missing, it reads **Command Line Tools missing: hooks can’t run**. Run `xcode-select --install` in Terminal, then choose **Reconnect** in **Settings › Providers**.

### Reply and jump

Type in **Reply to this agent…** and press the arrow button (**Send to agent**), or press <span class="keys"><kbd>Cmd</kbd>+<kbd>R</kbd></span> to focus the field. Replies reach a session running in Herdr, tmux or WezTerm. While a request card is showing, the field says **Answer the request above first**. If an agent is waiting and lazyNotch has no card for it, **Answer in the terminal** appears beside the waiting line, and it jumps there. If delivery fails you see **Couldn’t send. Open the terminal (⌘J).** Press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span> to jump to the agent’s terminal tab or pane.

<details class="more">
<summary>Details: row and feed limits</summary>

A reply preview on a row is cut at 50 characters. The feed keeps the last 10 replies, last 20 tool calls and last 5 answers you gave. The prompt cache lasts 5 minutes.

</details>

## Permission requests and questions {#permissions}

When a Claude Code session needs a decision, a card appears in its feed. There are two kinds: a permission request (allow a tool call) and a question with options.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/permission.png" alt="The Fleet tab with a permission request card showing a risk label, the command and the Yes and No choices.">
<figcaption>A permission request. Notice the risk badge and the key hints. Sample data.</figcaption>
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

For a Claude Code permission request in an interactive session, the hook itself waits up to 290 seconds while you answer in the notch.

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

Set these in **Settings › Alerts**. The bell in the panel header mutes and unmutes sounds.

- **Sound.** **Notification sound** plays when an agent needs you. The default is Purr. You can choose another built-in sound, **None**, or add your own audio file. **When an agent finishes** can use a different sound. Its default is **Same sound**.
- **Stay quiet.** **Quiet while a terminal is in front** skips the sound while a terminal app is in front, for needs-you as well as finished replies. **Stay quiet when you’re already in that agent’s pane** skips the glow and the sound when you are looking at that pane. The ear and the card still show. For an agent in Herdr or tmux it needs a terminal app in front, so working in an editor never silences it.
- **Wait reminder.** **Remind me once if an agent is still waiting** adds one reminder after 3, 5 (default) or 10 minutes. It shows as **waiting 5m** in the ears. It is dropped during a running Focus session.
- **Quiet watch.** A working agent that says nothing for 5 minutes (default; or Off, 10, 15) is marked **quiet 5m** in the ears and flock. No sound.
- **Live ears.** The readouts described on [The notch](/lazynotch/docs/notch.html#live-ears).
- **Haptics.** **Haptic feedback** in **Settings › General** gives a light trackpad tap when you toggle, select or press things in the panel.

<details class="more">
<summary>Details: sound and VoiceOver limits</summary>

- One session never plays a sound twice within 2 seconds.
- VoiceOver announces attention events at most once per 10 seconds for each session. Three or more arriving within 2 seconds are grouped.

</details>

## Agents lazyNotch sees {#agents}

| Agent | What lazyNotch gets |
| --- | --- |
| Claude Code | The full set: states, permission and question cards, helpers, transcripts, and one badge per Claude account when you use several config folders (colours Orange, Blue, Green, Purple, Pink, Teal). |
| Codex | States, transcripts, permission mode, compaction, and the jump to Codex Desktop. Some permission requests show as **needs you**. Answer them in Codex. |
| Devin | States and tool activity from the Devin CLI, and Devin Cloud sessions if you connect a key in **Settings › Providers**. No permission cards. Cloud polling talks to `api.devin.ai` and the key is kept in your Keychain. |
| Cursor | Off until you switch it on. Prompts and tool calls from the Cursor app. No permission cards, and it cannot show Cursor waiting. See [Cursor](/lazynotch/docs/guides/cursor.html). |
| Hookless agents | Agents without hooks that lazyNotch finds running on this Mac: `claude`, `codex`, `gemini`, `opencode`, `aider`, `cursor-agent`, `amp`, `goose` and `qwen`. |
| Antigravity | No hooks. Its usage and quota arrive through a local statusline file. |
| Herdr panes | lazyNotch runs `herdr agent list`, only when Herdr is installed, and shows an agent in a pane as working, needs you or idle. A Claude Code, Codex or Devin pane with no hooked session does not show as a pane. The exception is a Claude pane whose activity **Agent activity** can read. |

A hookless agent has no permission cards and cannot be answered from the notch. Click it to see its folder and mood. If **Agent activity** is on, you also see the last prompt and reply, for Claude only, read from its session files on this Mac. That setting is off by default. **Show agents without hooks** is on by default. A process or Herdr pane that belongs to a hooked session is listed once, under the hooked session.

Jumping works with 22 terminal and editor apps, and reaches the exact pane in Herdr, tmux, WezTerm and Kitty. **Terminal tabs** (on by default) lets lazyNotch pick the exact iTerm2 or Terminal tab, and macOS asks for Automation permission once.

<details class="more">
<summary>Details: how hookless agents are found</summary>

lazyNotch reads the process list every 10 seconds, slowing to every 30 while it finds nothing. A process using more than 2% CPU counts as working, otherwise idle.

</details>

### Helpers

A session’s helpers (subagents) show as rows in that session’s feed, not as sessions of their own. Claude Code reports them through its hooks. For Codex, lazyNotch follows each helper’s own session file in the same `~/.codex/sessions` folder. For Devin, while a helper call is in flight, it reads Devin’s local database `~/.local/share/devin/cli/sessions.db` about once a second. With [Spend](/lazynotch/docs/extensions/spend.html) on, it also reads that database for Devin’s tokens and cost. Devin’s quota comes from the Devin app’s own file, `~/Library/Application Support/Devin/User/globalStorage/state.vscdb`.

### T3 Code delegates

In T3 Code, a chat’s delegates run as Claude sessions of their own. lazyNotch shows each delegate as a row in the feed of the chat that started it. A delegate that needs you also gets its own creature. The chat’s finish is announced only once it hands back its final result. If lazyNotch missed the start of a delegation, it looks the delegate up once in T3 Code’s local database `~/.t3/userdata/statev2.sqlite`.

### Devin Cloud sessions

Devin sessions that run on Devin’s servers show once you paste a Devin API key under **Settings › Providers › Devin Cloud**. lazyNotch then asks Devin’s API every 10 seconds while one works, every 30 while they only wait on you, and every minute otherwise. If Devin limits the rate, it waits five minutes.

- A cloud session’s creature carries a **cloud** caption.
- Its feed shows the last prompt and Devin’s replies, and its child sessions show as helpers.
- Clicking it opens the session in Devin’s Mac app.
- With [Spend](/lazynotch/docs/extensions/spend.html), what each cloud session spends beyond your plan, as Devin reports it, is added to the Devin cost history by day and agent mode.
- Cloud sessions are not saved across relaunches. The next poll brings back the live ones.

### Antigravity

Antigravity has no hooks. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on its link, which **Settings › Providers** shows when the folder `~/.gemini/antigravity-cli` exists. Turning the link on copies `settings.json` to a backup, changes the `statusLine` command in `~/.gemini/antigravity-cli/settings.json`, and writes a relay script to `~/.notchdeck/`. Turning it off restores the old value.

## Connecting hooks {#hooks}

lazyNotch sees hooked agents through a small script that the agent runs on each event. The script talks only to a local socket on your Mac, owned by your user. It exits without output when the socket is missing or not owned by you, so an agent never waits on lazyNotch while the app is closed. Setup adds the hooks on first run: choose agents and click **Connect**. To add or remove them later, use **Settings › Providers**.

Each provider row shows a state: **Installed**, **Install**, **Not found**, **Error**, **Off**, **Needs approval** and so on, with a health line (**Last event** and a time, or **No events yet**) and **Reconnect** and **Copy diagnostics** actions. Codex needs a second approval inside Codex. lazyNotch turns on the `hooks` feature in the Codex config and will not write to a `hooks.json` it cannot parse. A Claude account marked **Never touch** is skipped.

Hooks need the Command Line Tools for their Python. See [Install and first run](/lazynotch/docs/install.html) for Setup and [What lazyNotch reads and sends](/lazynotch/docs/privacy.html) for exactly which files are edited. [Troubleshooting](/lazynotch/docs/troubleshooting.html) covers agents that do not show up.

## The usage footer and quota {#usage-footer}

The footer at the bottom of the panel shows how much of your limit you have used.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/usage.png" alt="The usage detail view on Claude, with the percent used, the time until reset and daily spend bars.">
<figcaption>The usage detail. Notice the percent used and the reset time. Sample data.</figcaption>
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
Live quota is opt-in. **Claude live quota** reads your Claude Code login from the Keychain and asks `api.anthropic.com`. **Codex live quota** reads `~/.codex/auth.json` and asks `chatgpt.com`. Both are off on a fresh install and carry a use-at-your-own-risk notice in the app. Token and cost charts from local files work without either. See [Live Claude quota](/lazynotch/docs/settings.html#quota).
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

| Setting | Default | What it does |
| --- | --- | --- |
| Show agents without hooks (**General**) | On | Lists agents lazyNotch finds running that it is not connected to. |
| Agent activity (**Agents &amp; data**) | Off | Shows what hookless agents are doing, from their session files. |
| Terminal tabs (**Agents &amp; data**) | On | Jumps to the exact iTerm2 or Terminal tab. Asks for Automation permission once. |
| Retire sleeping sessions (**General**) | 5 hours | 30 minutes, 1, 2, 5, 12 or 24 hours, or Off. Removes a sleeping agent from the flock after that long. |
| Show key hints on permission requests (**General**) | On | Shows the key caps on request cards. |
| After answering, go to the next waiting agent (**General**) | On | Only when **Next agent waiting** opened the panel. |
| Haptic feedback (**General**) | On | A light trackpad tap in the panel. |
| Show Git branch &amp; PR (**Appearance**) | On | Shows the branch and pull request. Uses your `gh` command to ask GitHub. |
| Main usage bar (**Appearance**) | Session | Session or Weekly. |
| Notification sound (**Alerts**) | Purr | The sound when an agent needs you. |
| When an agent finishes (**Alerts**) | Same sound | A separate sound for a finished turn. |
| Quiet while a terminal is in front (**Alerts**) | On | Skips the sound while a terminal is in front. |
| Stay quiet when you’re already in that agent’s pane (**Alerts**) | On | Skips the glow and sound when that pane is in front. |
| Remind me once if an agent is still waiting (**Alerts**) | Off | One reminder after 3, 5 or 10 minutes. 5 is the default delay. |
| Mark a working agent quiet after (**Alerts**) | 5 min | Off, 5, 10 or 15 minutes. |
| Claude live quota, Codex live quota (**What lazyNotch touches**) | Off | Opt in to live limits. An upgrade from an earlier build keeps Codex on. |

Every setting, with its screen, is in the [Settings reference](/lazynotch/docs/settings.html).
