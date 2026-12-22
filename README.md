<h1 align="center">lazyNotch</h1>

<p align="center">lazyNotch sits in your MacBook notch, shows what your coding agents are doing, and tells you when one needs you.</p>

<p align="center"><a href="#install">Install</a> • <a href="#what-is-in-the-panel">Panel</a> • <a href="#which-agents-it-sees">Agents</a> • <a href="#how-it-works">How it works</a> • <a href="#what-lazynotch-reads-and-sends">Privacy</a> • <a href="#development">Development</a> • <a href="https://harshaannihal.github.io/lazynotch/docs/index.html">Full docs</a></p>

lazyNotch watches Claude Code, Codex and Devin through hooks it adds to their config, and it lists other agent processes it finds running. Each agent session gets a creature, a small glowing character. With the panel closed, the left side of the notch shows the latest agent's creature, and the panel shows one for each session. A creature turns amber when its agent needs you. Click the notch to open the panel. A new install starts with **Fleet** and the Night and Daylight themes; Setup offers **Minimal** or **Everything**, and you switch single extensions such as **Day**, **Music**, **Screens**, **Rewrite** and **Dispatch** on or off in Settings, then **Extensions**. Most of what lazyNotch shows is read on this Mac, and the exceptions are listed in [What lazyNotch reads and sends](#what-lazynotch-reads-and-sends). There is no download and no self-update, so you build it from source.

<p align="center">
  <img src="assets/theme-gallery.png" width="560" alt="Theme gallery cards for Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet, Linen, Phosphor, Constellation, Sticker, Volt Brutal, Volt Paper, Swiss Signal, Swiss Carbon, Prism and Quartz. Each card shows a black notch strip with three creatures, working, needs you with an alert mark, and resting, above a sample session named Refactor auth flow and the pack's backdrop.">
  <br>
  <sub>Theme gallery cards, drawn offscreen by <code>scripts/theme-previews.sh</code>
  with sample data. Not a screen capture.</sub>
</p>

## Use it when, and when not to

Use it in these cases:

- You run several agent sessions and want to see which one is waiting for you without opening its terminal.
- You want to answer a Claude Code permission request from the notch.
- You keep your day in Calendar and Reminders and want it next to your agents.

Do not use it in these cases:

- You want a signed download or automatic updates.
- Your Mac runs a macOS older than 15.
- You need live activity from an agent other than Claude Code, Codex or Devin. Other agents show as present, or by pane state through Herdr.

## Install

There is no signed or notarized lazyNotch release, and the app does not update itself. To get a newer version, pull the repository and run the script again.

You need:

- macOS 26.6 or later to build it, because Xcode 27.3 needs that. The built app runs on macOS 15 or later.
- Xcode 27.3 or later, and git. Xcode 26.3 cannot compile it. The script reads the commit count from git, so a ZIP download does not build.
- At least one of Claude Code, Codex or Devin.
- Optional: Herdr or tmux, only for **Dispatch**.

A notch is not required. On a screen without one, lazyNotch draws a notch-shaped band, or a pill if you choose **Pill** under **On screens without a notch** in Settings, then **Appearance**.

```sh
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh --install   # build a Release app into build/, log to build.log,
                                   # replace /Applications/lazyNotch.app, then launch it
```

Without `--install`, the script only builds. With `--install`, it launches the app with your `CLAUDE_CONFIG_DIR` when that variable is set. When the variable is not set, the app finds your Claude folder itself.

The script signs with a self-signed certificate named "Notchfly Local Dev" when your login keychain has one. Without it, the script signs ad hoc, and macOS asks for the Calendar, Reminders and Keychain permissions again after each rebuild.

### First run

