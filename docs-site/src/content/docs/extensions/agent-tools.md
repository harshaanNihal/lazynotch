---
title: "Agent tools"
description: "Agent tools lets your scripts post clickable signal pills to Fleet and exposes MCP tools for Claude Code."
---

Agent tools lets your scripts post clickable signal pills to Fleet and exposes MCP tools for Claude Code.

<dl class="glance">
<div><dt>What it is</dt><dd>Unix socket signal pills on Fleet plus an MCP server for Claude Code.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Agent tools</dd></div>
<div><dt>Defaults</dt><dd>Off</dd></div>
<div><dt>Needs</dt><dd>Calendar and Reminders via <a href="/lazynotch/docs/extensions/day.html">Day</a> (for <code>today</code> and <code>add_task</code>)</dd></div>
</dl>

## What it does {#what-it-does}

Agent tools lets local scripts send notification pills into **Fleet** over lazyNotch’s Unix socket, and gives Claude Code MCP tools to post pills, add reminders, and read today’s agenda, Focus state, and fleet status.

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Agent tools**.
2. <span class="tag">Optional</span> Click **Agent tools settings** and copy the **Add** command to connect a Claude Code account via MCP.

<details class="more">
<summary>Details: install defaults and socket startup</summary>

Agent tools is off on a new install and stays off after upgrades from pre-extension builds. Its Extensions hint reads “Let agents add reminders and show you a note.” Turning it on starts no extra background daemon because lazyNotch’s local socket server is already listening for agent hooks.

</details>

## What you see {#what-you-see}

Active signals appear as a scrollable row of pills on **Fleet** showing a status dot (or link icon if `url` is set) in alive lime (`info`) or fault red (`alert`), the title, and a dismiss (`×`) button. Hovering shows `detail` (or `title`).

In **Agent tools settings**, a warning notes: “Lets agents add reminders and read today’s agenda. Any program running as you can use this.” Below it, each lazyNotch-enabled Claude account not marked **Never touch** lists **Add** and **Remove** commands with **Copy** buttons.

<details class="more">
<summary>Details: pill specs and App Translocation note</summary>

Status dots are 6 pt (amber stays reserved for agents that need you). Pills remain until dismissed or until a newer signal pushes out ones older than 30 minutes. **Copy** switches to **Copied** for 1.5 seconds. If lazyNotch runs from a macOS App Translocation path, settings shows “Move lazyNotch to Applications first” instead of commands.

</details>

## How to use it {#how-to-use-it}

### Send a signal from your own script

While **Agent tools** is on, any program running as your user can send JSON to lazyNotch’s Unix socket. Click a pill with a URL to open it, or click `×` to dismiss it.

```sh title="Terminal"
printf '{"signal":{"title":"Build finished","url":"http://localhost:3000"}}' \
  | nc -U "$HOME/Library/Application Support/lazyNotch/lazynotch.sock"
```

- `title` (required): string, truncated at 80 characters.
- `detail` (optional): string, truncated at 200 characters (shown on hover).
- `url` (optional): `http` or `https` URL (other schemes are dropped).
- `level` (optional): `"info"` (default, lime dot) or `"alert"` (fault red dot).

### Ask or notify with the command {#command}

The `lazynotch` command does the same without the JSON. It can also ask you a question and wait. **Agent tools** has to be on.

```sh title="Terminal"
lazynotch notify "Build finished" --url http://localhost:3000
lazynotch ask "Ship it?" && ./deploy.sh
```

| Command | Options | What it does |
| --- | --- | --- |
| `lazynotch notify "<title>"` | `--detail`, `--url`, `--alert` | Shows a pill, as a signal does |
| `lazynotch ask "<question>"` | `--yes`, `--no` (your own labels), `--wait <seconds>` | Asks on Fleet and prints `yes` or `no` |

`ask` ends with 0 for yes, 1 for no and 2 when there was no answer. So `&&` runs the next command only after a yes.

### Connect Claude Code (MCP)

Run the **Add** command shown in **Settings › Extensions › Agent tools settings** for each Claude account you want connected:

```sh title="Terminal"
# Default ~/.claude account
env -u CLAUDE_CONFIG_DIR claude mcp add --scope user notchdeck -- '<executablePath>' --mcp

# Custom profile
CLAUDE_CONFIG_DIR='<dir>' claude mcp add --scope user notchdeck -- '<executablePath>' --mcp
```

### MCP tools

