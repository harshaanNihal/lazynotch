<h1 align="center">Notchfly</h1>

<p align="center">Notchfly sits in your MacBook notch, shows what your coding agents are doing, and tells you when one needs you.</p>

<p align="center"><a href="#install">Install</a> • <a href="#what-is-in-the-panel">Panel</a> • <a href="#which-agents-it-sees">Agents</a> • <a href="#how-it-works">How it works</a> • <a href="#what-notchfly-reads-and-sends">Privacy</a> • <a href="#development">Development</a></p>

Notchfly watches Claude Code, Codex and Devin through hooks it adds to their config, and it lists other agent processes it finds running. Each agent session is a creature, a small glowing character that the closed notch shows. A creature that needs you takes the needs-you colour, which is amber in the default Night theme. Click the notch to open the panel, which has tabs for **Fleet**, **Day**, **Music**, **Screens** and **Rewrite**. Most of what it shows is read on this Mac, and the exceptions are listed in [What Notchfly reads and sends](#what-notchfly-reads-and-sends). There is no download and no self-update, so you build it from source.

<!-- theme-merge: re-render and update the alt text -->
<p align="center">
  <img src="assets/theme-gallery.png" width="560" alt="Theme gallery cards for Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet and Linen. Each card shows a black notch strip with three creatures, working, needs you with an alert mark, and resting, above a sample session named Refactor auth flow.">
  <br>
  <sub>Theme gallery cards, drawn offscreen by <code>scripts/theme-previews.sh</code>
  with sample data. Not a screen capture.</sub>
</p>

## Use it when, and when not to

- Use it when you run several agent sessions and want to see which one is waiting for you without opening its terminal.
- Use it when you want to answer a Claude Code permission request from the notch.
- Use it when you keep your day in Calendar and Reminders and want it next to your agents.
- Do not use it when you want a signed download or automatic updates.
- Do not use it when you want to keep upstream Notchi installed. The two share a bundle ID.
- Do not use it when your Mac runs a macOS older than 15.
- Do not use it when you need live activity from an agent other than Claude Code, Codex or Devin. Other agents show as present, or by pane state through Herdr.

## Install

There is no signed or notarized Notchfly release, and the app does not update itself. To get a newer version, pull the repository and run the script again.

You need:

- macOS 15 or later.
- Xcode, and git. The project was created with Xcode 26.0. The script reads the commit count from git, so a ZIP download does not build.
- At least one of Claude Code, Codex or Devin.
- Optional: Herdr or tmux, only for **Dispatch**.

A notch is not required. On a screen without one, Notchfly draws a notch-shaped band, or a pill if you choose **Pill** under **On screens without a notch** in Settings, then Appearance.

> [!WARNING]
> `--install` deletes `/Applications/Notchi.app` and `/Applications/NotchDeck.app`. Notchfly uses the same bundle ID (`com.ruban.notchi`) and the same Application Support folder as upstream Notchi, so you cannot keep the two side by side.

```sh
git clone https://github.com/harshaanNihal/notchfly.git
cd notchfly
scripts/build-local.sh --install   # build a Release app into build/, log to build.log,
                                   # replace /Applications/Notchfly.app, then launch it
```

Without `--install`, the script only builds. It launches the app with your `CLAUDE_CONFIG_DIR` when that variable is set, and otherwise lets the app find your Claude folder itself.

The script signs with a certificate named "Notchfly Local Dev" when your login keychain has one. Without it, the script signs ad hoc, and macOS asks for the Calendar, Reminders and Keychain permissions again after each rebuild.

### First run

1. Setup opens on a new install. It lists each agent it finds on this Mac. Choose the agents to watch and the sections to show. **Show changes** previews the edit to an agent's config. A Claude profile marked **Never touch** gets no hooks.
2. Click **Connect**. Notchfly adds its hooks only after this step. If Setup finds no agent, the button reads **Continue**, and you can connect later in Settings, then Providers.
3. If you connected Codex, run `/hooks` in Codex and approve the Notchfly hooks. Codex ignores them until you do.
4. Under **Check the connection**, click **Send a test**. When the event reaches the app, the step shows "Event received". The test covers Claude Code and Devin. A Codex creature wakes on its first real event.
5. Start an agent session and send a prompt. A creature for that session appears in the notch.

Notchfly has no Dock icon. Click the notch to open the panel, or open Notchfly again from Spotlight.

## What is in the panel

| Section | What it shows | After a new install |
|---|---|---|
| **Fleet** | Each session's activity. Claude Code permission requests can be answered here. | On |
| **Day** | Today's Calendar events (read only), Reminders you can add and complete, a focus timer, and notes. | On |
| **Music** | The track playing in Music or Spotify, with playback controls. | On |
| **Screens** | Recent screenshots. Click one to copy it, or drag it onto an agent's creature to type its path into that agent's prompt. | Off |
| **Rewrite** | Rewrites text you copied, with `claude -p` on the Haiku model. | Off |
| **Dispatch** | Starts Claude on a task in a new Herdr tab or tmux window. It shares the Rewrite tab's place. | Off |

Setup lets you change all of these, and Settings, then Sections, changes them later. Cost and token figures come from the agents' local session files, for ranges from 7 days to all time.

<!-- theme-merge: update this sentence -->
Settings, then Appearance, then Theme picks the look. The same screens have **Match system appearance** and **Save as theme**. [DESIGN.md](DESIGN.md) holds the theme rules. The interface follows your system language, and it ships in English, Japanese, Korean, Vietnamese, and Simplified and Traditional Chinese.

## Which agents it sees

| Level | Agents | How | What you get |
|---|---|---|---|
| Hooks | Claude Code, Codex, Devin | Notchfly adds a hook to the agent's config. | Live activity. Only Claude Code sends permission requests you can answer from the notch. |
| No hooks | Processes named claude, codex, gemini, opencode, aider, cursor-agent, amp, goose or qwen | Reads the process list, names and folders only. On by default, under **Show agents without hooks**. | Presence. With **Agent activity** on, also the last prompt and reply, for Claude only. |
| Herdr | Any agent Herdr reports in a pane | Runs `herdr agent list`, only when Herdr is installed. | The pane's state: working, needs you or idle. |

Antigravity has no hooks, and Notchfly installs nothing for it. An Antigravity agent appears when Herdr reports it. Its usage numbers appear only after you turn on its link in Settings, then Providers, which lists Antigravity when the Antigravity CLI is found. The link changes one key, `statusLine`, in `~/.gemini/antigravity-cli/settings.json` after a backup, and turning it off restores the old value.

## How it works

An agent runs its hook on each event. The hook script passes the event to a Unix socket that the app owns.

```mermaid
flowchart LR
  agent["Claude Code, Codex, Devin"] --> hook["Hook script, /usr/bin/python3"]
  hook --> sock["Socket: Application Support/Notchi/notchi.sock"]
  sock --> server["SocketServer"]
  server --> norm["ProviderIntegration.normalize"]
  norm --> machine["NotchiStateMachine"]
  machine --> store["SessionStore"]
  store --> roster["AgentRoster"]
  herdr["herdr agent list"] --> roster
  scan["Process scan"] --> roster
  roster --> ui["Creatures and panel"]
```

- The hook script exits without output when the socket is missing or not owned by you, so an agent never waits on Notchfly while the app is closed.
- For a Claude Code permission request, the hook waits while you answer in the notch.
- Herdr panes and scanned processes join the same roster, and a session with hooks hides its own pane and process.

## Send a signal from your own script

Signals are accepted only with **Agent tools** on, under Settings, then What Notchfly touches. It is off after a new install. With it off, the socket refuses signals.

```sh
printf '{"signal":{"title":"Build finished","url":"http://localhost:3000"}}' \
  | nc -U "$HOME/Library/Application Support/Notchi/notchi.sock"
```

- `title` is required, and Notchfly cuts it at 80 characters.
- `detail` is optional, and Notchfly cuts it at 200 characters.
- `url` must be http or https. It opens when you click the signal.
- `level` is `info` (the default) or `alert`. An alert takes the fault colour, which is red. Amber stays reserved for an agent that needs you.

Notchfly keeps the latest 4 signals for 30 minutes and plays the alert sound for each. The socket's folder is mode `0700` and the socket is mode `0600`.

The same setting lets Claude Code call Notchfly's tools: `notify`, `add_task`, `today`, `focus_status` and `fleet_status`. Settings, then Providers, then Account shows the `claude mcp add` command that connects them.

## What Notchfly reads and sends

| What | When | Where it goes |
|---|---|---|
| Agent hook events | After **Connect** | The local socket only |
| Calendar and Reminders | **Day** on, which is the default | Stays on this Mac |
| The playing track | **Music** on, which is the default | Stays on this Mac, except Spotify artwork, which downloads from the image address Spotify reports |
| Running agent processes, names and folders | **Show agents without hooks** on, which is the default | Stays on this Mac |
| Agent session files | **Agent activity** on, which is off by default | Stays on this Mac |
| Clipboard text | **Rewrite** on | Anthropic, through your own `claude` CLI |
| Screenshot folder | **Screens** on | Stays on this Mac |
| Claude Code login from the Keychain | **Live Claude quota** on | `api.anthropic.com`. A fallback sends a one-token request to its Messages API. |
| Codex login from `~/.codex/auth.json` | Codex live quota on, which is off after a new install | `chatgpt.com` |
| Model price list | At launch, for cost figures | `models.dev`, a plain request |
| Pull request status | **Show Git branch & PR** on, which is the default | GitHub, through your `gh` CLI |
| URLs you add under Local services | Once you add them | Those URLs |

A new install with no setting changed contacts `models.dev` at launch, asks `gh` about the branch of any session in a Git repository, and downloads Spotify artwork while Spotify plays.

Settings, then What Notchfly touches, lists each read and each host, with the time of the last contact. It also has **Uninstall Notchfly…**. That button removes the Notchfly hooks, its Keychain entries, its Application Support folders, caches and preferences. Because Notchfly shares its bundle ID with upstream Notchi, it removes upstream Notchi's settings too.

## Development

```sh
scripts/build-local.sh   # build into build/
scripts/test.sh          # run the tests
```

[CONTRIBUTING.md](CONTRIBUTING.md) covers code style and pull requests. Report bugs and ideas in [the issue tracker](https://github.com/harshaanNihal/notchfly/issues).

Notchfly was called NotchDeck and began as a fork of Notchi, so some names are older than the app. The socket folder and the bundle ID `com.ruban.notchi` say Notchi, the MCP server is named `notchdeck`, and the source lives in `notchi/`.

## Credits

- Notchfly started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0).
- [Claude Island](https://github.com/farouqaldori/claude-island): design inspiration for the app.
- [Aseprite](https://www.aseprite.org/): sprite design.
- Go gopher designed by Renee French, CC BY 4.0. Pixel gophers by Egon Elbre, CC0.
- Ferris the Rustacean by Karen Rustad Tölva, CC0.
- Claude, Codex and Devin mascots from Notchi by sk-ruban, GPL-3.0.
- Neo Mirai theme inspired by the Impeccable Neo Mirai world.
- Every mascot asset with its source and licence: [notchi/notchi/Mascots/CREDITS.md](notchi/notchi/Mascots/CREDITS.md).
- Music uses the BSD 3-Clause mediaremote-adapter. See [THIRD_PARTY.md](THIRD_PARTY.md).
- Icon licences: [docs/third-party-licenses.md](docs/third-party-licenses.md). The bundled Azeret Mono and Chakra Petch fonts are under the SIL Open Font License.

## License

GPL-3.0-only. See [LICENSE](LICENSE).
