---
title: "What lazyNotch reads and sends"
description: "Every read and every network destination, when it happens and where the data goes."
---

Every read and every network destination, when it happens and where the data goes.

<dl class="glance">
<div><dt>What it is</dt><dd>Every read and every network destination, with when it happens</dd></div>
<div><dt>Where it lives</dt><dd>Settings › What lazyNotch touches</dd></div>
<div><dt>Defaults</dt><dd>Only your <code>gh</code> CLI is asked, for Git branch and pull request. No update check unless you switch it on.</dd></div>
<div><dt>Needs</dt><dd>Nothing. Keychain, Calendar, Automation, folder, microphone and Accessibility access are asked for only when you use the feature that needs them.</dd></div>
</dl>

## The short version {#summary}

Most of what lazyNotch shows is read on this Mac and stays here. Agent hook events go to a local socket only. A new install, with no setting changed, only asks your `gh` CLI about the branch of any session in a Git repository. Everything else on the network is opt-in or comes from an extension you switch on: **Tell me about new versions** adds `api.github.com`, turning on **Spend** adds `models.dev`, and turning on **Music** can download Spotify artwork while Spotify plays.

:::tip[Privacy]
The lazyNotch app has no analytics and no crash reporting. It makes no update check unless you switch it on. Every host it can contact is listed on this page and on the **What lazyNotch touches** screen.

This website is not the app: it counts visits and a few clicks, such as copying the install command, with PostHog in the EU, without cookies. A browser that asks not to be tracked is not counted.
:::

## What lazyNotch reads {#reads}

