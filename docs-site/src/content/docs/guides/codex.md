---
title: "Codex"
description: "Connect Codex, approve its hooks, and see its sessions in the notch."
---

You connect Codex and see its sessions in the notch. Codex needs one extra step: you approve the hooks inside Codex.

## Connect {#connect}

1. Open **Settings › Providers** and switch on the **Codex** row. In first-run Setup, leave the Codex switch on and click **Connect**.
2. The row or Setup shows the approval steps. Click **Open in Terminal**, or **Copy command** and run it yourself. Codex starts.
3. In the Codex command-line tool, run `/hooks` and approve `lazynotch-codex-hook.sh` under **SessionStart**, **UserPromptSubmit** and **Stop**.
4. Click **Check again** in lazyNotch.
5. Send a message in a new Codex chat. A creature appears in the notch. Chats that were already open may need to be reopened.

Codex ignores the hooks until you approve them. There is no test button for Codex: its first real event is the test.

## What you get {#what-you-get}

- The session state, your prompts and the agent's replies.
- The permission mode, and when Codex compacts its context.
- A jump to the Codex desktop app, for sessions that run there.

Some Codex requests show as **needs you**. You cannot answer them in the notch: answer in Codex.

## Usage {#usage}

Live quota is off on a new install. To see it, switch on **Codex live quota** in **Settings › What lazyNotch touches**. It reads your Codex login and asks `chatgpt.com`.

## What changes on your Mac {#changes}

lazyNotch adds its script and three events to `~/.codex/hooks.json`, and sets `hooks = true` in `~/.codex/config.toml`. See [Hooks](/lazynotch/docs/concepts/hooks.html#added).

## If Codex does not show up {#problems}

See [Codex agents never show up](/lazynotch/docs/troubleshooting.html#codex-agents-never-show-up).
