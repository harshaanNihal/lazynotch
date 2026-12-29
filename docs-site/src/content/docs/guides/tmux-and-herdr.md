---
title: "tmux and Herdr"
description: "Jump to the right pane, reply from the notch, and start agents when you work in tmux or Herdr."
---

In tmux or Herdr, lazyNotch can take you to the exact pane of a session, send your reply to it, and start new Claude Code sessions.

## What each tool gets {#support}

| Where the agent runs | Jump to the exact pane | Reply from the panel | Dispatch |
| --- | --- | --- | --- |
| Herdr | Yes | Yes | Yes |
| tmux | Yes | Yes | Yes, tmux 3.0 or newer |
| WezTerm | Yes | Yes | No |
| Kitty, with a control socket | Yes | No | No |
| iTerm2 and Terminal | The exact tab, with **Terminal tabs** on | No | No |

For other apps, a jump brings the app to the front.

## Jump and reply {#jump}

1. Start your agent inside a tmux or Herdr pane. It needs no extra setup: the hook notes the pane.
2. Click the session in the notch.
3. Press <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span> to go to the pane, or type in **Reply to this agent…** and press **Send to agent**.

If a session started before you connected lazyNotch, start a new one.

## Herdr panes without hooks {#herdr-panes}

When Herdr is installed, lazyNotch also runs `herdr agent list`. An agent in a pane that has no hooks shows as working, needs you or idle.

## Start an agent {#dispatch}

Switch on [Dispatch](/lazynotch/docs/extensions/dispatch.html). It opens a Herdr tab or a tmux window in the folder you pick and starts Claude Code with your task. Choose which one under **Starts in**. **No terminal** starts Claude in the background instead.

## Fewer sounds while you watch {#quiet}

**Stay quiet when you're already in that agent's pane** is on by default. In Herdr or tmux it applies while a terminal app is in front. See [Make it quiet](/lazynotch/docs/guides/quiet-setup.html).