| Tool | Inputs | Returns &amp; rules |
| --- | --- | --- |
| `notify` | `title` (req, ≤80 chars), `detail` (≤200 chars), `url` (`http`/`https`), `level` (`"info"`/`"alert"`) | Posts a signal pill and plays the alert sound, unless sounds are muted, a terminal is in front with **Quiet while a terminal is in front** on, or Focus holds sounds. Returns `{"ok": true, "title": ..., "level": ..., "url"?: ...}`. Shares one limit of 10 signals a minute with the socket. |
| `add_task` | `title` (req non-empty, ≤200 chars) | Adds a reminder with natural-language date parsing via [Day](/lazynotch/docs/extensions/day.html). Returns `{"ok": true, "title": ..., "due"?: ..., "hasTime"?: ...}`. Requires Day on and Reminders access. Max 10 calls per 60s. |
| `today` | None | Reloads Day’s planner and returns `{"summary": "<events and due/overdue task count>"}`. Requires Day on. |
| `focus_status` | None | Returns `{"inFocus": Bool, "minutesLeft": Int \| null}`. Requires Day on. |
| `fleet_status` | None | Returns `{"agents": [{"project", "provider", "state", "minutesWaiting"}]}` (`state`: `"needs-you"`, `"working"`, `"idle"`, `"sleeping"`; `project` is basename only). Works even when Day is off. |

### Error messages

| Message | When it occurs |
| --- | --- |
| `Agent tools are disabled in lazyNotch Settings > Extensions` | An MCP tool call or direct socket signal arrives while Agent tools is off. |
| `Day is off. Turn on Day in lazyNotch Extensions` | `add_task`, `today`, or `focus_status` is called while Day is off. |
| `Rate limit exceeded for notify (max 10 per minute)` / `Rate limit exceeded for add_task (max 10 per minute)` | More than 10 signals arrive within 60 seconds, from the socket and `notify` together, or more than 10 `add_task` calls. |
| `Could not add task (check Reminders access in System Settings)` | `add_task` fails to save to Apple Reminders. |
| `lazyNotch isn't running, or didn't answer in time` | The `--mcp` bridge cannot reach the socket or gets no reply within 5 seconds. |

<details class="more">
<summary>Details: socket fallback, retention, and MCP protocol</summary>

- **Socket &amp; retention:** If the primary socket path exceeds the system limit, lazyNotch uses `~/.lazynotch/lazynotch.sock`. Past 10 signals a minute, a direct socket signal is dropped silently with no reply and no sound, while `notify` returns the rate-limit error. lazyNotch keeps at most 4 signals, drops any signal older than 30 minutes when the next arrives, and plays the alert sound unless sounds are muted, set to **None**, held by Focus, or a terminal is in front with **Quiet while a terminal is in front** on.
- **MCP bridge:** Launching the lazyNotch binary with `--mcp` runs a JSON-RPC 2.0 bridge over stdin/stdout (supporting protocol versions `2024-11-05`, `2025-03-26`, and `2025-06-18`, defaulting to `2025-06-18`) and forwards calls over the socket with a 5-second timeout.
- **Tool filtering:** `today` includes up to 3 upcoming non-all-day events today. `fleet_status` uses `"scratch"` for T3 scratch folders, excludes **Never touch** Claude accounts, omits hookless agents when **Show agents without hooks** is off, and never exposes prompts, commands, or full paths.

</details>

## Settings {#settings}

Open **Settings › Extensions › Agent tools settings** to copy the Claude Code MCP commands. With Agent tools off, the link stays and the screen shows only the **Remove** command.

| Setting | Default | What it does |
| --- | --- | --- |
| Agent tools | Off | Allows local scripts and the MCP bridge to send signals and call lazyNotch’s tools over the Unix socket. |

## Permissions and network {#permissions}

Agent tools makes no network requests; `add_task` and `today` rely on [Day](/lazynotch/docs/extensions/day.html)’s Reminders and Calendar access. <span class="perm">Requires permission (via Day): Calendar, Reminders</span>

:::tip[Privacy]
The socket folder is mode `0700` and the socket is mode `0600`, owned by your user. While **Agent tools** is on, any program running as your user can send signals, add reminders, and read today’s agenda, focus status, and project-level fleet status.
:::

## When it’s off {#when-its-off}

- MCP calls and direct socket signals are rejected at once with `Agent tools are disabled in lazyNotch Settings > Extensions`.
- Signal pills are hidden on **Fleet**.
- Claude Code’s `notchdeck` config entry stays until you run the **Remove** command (`claude mcp remove --scope user notchdeck` with your account’s prefix) from **Agent tools settings**, which stays open while Agent tools is off. lazyNotch never edits Claude’s config.

## Related {#related}

- [Day](/lazynotch/docs/extensions/day.html), which powers `add_task`, `today`, and `focus_status`
- [Fleet and agents](/lazynotch/docs/fleet.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
- [Install options](/lazynotch/docs/install.html)
