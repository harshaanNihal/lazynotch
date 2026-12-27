---
title: "Files and events"
description: "Every folder lazyNotch writes, every config file it changes, and what each hook event does."
---

Look up where lazyNotch keeps its files, and what it does with each event.

## Where things are stored {#stored}

<figure class="not-content">
<svg role="img" viewBox="0 0 320 416" width="320" style="max-width:100%;height:auto;display:block;margin:0 auto" font-family="inherit">
<title>What lazyNotch stores, and where</title>
<rect x="10" y="4" width="300" height="68" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="25" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Your agents' config</text>
<text x="160.0" y="44" font-size="13" text-anchor="middle" fill="currentColor">hooks, and a .lazynotch-bak copy</text>
<text x="160.0" y="62" font-size="13" text-anchor="middle" fill="currentColor">~/.claude ~/.codex ~/.config/devin ~/.cursor</text>
<rect x="10" y="84" width="300" height="86" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="105" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Application Support</text>
<text x="160.0" y="124" font-size="13" text-anchor="middle" fill="currentColor">~/Library/Application Support/</text>
<text x="160.0" y="142" font-size="13" text-anchor="middle" fill="currentColor">lazyNotch/: socket, notes, log</text>
<text x="160.0" y="160" font-size="13" text-anchor="middle" fill="currentColor">NotchDeck/: cost ledgers</text>
<rect x="10" y="182" width="300" height="86" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="203" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Caches</text>
<text x="160.0" y="222" font-size="13" text-anchor="middle" fill="currentColor">~/Library/Caches/</text>
<text x="160.0" y="240" font-size="13" text-anchor="middle" fill="currentColor">CostUsage/: cost cache</text>
<text x="160.0" y="258" font-size="13" text-anchor="middle" fill="currentColor">Notchfly/: media helper link</text>
<rect x="10" y="280" width="300" height="68" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="301" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">macOS</text>
<text x="160.0" y="320" font-size="13" text-anchor="middle" fill="currentColor">preferences: your settings</text>
<text x="160.0" y="338" font-size="13" text-anchor="middle" fill="currentColor">Keychain: lazyNotch's own keys</text>
<rect x="10" y="360" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="381" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Only with Antigravity</text>
<text x="160.0" y="400" font-size="13" text-anchor="middle" fill="currentColor">~/.notchdeck/</text>
</svg>
<figcaption>Everything here is on your Mac.</figcaption>
</figure>

### Config files it changes {#config}

| Agent | Files |
| --- | --- |
| Claude Code | `settings.json` and `hooks/lazynotch-hook.sh` in each connected account folder, such as `~/.claude` |
| Codex | `~/.codex/hooks.json`, `~/.codex/config.toml`, `~/.codex/hooks/lazynotch-codex-hook.sh` |
| Devin | `~/.config/devin/config.json`, `~/.config/devin/hooks/lazynotch-devin-hook.sh` |
| Cursor, only if connected | `~/.cursor/hooks.json`, `~/.cursor/hooks/lazynotch-cursor-hook.sh` |
| Antigravity, only if connected | `~/.gemini/antigravity-cli/settings.json`, with a copy in `settings.json.notchdeck-backup` |

The first change to an existing file keeps a copy beside it, ending in `.lazynotch-bak`. A Cursor `hooks.json` that lazyNotch made itself is not copied, and disconnecting removes it if nothing else is in it.

### Its own files {#own}

| Path | What it holds |
| --- | --- |
| `~/Library/Application Support/lazyNotch/lazynotch.sock` | The local socket. It exists while the app runs. |
| `~/Library/Application Support/lazyNotch/hooks/lazynotch-hook.sh` | The Claude Code hook script |
| `~/Library/Application Support/lazyNotch/sessions.json` | Sessions, so they return after a restart |
| `~/Library/Application Support/lazyNotch/approvals.jsonl` | Your recent permission decisions |
| `~/Library/Application Support/lazyNotch/planner-notes.md` | Day notes |
| `~/Library/Application Support/lazyNotch/rewrite-actions.json` | Your Rewrite actions |
| `~/Library/Application Support/lazyNotch/Sounds/` | Sounds you added |
| `~/Library/Application Support/lazyNotch/shelf.json` | Where your [Shelf](/lazynotch/docs/extensions/shelf.html) files are, once you keep one |
| `~/Library/Application Support/lazyNotch/shelf.json.damaged` | A Shelf list that could not be read whole, kept aside. Only after that happens |
| `~/Library/Application Support/NotchDeck/CostLedger/` | Cost history for Spend |
| `~/Library/Caches/CostUsage/` | Cost cache and price lists |
| `~/Library/Caches/Notchfly/` | A link to the media helper, for Music |
| `~/.notchdeck/` | The Antigravity relay, only if connected |

`NotchDeck` and `Notchfly` are older names of the app. Settings are in the macOS preferences for `com.lazynotch.app`. lazyNotch's own Keychain entries use the same name.

## Hook events {#events}

| Event | Claude Code | Codex | Devin | What lazyNotch does |
| --- | --- | --- | --- | --- |
| `SessionStart` | Yes | Yes | Yes | Notes the session. It shows with its first prompt or tool call |
| `UserPromptSubmit` | Yes | Yes | Yes | Shows your prompt and marks it working |
| `PreToolUse` | Yes | | Yes | Adds a tool line. A Claude question brings **needs you**. |
| `PostToolUse` | Yes | | Yes | Ends the tool line |
| `PostToolUseFailure` | Yes | | | Ends the tool line. The turn goes on. |
| `PermissionRequest` | Yes | | | Shows a card and waits for your answer |
| `PreCompact` | Yes | | | Marks it compacting |
| `SubagentStart`, `SubagentStop` | Yes | | | Adds and ends a helper |
| `Stop` | Yes | Yes | Yes | Ends the turn |
| `SessionEnd` | Yes | | Yes | Removes the session |

Cursor uses its own event names.

| Cursor event | What lazyNotch does |
| --- | --- |
| `sessionStart` | Notes the session |
| `beforeSubmitPrompt` | Shows your prompt and marks it working |
| `postToolUse`, `postToolUseFailure` | Adds a tool line, after the tool has run |
| `subagentStop` | Nothing to show: Cursor sends no start for a helper here |
| `stop` | Ends the turn, as failed when Cursor reports an error |
| `sessionEnd` | Removes the session |

[Hooks](/lazynotch/docs/concepts/hooks.html) says what each message contains.
