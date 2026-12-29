---
title: "Rewrite"
description: "Rewrite transforms text from your clipboard or answers quick prompts using your local Claude CLI."
---

Rewrite transforms text from your clipboard or answers quick prompts using your local Claude CLI.

<dl class="glance">
<div><dt>What it is</dt><dd>Panel tab for rewriting clipboard text, custom chips, and quick <code>&gt;</code> commands.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Rewrite</dd></div>
<div><dt>Defaults</dt><dd>Off; no global shortcut set</dd></div>
<div><dt>Needs</dt><dd>Local <code>claude</code> CLI (Reminders via Day for <code>&gt; task</code>)</dd></div>
</dl>

## What it does {#what-it-does}

Rewrite adds a tab to clean up, shorten, or reformat copied text, ask follow-ups, and save custom prompts as chips. The prompt box also runs `>` commands for reminders, Focus, URLs, and [Dispatch](/lazynotch/docs/extensions/dispatch.html).

<figure>
<img loading="lazy" src="/lazynotch/docs/img/rewrite.png" width="808" height="880" alt="The Rewrite tab with the Text and Agent switch, the prompt box, source text from the clipboard, six rewrite chips, and three recent clipboard items with Command 1 to 3 keycaps.">
<figcaption>The Rewrite tab with source text loaded and Dispatch also turned on. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Rewrite**.
2. <span class="tag">Optional</span> Open **Rewrite settings** and record a global shortcut.
3. Open the panel. A **Rewrite** tab is there.

<details class="more">
<summary>Details: install defaults and startup</summary>

Rewrite is off on a new install and stays off when upgrading from an earlier build. First-run Setup offers it as **Rewrite · clipboard**, and its Extensions hint reads “Rewrite what you copied, with a shortcut.”

Switching it on starts in-memory clipboard polling every second and registers any saved global shortcut. No shortcut is set by default.

</details>

## What you see {#what-you-see}

The headline reads **Rewrite the clipboard**, with a **Text** / **Agent** switch on the right when [Dispatch](/lazynotch/docs/extensions/dispatch.html) is on and Claude Code is installed.

- **Composer.** Multi-line prompt box with a command hint underneath for `> task`, `> focus`, `> open`, and `> agent`.
- **Source.** Shows loaded clipboard text with **Clear** and **Edit chips…**, or **Paste clipboard** when empty.
- **Chips.** Six built-in actions — **Fix grammar**, **Clearer**, **Shorter**, **Formal**, **Bullets**, and **Markdown** — plus custom chips from `rewrite-actions.json`.
- **Recent clipboard.** Shown before a request or failure; lists up to 9 plain-text entries held in memory with <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd>–<kbd>9</kbd></span> keycaps.
- **Reply card.** Shows **Asking Claude…** and **Cancel** while running, then a streaming reply with **Copy**, **Changes**, and **New chat**; hovering or focusing a typed prompt reveals **Save as chip**.

### Messages and errors

| Message | What it means |
| --- | --- |
| The clipboard holds a password or other secret, so it wasn’t used. | Entry is tagged by a password manager as concealed, transient, or auto-generated. |
| The clipboard has no text. | Clipboard held no plain text when pasting or pressing the shortcut. |
| rewrite-actions.json couldn’t be read | Your custom chips file contains invalid JSON. |
| Turn on Day in Extensions to use this. | You ran `> task` or `> focus` while [Day](/lazynotch/docs/extensions/day.html) is off. |
| Allow Reminders on the Day tab to add tasks. | You ran `> task` without Reminders permission. |
| No Claude account is set up in lazyNotch. Turn a profile on in Settings. | Every Claude account is off or marked **Never touch**. |
| Couldn’t find the claude command. Install Claude Code, then try again. | lazyNotch could not locate the local `claude` CLI. |
| Claude took too long to answer | The run exceeded its 90-second timeout. |
| Claude returned an empty reply | The CLI exited without output. |
| Claude couldn’t finish this. Try again, or check Claude Code in a terminal. | The CLI returned an error (up to 300 characters shown). |