| What | When | Where it stays |
| --- | --- | --- |
| Agent hook events | After you click **Connect** in Setup, or switch a provider on | The local socket only. |
| Which apps are using the microphone | **Quiet during calls** is on (default) | Stays on this Mac. A flag per app is read. Nothing is listened to or recorded. |
| Running agent processes, names and folders | **Show agents without hooks** is on (default) | Stays on this Mac. It runs `ps` inside hooks to find the terminal. |
| Transcripts and local databases of connected agents | A connected agent has a session | Stays on this Mac. This is how the panel shows prompts, replies, helpers and context size: Claude Code transcripts, and the local databases of Codex, Devin and T3 Code. Devin’s, `~/.local/share/devin/cli/sessions.db`, is read about once a second while a helper call is in flight. T3 Code’s, `~/.t3/userdata/statev2.sqlite`, is looked up once if lazyNotch missed the start of a delegation. |
| Websites a plugin names | You added that plugin and it is on (none come with lazyNotch) | Only the sites listed when you added it. It can send what you type into it. |
| Antigravity’s transcripts | [Spend](/lazynotch/docs/extensions/spend.html) is on and Antigravity is connected (both default off) | Stays on this Mac. Only the model, the time and the token counts are kept. |
| Session logs of Claude Code, Codex and Devin | [Spend](/lazynotch/docs/extensions/spend.html) is on (default off) | Stays on this Mac. Read to add up tokens and cost. |
| The end of your newest Claude session files | [Dispatch](/lazynotch/docs/extensions/dispatch.html) is on (default off) and its page is open | Stays on this Mac. Read for the title and folder of earlier sessions. |
| Session files of agents without hooks | **Agent activity** is on (default off) | Stays on this Mac. Read for their last prompt and reply. |
| Calendar and Reminders | [Day](/lazynotch/docs/extensions/day.html) is on (default off) | Stays on this Mac. macOS asks for access from the buttons on the Day page. |
| The playing track | [Music](/lazynotch/docs/extensions/music.html) is on (default off) | Stays on this Mac. macOS asks for Automation permission the first time lazyNotch queries a running Music or Spotify app. |
| Screenshot folder (names and thumbnails) | [Screens](/lazynotch/docs/extensions/screens.html) is on (default off) | Stays on this Mac, in memory. macOS asks for folder access if the folder is in Desktop, Documents or Downloads. |
| Clipboard text | [Rewrite](/lazynotch/docs/extensions/rewrite.html) or [Clipboard](/lazynotch/docs/extensions/tools.html#clipboard) is on (default off) | Read into memory on this Mac. It skips password managers. |
| Names of apps and files | [Search](/lazynotch/docs/extensions/tools.html#search) is on (default off) and you type in it | Asked of Spotlight on this Mac. What you type is not kept. |
| A part of the screen | [Quick tools](/lazynotch/docs/extensions/tools.html#quick-tools) is on (default off) and you use **Copy text from the screen** | Read on this Mac. The picture is deleted at once. |
| How busy this Mac is | [System](/lazynotch/docs/extensions/tools.html#system) is on (default off) and the Tools page is open | Stays on this Mac. |
| Mouse drags and the dragged file’s path | [Shelf](/lazynotch/docs/extensions/shelf.html) is on (default off) | Stays on this Mac. For files you keep, their location, name and date are saved. No copy of the file. |
| The microphone | [Voice typing](/lazynotch/docs/extensions/voice.html) is on (default off) and you hold right Option, or right Command with **Talk to agents** on | Turned into text on this Mac. Audio and text are never written to disk or to a log. Typed text goes through the clipboard, which is then restored. |
| Your agent’s terminal | **Talk to agents** is on in Voice typing (default off) and you hold right Command | Your words are typed into that agent’s Herdr, tmux or WezTerm pane, followed by Return, after a countdown or when you press Return. They go to the agent’s provider like anything typed there. A spoken answer to a question goes back through its card instead. If words can’t be sent, they are left on the clipboard. |
| The text of the front window of TextEdit, Notes, Reminders, Calendar or a new Mail message | **Control the Mac** is on in Voice typing (default off) and you hold right Option and right Command | Read through Accessibility when you ask, never from password fields, and sent to Anthropic with your words. lazyNotch then presses buttons and changes text in that window, asking first for anything it can’t take back (a Mail send goes after 4 seconds if you choose **Auto-send**). None of it is written to disk or to a log. |
| iTerm2 | **Talk to agents**, **Type into iTerm2** (default off) and **Terminal tabs** are all on, and you speak to an agent running in iTerm2 | AppleScript types your spoken message into that agent’s tab, then Return, without bringing iTerm2 forward. It never reads the tab’s contents. |
| Your terminal tabs | **Terminal tabs** is on (default) | AppleScript asks iTerm2 and Terminal for the exact tab. These requests never read your terminal, and they type into it only as the **iTerm2** row above says. macOS asks for Automation permission once. |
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
| `api.devin.ai` | You connect **Devin Cloud** with an API key (default off) | Your key, which lazyNotch keeps in your Keychain, and which sessions to list. It gets back their titles, pull requests, messages and spend. |
| Anthropic, through your `claude` CLI | You run a rewrite, or ask about a folder | The text you rewrite, or what Claude reads in that folder to answer. |
| `api.anthropic.com`, Messages | **Control the Mac** is on in Voice typing (default off) and you give it a job | What you asked, and the front window’s title and text, with your own Claude API key, which lazyNotch keeps in your Keychain. Opening or closing an app sends nothing. |
| Apple | You switch Voice typing on or change its language (and at launch, if the model is missing) | A download of the speech model, handled by macOS. No audio or text. |
| Anthropic, through your `claude` CLI | **Tidy with Claude** is on in Voice typing (default off) and you dictate four words or more | The dictated text. |
| The URLs you add | You add them under Local services | Each URL is checked. Only http and https URLs are kept. |
| `raw.githubusercontent.com` | You open **Browse** under Theme, choose **Browse** under Plugins, or use `lazynotch theme` or `lazynotch plugin` to search, add or update | A request for the store’s list and for the files of the theme you add. If you add a theme from a link, its own address is asked instead. |
| `api.telegram.org` | [Phone](/lazynotch/docs/extensions/phone.html) is on and connected (default off) | Messages from your own bot: that an agent needs you, with its folder’s name, or the full request if you choose that. It also fetches what you answer. Telegram can read both. |
| `api.github.com` | **Tell me about new versions** is on (default off, in **Settings › General**) | A request for this project's latest release, at most once a day. It carries no cookies and nothing that identifies you or your Mac beyond what any web request shows. |

:::caution[Warning]
The live quota switches use your subscription logins, and a confirmation card in the app warns before you turn either on. Anthropic restricts third-party use of subscription logins, so use **Claude live quota** at your own risk; **Codex live quota** also carries a use-at-your-own-risk notice. Cost and token totals from local logs work without either.
:::

<details class="more">
<summary>Details: timings and retries</summary>

- Rewrite and Clipboard read the clipboard every second.
- Phone keeps one question open with Telegram, for up to 50 seconds at a time.
- Devin Cloud is asked every 10 to 60 seconds.
- Local services checks each URL every 30 seconds.
- Lyrics: a “no lyrics” answer is remembered, and a failed request is retried the next time the track shows.

</details>

Screens sends nothing over the network. Sending a screenshot to an agent types its file path into a terminal. lazyNotch does not upload the image.

<figure class="not-content">
<svg role="img" viewBox="0 0 320 708" width="320" style="max-width:100%;height:auto;display:block;margin:0 auto" font-family="inherit">
<title>What goes over the network</title>
<rect x="10" y="4" width="300" height="32" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="25" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">lazyNotch on your Mac</text>
<line x1="24" y1="38" x2="24" y2="64" stroke="currentColor" stroke-width="1.5"/>
<path d="M20 63L24 70L28 63Z" fill="currentColor"/>
<text x="36" y="59" font-size="13" text-anchor="start" fill="currentColor">sends only what is below</text>
<rect x="10" y="72" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)"/>
<text x="160.0" y="93" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">GitHub, through gh</text>
<text x="160.0" y="112" font-size="13" text-anchor="middle" fill="currentColor">branch and pull request: on</text>
<rect x="10" y="130" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="151" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">models.dev</text>
<text x="160.0" y="170" font-size="13" text-anchor="middle" fill="currentColor">Spend</text>
<rect x="10" y="188" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="209" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">lrclib.net</text>
<text x="160.0" y="228" font-size="13" text-anchor="middle" fill="currentColor">Show lyrics</text>
<rect x="10" y="246" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="267" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Spotify's image address</text>
<text x="160.0" y="286" font-size="13" text-anchor="middle" fill="currentColor">Music, for artwork</text>
<rect x="10" y="304" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="325" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">api.anthropic.com</text>
<text x="160.0" y="344" font-size="13" text-anchor="middle" fill="currentColor">quota, account name, Control the Mac</text>
<rect x="10" y="362" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="383" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">chatgpt.com</text>
<text x="160.0" y="402" font-size="13" text-anchor="middle" fill="currentColor">Codex live quota</text>
<rect x="10" y="420" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="441" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">api.devin.ai</text>
<text x="160.0" y="460" font-size="13" text-anchor="middle" fill="currentColor">Devin Cloud</text>
<rect x="10" y="478" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="499" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Anthropic, through claude</text>
<text x="160.0" y="518" font-size="13" text-anchor="middle" fill="currentColor">rewrite, or Tidy with Claude</text>
<rect x="10" y="536" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="557" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">URLs you add</text>
<text x="160.0" y="576" font-size="13" text-anchor="middle" fill="currentColor">Local services</text>
<rect x="10" y="594" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="615" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">api.github.com</text>
<text x="160.0" y="634" font-size="13" text-anchor="middle" fill="currentColor">Tell me about new versions</text>
<rect x="10" y="652" width="300" height="50" rx="6" fill="var(--sl-color-gray-6)" stroke="var(--sl-color-gray-3)" stroke-dasharray="4 3"/>
<text x="160.0" y="673" font-size="14" text-anchor="middle" fill="currentColor" font-weight="600">Apple</text>
<text x="160.0" y="692" font-size="13" text-anchor="middle" fill="currentColor">Voice typing speech model</text>
</svg>
<figcaption>Solid: on by default. Dashed: only after you switch it on or use it.</figcaption>
</figure>

The install command is not part of the app: it downloads the app from GitHub when you run it.

## What it writes and runs {#writes}

lazyNotch writes its own folders under `~/Library/Application Support`, `~/Library/Caches` and your home folder: [each path and what it holds](/lazynotch/docs/files-and-events.html#own). Hooks are added to your agents' config files only after you connect them: [which files change](/lazynotch/docs/concepts/hooks.html#added).

lazyNotch can also run Herdr commands, when Herdr is available, to find and control panes.

## The What lazyNotch touches screen {#ledger}

Open **Settings › What lazyNotch touches**. It lists, in order:

- **Adds hooks to**: the config files that hold lazyNotch hooks, or **None**.
- **Reads**: the switches above, with counts such as the number of agents found. Lines for Clipboard, Screenshots, dragged files, Microphone, Front window and Calendar appear only while the extension that reads them is on. So do those for Search, Quick tools and System.
- **Runs**: the commands lazyNotch runs, including how many URLs Local services checks.
- **Writes and network**: the folders it writes and every host lazyNotch sends data to. Beside most hosts, a receipt shows when lazyNotch last reached that host since launch. **Rewrite**, **Git PR** and **Spotify artwork** have no receipt.

## Turn things off or remove them {#control}

Switch the opt-ins off on the same screen, or switch an extension off in **Settings › Extensions**, which stops what it runs. **Remove all hooks** takes lazyNotch's hooks out of your agents' config files. **Uninstall lazyNotch…** removes [everything it added](/lazynotch/docs/update-uninstall.html#remove-all). [What stays](/lazynotch/docs/update-uninstall.html#left) is listed there too.
