---
title: "Dispatch"
description: "Dispatch starts a new Claude Code session on a task straight from the panel, in Herdr, in tmux or without a terminal."
---

Dispatch starts a new Claude Code session on a task straight from the panel, in Herdr, in tmux or without a terminal.

<dl class="glance">
<div><dt>What it is</dt><dd>Panel tab (or switch inside Rewrite) to launch Claude Code agents in a folder or worktree.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Dispatch</dd></div>
<div><dt>Defaults</dt><dd>Off; starts agents in Herdr when it is installed</dd></div>
<div><dt>Needs</dt><dd>The local <code>claude</code> CLI. Herdr and tmux 3.0+ are optional</dd></div>
</dl>

## What it does {#what-it-does}

Dispatch launches a new Claude Code agent in any folder you pick: in a Herdr tab, a tmux window or in the background with no terminal. You can pick its model, attach pictures and files, and create a fresh git worktree first. It adds a **Dispatch** tab, or shares the **Rewrite** tab behind an **Agent** switch when Rewrite is on.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/dispatch.png" width="808" height="880" alt="The Dispatch tab with the headline Dispatch an agent, a prompt field prefixed with &gt; agent, Folder and Profile chips, Start agent button, and the Use a new git worktree checkbox.">
<figcaption>The Dispatch tab when Rewrite is off. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

Dispatch needs Claude Code. Without it, the Extensions row is disabled and reads **Needs Claude Code**. Herdr and tmux are optional.

1. Open **Settings › Extensions** and switch on **Dispatch**.
2. Open the panel. A **Dispatch** tab appears (or an **Agent** switch inside **Rewrite** if Rewrite is on).

<details class="more">
<summary>Details: install defaults and hint text</summary>

Dispatch is off on a new install; upgrades from builds without extensions keep it on. First-run Setup offers it as **Dispatch · start agents** when Claude Code, Herdr or tmux is installed, and its Extensions hint reads “Start an agent from the panel, with or without a terminal.”

</details>

## What you see {#what-you-see}

The headline reads **Dispatch an agent** (with a **Text** / **Agent** switch on the right when [Rewrite](/lazynotch/docs/extensions/rewrite.html) is also on).

- **Task field.** Prompt box prefixed with `> agent`.
- **Folder &amp; Profile chips.** Pick your target folder and Claude account (**Profile** is hidden when no eligible profile exists).
- **Model.** The model and how hard it thinks, in one list. Both are Claude’s own default until you pick.
- **Starts in.** **Herdr**, **tmux** or **No terminal**. Hidden while this Mac has only one of them.
- **Attach files….** Up to five files. Or paste a copied picture or file with <span class="keys"><kbd>Cmd</kbd>+<kbd>V</kbd></span>. The cross takes one off.
- **Use a new git worktree.** Checkbox inside git repos that previews the new folder and branch name.
- **Start agent &amp; progress.** Launches the session and tracks **Worktree** (if ticked), **Tab** (not without a terminal), **Claude**, and **Task**.
- **Hatched creature.** Appears asleep in slate on launch and wakes up on the new session’s first hook event.

### Failure messages

| Context | Messages |
| --- | --- |
| Herdr | “Herdr isn’t installed.”, “Herdr couldn’t open a tab there.”, “Claude didn’t start in the new tab.”, “This Claude profile is excluded.”, “Claude started, but the task wasn’t sent. It is still in the box.” |
| tmux | “tmux isn’t installed.”, “tmux 3.0 or newer is required.”, “No running tmux session was found.”, “This Claude profile is excluded.”, “Enter a task to start an agent.”, “Claude CLI wasn’t found.”, “tmux couldn’t open a window there.” |
| No terminal | “Claude doesn’t trust &lt;folder&gt; yet. Run claude there once, accept its question, then start again.”, “Claude didn’t start.”, “Claude didn’t start: &lt;reason&gt;” |
| Worktree | “Selected folder is not inside a git repository.”, “Could not derive a valid worktree name from the task.”, “Worktree folder already exists: &lt;name&gt;”, “Couldn’t create git worktree: &lt;name&gt;”. If launch fails after creating a worktree, “The worktree was left at &lt;path&gt;.” is appended. |
| Day Notes shortcut | “Sending a line to an agent needs Dispatch on, and Claude Code installed.”, “Start an agent from Dispatch once to choose a folder.”, “An agent is already starting.” |