1. Setup opens on a new install. It lists Claude Code, Codex and Devin when it finds their config folders. Choose the agents to watch and the extensions to switch on. **Show changes** previews the edit to an agent's config. A Claude profile marked **Never touch** gets no hooks.
2. Click **Connect**. lazyNotch adds its hooks when you click, and not before. If Setup finds no agent, the button reads **Continue**, and you can connect later in Settings, then **Providers**.
3. If you connected Codex, run `/hooks` in Codex and approve `lazynotch-codex-hook.sh` under **SessionStart**, **UserPromptSubmit** and **Stop**. Codex ignores them until you do.
4. Under **Check the connection**, click **Send a test**. When the event reaches the app, the step shows a line that starts with "Event received". The test runs one hook, Claude Code's or Devin's. Codex cannot be tested this way, and its creature wakes on its first real event.
5. Start an agent session and send a prompt. A creature for that session appears in the notch.

lazyNotch has no Dock icon. Click the notch to open the panel, or open lazyNotch again from Spotlight.

## What is in the panel

The core is **Fleet** (each session's activity; you answer Claude Code permission requests here) and two themes, **Night** and **Daylight**. Everything else is an extension you switch on.

Pin the panel to keep it open, then use **Float panel** in its header to detach it from the notch and drag it anywhere, across displays. **Dock panel** puts it back.

| Extension | What it adds |
|---|---|
| **Day** | A Day tab: today's Calendar events (read only), Reminders you can add and complete, a focus timer, and notes. |
| **Music** | A Music tab and now playing in the closed notch, for any app that reports to macOS Now Playing. If that source is silent, lazyNotch asks Music and Spotify directly. Hovering over the music opens a compact player instead of the full panel. Turn on **Show lyrics** in its settings for synced lyrics from Music and Spotify. |
| **Screens** | A Screens tab with recent screenshots. Click one to copy it. Drag one onto a creature to type its path into that agent's prompt, for an agent in a terminal lazyNotch can type into or in a Herdr pane, and not while that agent needs you. |
| **Rewrite** | Rewrites text you copied, with `claude -p` on the Haiku model. |
| **Dispatch** | Starts Claude on a task in a new Herdr tab or tmux window. It shares a tab with Rewrite. Needs Herdr or tmux. |
| **Spend** | What your agents cost, by day and by model, from their local session files. |
| **Mascots** | A character for each agent in place of the theme's creature. |
| **Edge glow** | A soft glow at the screen edge when an agent needs you. |
| **Agent tools** | Lets agents add reminders and show you a note, over MCP and signals. |
| **Local services** | Lights for the dev servers you run. |

The interface follows your system language, and it ships in English, Japanese, Korean, Vietnamese, and Simplified and Traditional Chinese.

## Extensions and themes

Extensions and extra themes are add-ons that ship inside the app ([Extensions overview](https://harshaannihal.github.io/lazynotch/docs/extensions/index.html)). There is nothing to download: you add one by switching it on, and you remove it by switching it off. An extension that is off starts nothing, holds no data in memory and makes no requests.

**Add one to your lazyNotch.** Open Settings, then **Extensions**. Under **Features** and **Themes**, switch on what you want. An extension with its own settings shows a link such as **Day settings ›** while it is on. Setup on a new install offers the ones that add a tab: Day, Music, Screens, Rewrite and Dispatch (Dispatch only when Herdr or tmux is installed).

**Themes.** Night and Daylight are always there. Fifteen more come as eleven theme extensions, and a dark and light pair ships as one: Minimal Mono, Neo Mirai, Lab, Fern, Velvet and Linen, Phosphor, Constellation, Sticker, Volt Brutal and Volt Paper, Swiss Signal and Swiss Carbon, and Prism and Quartz. A theme you switch on appears in Settings, then **Appearance**, then **Theme**, which also has **Match system appearance**, and **Save as theme** once you customise a pack. If you switch off the theme you are using, lazyNotch moves to Night (or Daylight for a light theme) and keeps your customisation as a saved theme, which comes back when you switch it on again.

**After an update.** A new install starts with Fleet, Night and Daylight only. An install from before 0.26 keeps every feature it had on and gets every theme switched on. A theme or extension added in a later version starts off, and you switch it on in Settings, then **Extensions**.

### Write a new extension or theme

Contributions are welcome. Extensions and themes are compiled into the app, so a new one is a code change and a rebuild, in this repo. Open an issue before you build an extension; a theme can go straight to a pull request. [Contribute](https://harshaannihal.github.io/lazynotch/docs/develop/contribute.html) has the steps.

A **feature extension** lives in its own folder, `lazynotch/lazynotch/Extensions/<Name>/`. `scripts/new-extension.sh <id> "<Name>" "<Summary>" <sf-symbol>` writes the starting files and does steps 1, 2 and 4. The parts are:

1. Add a case to `ExtensionID` in [`Extensions/Host/ExtensionID.swift`](lazynotch/lazynotch/Extensions/Host/ExtensionID.swift) with its on/off key (`extension.<id>`).
2. Add a `FeatureExtension` to `Extensions.all` in [`Extensions/Host/Extensions.swift`](lazynotch/lazynotch/Extensions/Host/Extensions.swift): name, one-line summary, SF Symbol, and optionally its panel tab (`page`), its settings screen, an availability check with a `requirement` line, and `activate` and `deactivate`. The list order is the order on the Extensions screen.
3. Keep it free when off. Create its services lazily, start them in `activate`, and stop them in `deactivate`, touching only what was already created.
4. If it has settings, add its view to [`ExtensionSettingsView`](lazynotch/lazynotch/Extensions/Host/ExtensionSettingsView.swift).
5. Translate its name and summary in `Localizable.xcstrings`, then run `scripts/test.sh all`. `ExtensionBoundaryTests` checks that core code does not reach into extension folders beyond the allowlist in `lazynotch/Tests/ExtensionBoundaryAllowlist.txt`.

A **theme** starts with `scripts/new-theme.sh <id> "<Display Name>" <dark|light>`, which writes the pack into `lazynotch/lazynotch/Extensions/Themes/` and registers it. The script also adds its `ThemeExtension` in [`Extensions/Host/ThemeExtension.swift`](lazynotch/lazynotch/Extensions/Host/ThemeExtension.swift); merge both halves of a twin pair into one entry. [lazynotch/lazynotch/Theme/Packs/README.md](lazynotch/lazynotch/Theme/Packs/README.md) has the full checklist, and [DESIGN.md](DESIGN.md) holds the theme rules.

## Which agents it sees

| Level | Agents | How | What you get |
|---|---|---|---|
| Hooks | Claude Code, Codex, Devin | lazyNotch adds a hook to the agent's config. | Live activity. Only Claude Code sends permission requests you can answer from the notch. |
| No hooks | Processes named claude, codex, gemini, opencode, aider, cursor-agent, amp, goose or qwen | Reads the process list, names and folders only. On by default, under **Show agents without hooks**. | Presence. With **Agent activity** on, also the last prompt and reply, for Claude only. |
| Herdr | Any agent Herdr reports in a pane | Runs `herdr agent list`, only when Herdr is installed. | The pane's state: working, needs you or idle. |

A session's helpers (subagents) show as rows in that session's feed, not as sessions of their own. Claude Code reports them through its hooks. For Codex, lazyNotch follows each helper's own session file in the same `~/.codex/sessions` folder. For Devin, while a helper call is in flight, it reads Devin's local database `~/.local/share/devin/cli/sessions.db` about once a second, which it also reads for Devin's usage and cost.

In T3 Code, a chat's delegates run as Claude sessions of their own. lazyNotch shows each delegate as a row in the feed of the chat that started it. A delegate that needs you also gets its own creature. The chat's finish is announced only once it hands back its final result. If lazyNotch missed the start of a delegation, it looks the delegate up once in T3 Code's local database `~/.t3/userdata/statev2.sqlite`.

Devin sessions that run on Devin's servers show too, once you paste a Devin API key under Settings › Providers › Devin Cloud. lazyNotch then asks Devin's API every 10 seconds while one works, every 30 while they only wait on you, and every minute otherwise. A cloud session's creature carries a "cloud" caption, its feed shows the last prompt and Devin's replies, and its child sessions show as helpers. Clicking it opens the session in Devin's Mac app. What each cloud session spends beyond your plan, as Devin reports it, is added to the Devin cost history by day and agent mode. Cloud sessions are not saved across relaunches; the next poll brings back the live ones.

Antigravity has no hooks. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on its link, which Settings, then **Providers**, shows when the folder `~/.gemini/antigravity-cli` exists. Turning the link on copies `settings.json` to a backup, changes the `statusLine` command in `~/.gemini/antigravity-cli/settings.json`, and writes a relay script to `~/.notchdeck/`. Turning it off restores the old value.

## How it works

An agent runs its hook on each event. The hook script passes the event to a Unix socket that the app owns.

```mermaid
flowchart TD
  agent["Claude Code, Codex, Devin"] --> hook["Hook script, /usr/bin/python3"]
  hook --> sock["Socket: Application Support/lazyNotch/lazynotch.sock"]
  sock --> server["SocketServer"]
  server --> norm["ProviderIntegration.normalize"]
  norm --> machine["LazyNotchStateMachine"]
  machine --> store["SessionStore"]
  store --> roster["AgentRoster"]
  herdr["herdr agent list"] --> roster
  scan["Process scan"] --> roster
  roster --> ui["Creatures and panel"]
```

- The hook script exits without output when the socket is missing or not owned by you, so an agent never waits on lazyNotch while the app is closed.
- For a Claude Code permission request in an interactive session, the hook waits up to 290 seconds while you answer in the notch. After 285 seconds the card stays on screen to read, and you answer in the terminal.
- Herdr panes and scanned processes join the same roster, and a session with hooks hides its own pane and process.

## Send a signal from your own script

lazyNotch accepts signals only while **Agent tools** is on, under Settings, then **Extensions**. The setting is off after a new install. While it is on, any program that runs as your user can send signals and call the tools below.

```sh
printf '{"signal":{"title":"Build finished","url":"http://localhost:3000"}}' \
  | nc -U "$HOME/Library/Application Support/lazyNotch/lazynotch.sock"
```

- `title` is required, and lazyNotch cuts it at 80 characters.
- `detail` is optional, and lazyNotch cuts it at 200 characters.
- `url` must be http or https. It opens when you click the signal.
- `level` is `info` (the default) or `alert`. An alert takes the fault colour, which is red. Amber stays reserved for an agent that needs you.

lazyNotch keeps at most 4 signals, drops one that is older than 30 minutes when the next arrives, and plays the alert sound for each unless sounds are muted, the sound is set to None, a terminal is in front with **Quiet while a terminal is in front** on, or a Focus session holds sounds. It accepts 10 signals a minute, from the socket and the `notify` tool together. Past that, a socket signal is dropped silently and `notify` reports an error. The socket's folder is mode `0700` and the socket is mode `0600`.

The same setting lets Claude Code call lazyNotch's tools: `notify`, `add_task`, `today`, `focus_status` and `fleet_status`. Settings, then **Extensions**, then **Agent tools settings**, shows the `claude mcp add` and remove commands, and stays open while Agent tools is off.

## What lazyNotch reads and sends

| What | When | Where it goes |
|---|---|---|
| Agent hook events | After **Connect** | The local socket only |
| Calendar and Reminders | **Day** on, which is off after a new install | Stays on this Mac. With **Agent tools** on, any program that runs as your user can read today's agenda and add reminders. |
| The playing track | **Music** on, which is off after a new install | Stays on this Mac. When lazyNotch asks Spotify directly, it downloads the artwork from the image address Spotify reports. |
| Song title, artist and album | **Show lyrics** on, which is off by default (Settings › Extensions › Music) | `lrclib.net`, once per song, only for Music and Spotify |
| Running agent processes, names and folders | **Show agents without hooks** on, which is the default | Stays on this Mac |
| Transcripts and local databases of connected agents | While a connected agent has a session | Stays on this Mac. The panel's prompts, replies and context size come from here. |
| Session logs of Claude Code, Codex and Devin | **Spend** on, which is off after a new install | Stays on this Mac |
| Session files of agents without hooks | **Agent activity** on, which is off by default | Stays on this Mac |
| Clipboard text | **Rewrite** on | Read every second into memory on this Mac |
| Text you rewrite | When you run a rewrite | Anthropic, through your own `claude` CLI |
| Screenshot folder | **Screens** on | Stays on this Mac |
| Claude Code login from the Keychain | **Claude live quota** on, which is off by default | `api.anthropic.com`. A fallback sends a one-token request to its Messages API. |
| Claude account name | **Show Claude account** on, which is off by default | `api.anthropic.com` |
| Codex login from `~/.codex/auth.json` | **Codex live quota** on, which is off after a new install | `chatgpt.com` |
| Model price list | **Spend** on, which is off after a new install: when it starts, and again when a session uses a model with no known price | `models.dev`, a GET of one fixed address |
| Pull request status | **Show Git branch & PR** on, which is the default | GitHub, through your `gh` CLI |
| Devin API key from the Keychain, and your Devin Cloud sessions' titles, pull requests, messages and spend | Once you connect **Devin Cloud** in Settings › Providers, which is off by default | `api.devin.ai`, every 10 to 60 seconds |
| URLs you add under Local services | Once you add them | Those URLs |

A new install with no setting changed only asks `gh` about the branch of any session in a Git repository. Turning on **Spend** adds `models.dev`, and turning on **Music** can download Spotify artwork while Spotify plays.

Settings, then **What lazyNotch touches**, lists what lazyNotch reads and the hosts it contacts. Beside each host it shows the time of the last contact since launch. It also has **Uninstall lazyNotch…**. That button removes the lazyNotch hooks, its Keychain entries, its Application Support folders, caches and preferences.

## Development

```sh
scripts/build-local.sh   # build into build/
scripts/test.sh          # run the focused suites, the default preset
scripts/test.sh all      # run every suite
```

The full guide is in [the docs](https://harshaannihal.github.io/lazynotch/docs/index.html): how lazyNotch is put together, [build an extension](https://harshaannihal.github.io/lazynotch/docs/develop/extension.html) and [build a theme](https://harshaannihal.github.io/lazynotch/docs/develop/theme.html). [CONTRIBUTING.md](CONTRIBUTING.md) covers code style and pull requests. Report bugs and ideas in [the issue tracker](https://github.com/harshaanNihal/lazynotch/issues).

The app had other names during development, so older ones remain in a few places: the MCP server is named `notchdeck`, the cost ledgers sit in a `NotchDeck` folder, and the signing certificate says Notchfly.

## Credits

- lazyNotch started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0).
- [Claude Island](https://github.com/farouqaldori/claude-island): design inspiration for the app.
- [Aseprite](https://www.aseprite.org/): sprite design.
- Go gopher designed by Renee French, CC BY 4.0. Pixel gophers by Egon Elbre, CC0.
- Ferris the Rustacean by Karen Rustad Tölva, CC0.
- Claude, Codex and Devin mascots from Notchi by sk-ruban, GPL-3.0.
- Neo Mirai theme inspired by the Impeccable Neo Mirai world.
- Every mascot asset with its source and licence: [lazynotch/lazynotch/Extensions/Mascots/CREDITS.md](lazynotch/lazynotch/Extensions/Mascots/CREDITS.md).
- Music uses the BSD 3-Clause mediaremote-adapter. See [THIRD_PARTY.md](THIRD_PARTY.md).
- Icon licences: [docs/third-party-licenses.md](docs/third-party-licenses.md). The bundled Azeret Mono and Chakra Petch fonts are under the SIL Open Font License.

## License

GPL-3.0-only. See [LICENSE](LICENSE).