All Claude failure messages except the missing-account message include a **Try again** button.

<details class="more">
<summary>Details: UI states, placeholders, and sizes</summary>

- **Composer:** 1 to 6 visible lines with a sparkles icon. Placeholder reads “Ask, or say how to change the text…” before a reply and “Ask a follow-up or ask for changes…” once a thread starts.
- **Command hint:** Reads `> task · > focus · > open`, or `> agent · > task · > focus · > open` when Dispatch is available. Hovering shows `> task <text>`, `> focus <minutes>`, `> open <url>`, and `> agent <task>`.
- **Source box:** Empty shows **Paste clipboard**, “to use the chips”, and **Edit chips…**. Loaded shows **Source · &lt;N&gt; character(s)** (or **Source · 20,000 of &lt;N&gt; characters** if trimmed) and scrolls up to 160 pt tall when idle, shrinking to 70 pt once a run starts, finishes, or fails.
- **Recent clipboard:** Shows **· ⌘1–&lt;N&gt;** when 2 or more items exist, displaying up to 400 characters across 2 lines per entry.
- **Reply card &amp; chips:** Shows a lime dot while writing and a slate checkmark when done. **Copy** turns to **Copied** for 1.5 seconds (with a `⇧⌘C` keycap when **Show key hints on permission requests** is on). **Changes** appears when the reply differs from Source or the previous reply. **Save as chip** (also in the request context menu) opens an inline **Name this chip** field.

</details>

## How to use it {#how-to-use-it}

- **Load text.** Switch to the **Rewrite** tab, press your recorded shortcut, click **Paste clipboard**, press <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd>–<kbd>9</kbd></span>, or paste long/multi-line text directly into an empty composer.
- **Run chips or prompts.** Click any chip to rewrite the latest reply (or Source), or type an instruction and press <kbd>Return</kbd>. With Source empty, typing asks a plain question.
- **Review changes.** Click **Changes** or hold <kbd>Opt</kbd> for a word-by-word diff (removals struck through, additions in medium weight).
- **Custom chips.** Click **Edit chips…** to edit `rewrite-actions.json`, or click **Save as chip** on any typed request bubble.

### Ask about a folder {#folder}

1. With no text loaded, click **Ask about a folder…** and pick one.
2. Type your question and press <kbd>Return</kbd>. Ask follow-ups the same way.
3. Click **Clear** to go back to text.

Claude can read and search that folder, and nothing outside it. It can't change files, run commands or use the internet. Your whole home folder can't be picked, because it holds keys and mail.

### Prompt commands

| Command | What it does |
| --- | --- |
| `> task <text>` | Adds a reminder in [Day](/lazynotch/docs/extensions/day.html) (“Added to Reminders: &lt;title&gt;” or “Couldn’t save the task. Check Reminders and try again.”). |
| `> focus <minutes>` | Starts a Focus timer in Day for 1–600 whole minutes (“Focus started · &lt;duration&gt;”). Invalid values show the command hint. |
| `> open <url>` | Opens an `http` or `https` URL in your default browser, adding `https://` if omitted (“Opening &lt;host&gt;” or “Couldn’t open &lt;host&gt;.”). |
| `> agent [task]` | Switches to [Dispatch](/lazynotch/docs/extensions/dispatch.html) mode (when Dispatch is on and Claude Code is installed) with the task pre-filled. |

### Keyboard shortcuts

| Key | What it does |
| --- | --- |
| Recorded shortcut | Opens Rewrite, focuses the composer, and loads the clipboard. |
| <span class="keys"><kbd>Ctrl</kbd>+<kbd>5</kbd></span> | Switches to the Rewrite tab. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd>–<kbd>9</kbd></span> | Loads entry 1–9 from Recent clipboard as Source before a chat starts. |
| <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>C</kbd></span> | Copies the latest reply. |
| Hold <kbd>Opt</kbd> | Shows the word-level diff on replies. |
| <kbd>Return</kbd> | Submits the composer instruction or chip name. |
| <kbd>Esc</kbd> | Cancels inline chip naming. |

