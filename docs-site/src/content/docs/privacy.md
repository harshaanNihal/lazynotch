---
title: "What lazyNotch reads and sends"
description: "Every read and every network destination, when it happens and where the data goes."
---

Every read and every network destination, when it happens and where the data goes.

<dl class="glance">
<div><dt>What it is</dt><dd>Every read and every network destination, with when it happens</dd></div>
<div><dt>Where it lives</dt><dd>Settings › What lazyNotch touches</dd></div>
<div><dt>Defaults</dt><dd>Only your <code>gh</code> CLI is asked, for Git branch and pull request. No update check.</dd></div>
<div><dt>Needs</dt><dd>Nothing. Keychain, Calendar, Automation and folder access are asked for only when you switch a feature on.</dd></div>
</dl>

## The short version {#summary}

Most of what lazyNotch shows is read on this Mac and stays here. Agent hook events go to a local socket only. A new install, with no setting changed, only asks your `gh` CLI about the branch of any session in a Git repository. Everything else on the network is opt-in or comes from an extension you switch on: turning on **Spend** adds `models.dev`, and turning on **Music** can download Spotify artwork while Spotify plays.

:::tip[Privacy]
lazyNotch has no update check. Every host it can contact is listed on this page and on the **What lazyNotch touches** screen.
:::

## What lazyNotch reads {#reads}

| What | When | Where it stays |
| --- | --- | --- |
| Agent hook events | After you click **Connect** in Setup, or switch a provider on | The local socket only. |
| Running agent processes, names and folders | **Show agents without hooks** is on (default) | Stays on this Mac. It runs `ps` inside hooks to find the terminal. |
| Transcripts and local databases of connected agents | A connected agent has a session | Stays on this Mac. This is how the panel shows prompts, replies, helpers and context size: Claude Code transcripts, and the local databases of Codex, Devin and T3 Code. Devin’s, `~/.local/share/devin/cli/sessions.db`, is read about once a second while a helper call is in flight. T3 Code’s, `~/.t3/userdata/statev2.sqlite`, is looked up once if lazyNotch missed the start of a delegation. |
| Session logs of Claude Code, Codex and Devin | [Spend](/lazynotch/docs/extensions/spend.html) is on (default off) | Stays on this Mac. Read to add up tokens and cost. |
| Session files of agents without hooks | **Agent activity** is on (default off) | Stays on this Mac. Read for their last prompt and reply. |
| Calendar and Reminders | [Day](/lazynotch/docs/extensions/day.html) is on (default off) | Stays on this Mac. macOS asks for access from the buttons on the Day page. |
| The playing track | [Music](/lazynotch/docs/extensions/music.html) is on (default off) | Stays on this Mac. macOS asks for Automation permission the first time lazyNotch queries a running Music or Spotify app. |
| Screenshot folder (names and thumbnails) | [Screens](/lazynotch/docs/extensions/screens.html) is on (default off) | Stays on this Mac, in memory. macOS asks for folder access if the folder is in Desktop, Documents or Downloads. |
| Clipboard text | [Rewrite](/lazynotch/docs/extensions/rewrite.html) is on (default off) | Read into memory on this Mac. It skips password managers. |
| Your terminal tabs | **Terminal tabs** is on (default) | AppleScript asks iTerm2 and Terminal for the exact tab. It never reads or types into your terminal. macOS asks for Automation permission once. |
| Listening localhost ports | [Local services](/lazynotch/docs/extensions/local-services.html) is on and you open its settings | Runs `lsof` to suggest services. Stays on this Mac. |
| Claude Code login from the Keychain | **Claude live quota** is on (default off) | Sent to Anthropic, see below. |
| Devin quota from `~/Library/Application Support/Devin/User/globalStorage/state.vscdb` | Always, when the file exists | Stays on this Mac. |
| Codex login from `~/.codex/auth.json` | **Codex live quota** is on (default off on a new install) | Sent to ChatGPT, see below. |

With [Agent tools](/lazynotch/docs/extensions/agent-tools.html) on, any program that runs as your user can read today's agenda and add reminders through those tools.

## What goes over the network {#network}