<details class="more">
<summary>Details: UI labels and progress indicators</summary>

- **Task &amp; chips:** Placeholder reads “What should the new agent do?”. Folder chip shows the folder name (or `parent/name` when two listed folders share a name), or **Choose folder…**.
- **Start agent:** Changes to **Starting…** while launching, or prompts beneath what is missing (“Type what the agent should do”, “Choose a folder”, “Choose a profile”, or “Turn a Claude profile on in Settings to dispatch.”).
- **Worktree &amp; backend note:** Outside git repos, the checkbox reads “This folder isn’t in a git repository.”; inside one, ticking it shows **New folder &lt;repo&gt;-&lt;slug&gt; · branch notchdeck/&lt;slug&gt;**. Before launch, the backend note reads “Opens a Herdr tab in the folder and starts Claude with your task.” or “Opens a tmux window in the folder and starts Claude with your task.” Without a terminal it reads “Starts Claude in the folder without a terminal. You can open it in one later.”
- **Progress &amp; launch:** Step icons show pending rings, running lime dots, done checkmarks, or failed crosses. Success reads “Started in a new Herdr tab. It joins the flock on its first event.” or “Started in a new tmux window. It joins the flock on its first event.”

</details>

## How to use it {#how-to-use-it}

- **Pick a folder and profile.** Choose from live Claude sessions (which sets both folder and profile), up to 8 recent folders, or **Choose folder…**, then pick any enabled Claude account not marked **Never touch**.
- **Use a git worktree.** Tick **Use a new git worktree** to create `<parent>/<repo>-<slug>` on branch `notchdeck/<slug>` before launching.
- **Launch and follow.** Click **Start agent** or press <kbd>Return</kbd>; once the hatched creature wakes, click it to jump to [Fleet](/lazynotch/docs/fleet.html).
- **Send from Day › Notes or Rewrite.** Press <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span> in [Day](/lazynotch/docs/extensions/day.html) **Notes** to dispatch the current line using Dispatch’s folder and profile, or type `> agent [task]` in [Rewrite](/lazynotch/docs/extensions/rewrite.html).

### Start without a terminal {#no-terminal}

1. Under **Starts in**, pick **No terminal**.
2. Start the agent. It runs in the background and shows on [Fleet](/lazynotch/docs/fleet.html) like any other.
3. To see it in a terminal, open its conversation and press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span>. A terminal window opens with `claude attach`.

Claude Code starts a background agent only in a folder it already trusts. In a new folder, run `claude` there once and accept its question.

### Go on with an earlier session {#earlier}

**Earlier sessions** lists the Claude sessions that have ended, newest first, from the accounts lazyNotch is on for.

1. Click a session. It opens in a new Herdr tab or tmux window, or in a terminal window with **No terminal**.
2. Click the pin on a session to keep it at the top, however old it gets.
3. Click **All folders** to see one folder only.

A session that is still open isn't listed, because it can't run twice. Sessions that scripts started and sessions whose folder is gone are left out too.

### Keyboard shortcuts

| Key | What it does |
| --- | --- |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>V</kbd></span> | Attaches a copied picture or file. Copied text goes into the task. |
| <span class="keys"><kbd>Ctrl</kbd>+<kbd>5</kbd></span> | Switches to Dispatch (or Rewrite when both are on). |
| <kbd>Return</kbd> | Starts the agent when task, folder, and profile are set. |
| <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span> | In **Day › Notes**, dispatches the current line as a task. |

<details class="more">
<summary>Details: backend detection, worktree slugs, and creature matching</summary>