<details class="more">
<summary>Details: auto-load rules, limits, and CLI execution</summary>

- **Automatic clipboard load:** Switching directly to Rewrite loads the clipboard only when not in agent mode, Source, chat, and composer are empty, and no run is active. Reopening the panel when Rewrite is already active does not read the clipboard. Your global shortcut loads the clipboard unless a conversation or run is active. Pasting text with a newline or over 200 characters into an empty idle composer (when Source and chat are empty and text does not start with `>`) moves it into Source automatically.
- **Follow-ups &amp; diffs:** Follow-up messages carry Source and all prior turns. Word diff compares against Source on the first turn or the previous reply on follow-ups, and is disabled if either text exceeds 3,000 tokens.
- **Custom chips file:** Lives at `~/Library/Application Support/lazyNotch/rewrite-actions.json` (creates a starter file if missing, or reveals it in Finder if no app handles `.json`). Titles saved via **Save as chip** longer than 24 characters are clipped with `…` (<kbd>Return</kbd> saves, <kbd>Esc</kbd> cancels).
- **Caps &amp; CLI execution:** Source text and clipboard entries cap at 20,000 characters; clipboard history holds at most 9 unique non-whitespace entries in memory (copying an existing entry moves it to the top). Each Claude run executes `claude -p --model haiku` inside an empty temporary directory with tools, slash commands, MCP servers, and session persistence disabled, timing out after 90 seconds (5-second grace period before force-kill). A question about a folder runs in that folder with `--model sonnet --tools Read,Grep,Glob --permission-mode dontAsk` and may take 5 minutes. The folder’s own Claude settings and hooks are not used.

</details>

## Settings {#settings}

Open **Settings › Extensions › Rewrite settings** while Rewrite is on.

| Setting | Default | What it does |
| --- | --- | --- |
| Rewrite | Off | Adds the Rewrite tab and starts in-memory clipboard history. |
| Rewrite (Rewrite settings) | Not set | Global shortcut that opens Rewrite and loads the clipboard. Must include <kbd>Cmd</kbd>, <kbd>Opt</kbd>, or <kbd>Ctrl</kbd> (<kbd>Esc</kbd> cancels, <kbd>Delete</kbd> clears). Cannot match **Toggle panel** or **Next agent waiting** (“That shortcut is already used by another action.”). |

Two settings elsewhere affect Rewrite: **Show key hints on permission requests** in **Settings › General** (default On) controls the `⇧⌘C` keycap on **Copy**, and **Never touch** on a Claude account in **Settings › Providers** prevents Rewrite from using that account.

## Permissions and network {#permissions}

Rewrite needs no macOS permission of its own; `> task` uses [Day](/lazynotch/docs/extensions/day.html)’s Reminders access. <span class="perm">Requires permission (via Day): Reminders</span>

:::tip[Privacy]
Clipboard history stays in memory on your Mac, skips password-manager secrets, and is never written to disk. Running a rewrite sends Source text and your prompt to Anthropic. A question about a folder also sends what Claude reads there. Both go through your local `claude` CLI, using the first lazyNotch-enabled Claude account not marked **Never touch**. Only proxy/CA variables and `ANTHROPIC_*` / `CLAUDE_CODE_USE_*` environment variables are passed to the CLI.
:::

## When it’s off {#when-its-off}

- Clipboard polling stops at once and all in-memory history entries are erased.
- The global shortcut is unregistered (your saved shortcut stays stored).
- The **Rewrite** tab disappears (or switches to **Dispatch** if [Dispatch](/lazynotch/docs/extensions/dispatch.html) is on).
- Your custom chips file at `~/Library/Application Support/lazyNotch/rewrite-actions.json` stays on disk.

## Related {#related}

- [Dispatch](/lazynotch/docs/extensions/dispatch.html), which shares the tab when both are on
- [Day](/lazynotch/docs/extensions/day.html), for `> task` and `> focus`
- [Settings reference](/lazynotch/docs/settings.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