| Where | When | What is sent |
| --- | --- | --- |
| `models.dev` | Spend is on (default off): when it starts, and again when a session uses a model with no known price | A GET of one fixed address for the model price list. |
| GitHub, through your `gh` CLI | **Show Git branch &amp; PR** is on (default) | Pull request lookups. |
| `lrclib.net` | **Show lyrics** is on (default off, in **Settings › Extensions › Music**) | The song title, artist and album, plus the track length when known. Sent once per song, only for Music and Spotify tracks that have a title and an artist. Browser tracks are never sent. |
| The image address Spotify reports | Spotify plays and lazyNotch asks Spotify directly | Album artwork is downloaded from that address. |
| `api.anthropic.com`, usage and Messages | **Claude live quota** is on (default off) | Your Claude Code login asks the usage endpoint. A fallback sends a one-token request to the Messages API. |
| `api.anthropic.com`, profile | **Show Claude account** is on (default off) | Once per login, to show who is signed in. |
| `chatgpt.com` | **Codex live quota** is on (default off on a new install, on after an upgrade that already had preferences) | Your Codex login asks the ChatGPT usage endpoint. |
| `api.devin.ai` | You connect **Devin Cloud** with an API key (default off) | The key, which lazyNotch keeps in your Keychain, and your Devin Cloud sessions' titles, pull requests, messages and spend. |
| Anthropic, through your `claude` CLI | You run a rewrite | The text you rewrite. |
| The URLs you add | You add them under Local services | Each URL is checked. Only http and https URLs are kept. |

:::caution[Warning]
The live quota switches use your subscription logins. Anthropic restricts third-party use of subscription logins, so use **Claude live quota** at your own risk. Cost and token totals from local logs work without it.
:::

<details class="more">
<summary>Details: timings and retries</summary>

- Rewrite reads the clipboard every second.
- Devin Cloud is asked every 10 to 60 seconds.
- Local services checks each URL every 30 seconds.
- Lyrics: a “no lyrics” answer is remembered, and a failed request is retried the next time the track shows.

</details>

Screens sends nothing over the network. Sending a screenshot to an agent types its file path into a terminal. lazyNotch does not upload the image.

## What it writes and runs {#writes}

Folders it writes in your home folder, and commands it may run.

- `~/Library/Application Support/lazyNotch/`: notes, the approvals log, the socket, Rewrite chips and your custom sounds.
- `~/Library/Application Support/NotchDeck/`: per-provider cost ledgers.
- `~/Library/Caches/CostUsage/`: the cost cache and price snapshots.
- `~/.notchdeck/`: the Antigravity relay and token log, only if you connect Antigravity. Connecting also changes the `statusLine` key of `~/.gemini/antigravity-cli/settings.json`, after a backup.
- `~/Library/Caches/Notchfly/`: a link to the bundled media helper, while Music is on.

NotchDeck and Notchfly are older names of the app, and some folders keep them.

Hooks are added to your agents' config files only after you connect them. These files change:

- Claude Code: `settings.json` and `hooks/lazynotch-hook.sh` in each connected account's folder, such as `~/.claude`, plus the shared script `~/Library/Application Support/lazyNotch/hooks/lazynotch-hook.sh`.
- Codex: `hooks.json`, `config.toml` and `hooks/lazynotch-codex-hook.sh` in `~/.codex`.
- Devin: `config.json` and `hooks/lazynotch-devin-hook.sh` in `~/.config/devin`.

lazyNotch can also run Herdr commands, when Herdr is available, to find and control panes.

## The What lazyNotch touches screen {#ledger}

Open **Settings › What lazyNotch touches**. It lists, in order:

- **Adds hooks to**: the config files that hold lazyNotch hooks, or **None**.
- **Reads**: the switches above, with counts such as the number of agents found. Lines for Clipboard, Screenshots and Calendar appear only while Rewrite, Screens or Day is on.
- **Runs**: the commands lazyNotch runs, including how many URLs Local services checks.
- **Writes and network**: the folders above and every host lazyNotch sends data to. Beside each host, a receipt shows when it last reached that host since launch, so you can see that a host you never use was never contacted.

## Turn things off or remove them {#control}

Switch the opt-ins off on the same screen, or switch an extension off in **Settings › Extensions**, which stops what it runs. **Remove all hooks** takes lazyNotch's hooks out of your agents' config files. **Uninstall lazyNotch…** removes the hooks, lazyNotch's Keychain entries, its folders, caches and preferences, and turns both live quota switches off. See [Install and first run](/lazynotch/docs/install.html#uninstall) for what it does to a shared bundle ID.
