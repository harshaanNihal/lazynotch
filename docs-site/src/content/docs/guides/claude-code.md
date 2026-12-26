---
title: "Claude Code"
description: "Connect Claude Code, answer its requests from the notch, and jump back to its terminal."
---

You connect Claude Code and use everything lazyNotch can do with it. Claude Code is the only agent whose requests and questions you can answer from the notch.

## Connect {#connect}

1. Open **Settings › Providers**. You see a row for each Claude account that lazyNotch found.
2. Switch the row on. The badge reads **Installed**.
3. Start a new session with `claude`. A creature appears in the notch within half a minute, or at your first prompt.

[Hooks](/lazynotch/docs/concepts/hooks.html#added) lists what is changed in `settings.json`.

## Daily use {#use}

- **Answer a request.** Click the notch, read the card, click **Yes** or **No**. See [How to answer](/lazynotch/docs/fleet.html#answering).
- **Answer a question.** Click an option, or press <kbd>1</kbd> to <kbd>9</kbd>.
- **Approve several read-only requests.** Press <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span>.
- **Jump to the terminal.** Press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span>.
- **Reply without switching.** This works in Herdr, tmux and WezTerm, tools that split a terminal into panes: [tmux and Herdr](/lazynotch/docs/guides/tmux-and-herdr.html).

The panel shows the session's mode where it has one, such as **Plan Mode** or **Accept Edits**.

## Optional {#optional}

| You want | Turn on | Notes |
| --- | --- | --- |
| Your usage limit in the notch | **Claude live quota** in **Settings › What lazyNotch touches** | Reads your Claude Code login. The app warns that Anthropic restricts third-party use of subscription logins: use it at your own risk. |
| Cost by day and model | [Spend](/lazynotch/docs/extensions/spend.html) | Reads local session logs. |
| Claude to add reminders or post a note | [Agent tools](/lazynotch/docs/extensions/agent-tools.html) | Uses an MCP server. |
| Start Claude from the panel | [Dispatch](/lazynotch/docs/extensions/dispatch.html) | Needs Herdr or tmux. |

## More than one account {#accounts}

See [Several Claude accounts](/lazynotch/docs/guides/several-claude-accounts.html).

## If nothing shows {#problems}

Open **Settings › Providers**, then **Check my setup**. See [Troubleshooting](/lazynotch/docs/troubleshooting.html#connection).