- **Claude Code only:** Dispatch launches Claude Code agents only (not Codex or Devin); non-default profiles run with `CLAUDE_CONFIG_DIR` set to that profile’s directory.
- **Backend selection:** If `herdr` exists at `/opt/homebrew/bin/herdr`, `/usr/local/bin/herdr`, `~/.local/bin/herdr`, or `~/.cargo/bin/herdr`, lazyNotch uses Herdr unless you choose another way in **Start agents in**. Without Herdr it uses tmux while a tmux 3.0+ server has running sessions, and otherwise starts the agent without a terminal. A saved choice that is no longer installed falls back in the same order.
- **Worktree slugs &amp; failures:** Slugs use lowercase letters, numbers, and hyphens up to 40 characters (falling back to `task-<epoch>`). If launch fails after creating a worktree, lazyNotch leaves it in place.
- **Attached files:** Their paths are added to the task. Claude may read those files without asking. It still asks for a file whose name contains a pattern character, such as `*` or `(`.
- **Day Notes &amp; creature pairing:** When Day is on, Notes shows `⇧⌘↩ sends to an agent`, and dispatching a line leaves the draft in Dispatch untouched. Hatched creature matching pairs the first Claude session matching the target folder whose start time is within 1 second before clicking **Start agent** onward.

</details>

## Settings {#settings}

Open **Settings › Extensions** and choose **Dispatch settings**, which shows while Dispatch is on. It offers **Start agents in** with the ways this Mac has: **Herdr**, **tmux** and **No terminal**. With only Claude Code installed, it reads “Agents start without a terminal. Install Herdr or tmux to start them there.”

**Put idle agents to sleep after** is **Off** until you choose a time, from 30 minutes to 24 hours. It frees the memory of agents you forgot about:

- Only Claude agents you started, or went on with, from this page.
- Never one that is working, has a command running or needs you, nor one whose pane you are looking at.
- The conversation stays. Click it under [Earlier sessions](#earlier) to go on.

| Setting | Default | What it does |
| --- | --- | --- |
| Dispatch | Off | Adds Dispatch to the panel. Polls tmux sessions only while tmux is the tool in use. |
| Start agents in | Herdr, then tmux, then no terminal | Shown when this Mac has more than one. With tmux chosen and no session running, Dispatch uses the next one. |

## Permissions and network {#permissions}

Dispatch requests only standard macOS file-picker access when you browse with **Choose folder…**.

:::tip[Privacy]
Dispatch runs local `herdr`, `tmux`, `git`, and `claude` commands and makes no network requests of its own. While the page is open, it reads the end of your newest Claude session files for their title and folder. That stays on this Mac. A pasted picture is saved in `~/Library/Application Support/lazyNotch/Attachments`, in a folder only you can read. It is removed after 7 days, or when you switch Dispatch off.
:::

<details class="more">
<summary>Details: polling intervals</summary>

Turning Dispatch on starts tmux polling, only while tmux is the tool in use, on a 30-second base interval with backoff up to 120 seconds, reset on hook events. Herdr polling runs whenever `herdr` is installed, even with Dispatch off.

</details>

## When it’s off {#when-its-off}

- Stops tmux polling (when started by Dispatch).
- Removes the **Dispatch** tab, or removes the **Agent** switch from **Rewrite**.
- Disables `> agent` in Rewrite and <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span> dispatch in **Day › Notes**.
- Stops putting idle agents to sleep.
- Stops reading session files. Pins stay saved in preferences.
- Removes the pictures you pasted. Files you attached are never touched.
- Up to 8 recent dispatched folders stay saved in preferences.

## Related {#related}

- [Rewrite](/lazynotch/docs/extensions/rewrite.html), which shares the tab when both are on
- [Day](/lazynotch/docs/extensions/day.html), for dispatching a line from Notes
- [Fleet and agents](/lazynotch/docs/fleet.html)
- [Settings reference](/lazynotch/docs/settings.html)
