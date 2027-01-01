---
title: "Hooks"
description: "What lazyNotch adds to your agents' config files, what an event contains, and what happens when the app is closed."
---

You learn exactly what lazyNotch changes in your agents' config, why, and what each event carries.

A hook is a command that an agent runs on an event. lazyNotch needs hooks because they are how an agent tells another program what it is doing.

## What is added {#added}

Nothing is added until you click **Connect** in Setup, or switch a provider on in **Settings › Providers**. [Cursor](/lazynotch/docs/guides/cursor.html) starts switched off in both places. In Setup, **Customize** and then **Show changes** shows the edit first.

| Agent | Config changed | Script added | Events |
| --- | --- | --- | --- |
| Claude Code | `settings.json` in each connected account folder, such as `~/.claude` | `~/Library/Application Support/lazyNotch/hooks/lazynotch-hook.sh`, plus a small forwarder at `hooks/lazynotch-hook.sh` in the account folder | `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `PreCompact`, `Stop`, `SubagentStart`, `SubagentStop` |
| Codex | `~/.codex/hooks.json`, and `hooks = true` under `[features]` in `~/.codex/config.toml` | `~/.codex/hooks/lazynotch-codex-hook.sh` | `SessionStart`, `UserPromptSubmit`, `Stop` |
| Devin | `~/.config/devin/config.json` | `~/.config/devin/hooks/lazynotch-devin-hook.sh` | `SessionStart`, `SessionEnd`, `UserPromptSubmit`, `PreToolUse`, `PostToolUse`, `Stop` |
| Cursor, off until you switch it on | `~/.cursor/hooks.json` | `~/.cursor/hooks/lazynotch-cursor-hook.sh` | `sessionStart`, `sessionEnd`, `beforeSubmitPrompt`, `postToolUse`, `postToolUseFailure`, `subagentStop`, `stop` |
| Gemini CLI, off until you switch it on | `~/.gemini/settings.json` | `~/.gemini/hooks/lazynotch-agent-hook.sh` | `SessionStart`, `SessionEnd`, `BeforeAgent`, `AfterAgent`, `BeforeTool`, `AfterTool`, `Notification` |
| Copilot CLI, off until you switch it on | `~/.copilot/hooks/lazynotch.json` | `~/.copilot/hooks/lazynotch-agent-hook.sh` | `UserPromptSubmit`, `PreToolUse`, `PermissionRequest`, `PostToolUse`, `Notification`, `Stop`, `SessionEnd` |
| OpenCode, off until you switch it on | none | `~/.config/opencode/plugins/lazynotch.js`, a plugin | OpenCode’s own plugin events |

lazyNotch keeps your own hooks and settings. The first time it writes over an existing file, it keeps a copy beside it, ending in `.lazynotch-bak`. If it cannot read a file safely, it leaves the file as it is. A Cursor `hooks.json` that lazyNotch made itself is not copied, and disconnecting removes it if nothing else is in it.

Connecting Antigravity adds no hook. When `~/.gemini/antigravity-cli` exists, switching it on in **Settings › Providers** copies `~/.gemini/antigravity-cli/settings.json` to `settings.json.notchdeck-backup`, writes a relay script to `~/.notchdeck/`, and changes the `statusLine` command in `settings.json` to run that relay. Turning it off restores the old `statusLine` command (or removes `statusLine` if there was none).

## What an event contains {#event}

The script sends a short JSON message to the app. For Claude Code it can hold:

- the session id, the working folder and the path of the transcript
- the event name, the permission mode and whether the session is interactive
- your prompt, when you send one
- the tool name and its input. Long text in the input is cut at 2,000 characters, except the command. A permission request is sent whole, so the card shows what you approve.
- which terminal or Herdr pane the agent runs in, and the process id, so a click can jump there
- the Claude account folder, when it is not the default
- details of helpers, when there are any

Codex sends the session id, folder, transcript path, event, permission mode, your prompt and whether it has attachments, its process, and the terminal. Devin sends the session id, folder, event, your prompt, the tool and its input, the last reply at the end of a turn, and the terminal.

Cursor sends the conversation id, folder, event, your prompt and whether it has file attachments, and the tool name, tool id and input. Long text in the input is cut at 2,000 characters, except the command. Cursor also gives the script your email address, which is not passed on.

OpenCode, Gemini CLI and Copilot CLI send the session id, folder, event, your prompt, the tool and its input, the last reply where there is one, and the terminal. Gemini CLI and Copilot CLI also send the path of the session file, which lazyNotch reads only to notice that you cancelled.

Cursor also runs hooks made for Claude Code. lazyNotch’s Claude Code hook ignores events that come from Cursor, so a Cursor chat does not appear as a Claude agent.

The message goes to the app on your Mac and nowhere else.

## A permission request {#permission}

Claude Code, OpenCode and Copilot CLI requests can be answered in the notch.

1. Claude Code runs the `PermissionRequest` hook.
2. The script sends the request and waits, for up to 290 seconds.
3. The notch shows a card. It takes your answer for 285 seconds.
4. Your answer goes back through the script. Claude Code continues, or is refused.
5. With no answer in time, you answer in the terminal: see [When the card can no longer answer](/lazynotch/docs/fleet.html#when-the-card-can-no-longer-answer).

<figure class="not-content">
<svg role="img" viewBox="0 0 320 414" width="320" style="max-width:100%;height:auto;display:block;margin:0 auto" font-family="inherit">
<title>A permission request, from question to answer</title>
<rect x="10" y="4" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="25" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Claude Code</text>
<text x="160.0" y="44" font-size="13" text-anchor="middle" fill="currentColor">wants to run a tool</text>
<line x1="40" y1="56" x2="40" y2="80" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 79L40 86L44 79Z" fill="currentColor"/>
<text x="52" y="75.0" font-size="13" text-anchor="start" fill="currentColor">PermissionRequest</text>
<rect x="10" y="88" width="300" height="68" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="109" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Hook script</text>
<text x="160.0" y="128" font-size="13" text-anchor="middle" fill="currentColor">sends it, then waits</text>
<text x="160.0" y="146" font-size="13" text-anchor="middle" fill="currentColor">up to 290 seconds</text>
<line x1="40" y1="158" x2="40" y2="182" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 181L40 188L44 181Z" fill="currentColor"/>
<text x="52" y="177.0" font-size="13" text-anchor="start" fill="currentColor">over the local socket</text>
<rect x="10" y="190" width="300" height="68" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="211" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Card in the notch</text>
<text x="160.0" y="230" font-size="13" text-anchor="middle" fill="currentColor">you choose Yes or No</text>
<text x="160.0" y="248" font-size="13" text-anchor="middle" fill="currentColor">open for 285 seconds</text>
<line x1="40" y1="260" x2="40" y2="284" stroke="currentColor" stroke-width="1.5"/>
<path d="M36 283L40 290L44 283Z" fill="currentColor"/>
<text x="52" y="279.0" font-size="13" text-anchor="start" fill="currentColor">your answer goes back</text>
<rect x="10" y="292" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="313" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Claude Code</text>
<text x="160.0" y="332" font-size="13" text-anchor="middle" fill="currentColor">continues, or is refused</text>
<rect x="10" y="358" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="379" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">No answer in time</text>
<text x="160.0" y="398" font-size="13" text-anchor="middle" fill="currentColor">answer in the terminal</text>
</svg>
<figcaption>Claude Code, OpenCode and Copilot CLI requests can be answered in the notch.</figcaption>
</figure>

A headless run, such as `claude -p`, does not wait for the notch.

## When the app is closed {#closed}

The script first checks that the socket exists and belongs to you. If not, it exits at once with no output. Your agent does not wait, and nothing is stored for later.

## Remove them {#remove}

Use **Remove all hooks** in **Settings › What lazyNotch touches**, or switch one provider off in **Settings › Providers**. See [Update and uninstall](/lazynotch/docs/update-uninstall.html#remove-hooks).
