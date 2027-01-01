<h1 align="center">lazyNotch</h1>

<p align="center">See what your coding agents are doing in your MacBook notch, and know when one needs you.</p>

<p align="center"><a href="https://harshaannihal.github.io/lazynotch/">Website</a> • <a href="https://harshaannihal.github.io/lazynotch/docs/index.html">Docs</a> • <a href="#install">Install</a> • <a href="#extensions-and-themes">Extensions</a> • <a href="#privacy">Privacy</a> • <a href="#build-your-own">Contribute</a></p>

<p align="center">
  <img src="assets/demo.gif" width="480" alt="The closed notch while agents work. One turns amber, the panel opens on three agents, and then on one agent's request to run a command.">
  <br>
  <sub>Recorded from the app with sample data.</sub>
</p>

lazyNotch watches Claude Code, Codex and Devin, and Cursor, OpenCode, Gemini CLI and Copilot CLI once you connect them. Each session gets a small creature, and it turns amber when that agent needs you. During calls, names and sounds are held back. Click the notch to see every session and answer the permission requests of Claude Code, OpenCode and Copilot CLI without going to the terminal.

It is free and open source.

## What it looks like

| Every agent at a glance | Answer from the notch | Your day beside them |
|---|---|---|
| <img src="docs-site/public/img/fleet.png" alt="The Fleet tab. One of three agents asks a question."> | <img src="docs-site/public/img/permission.png" alt="An agent asks to run a database command, with Yes and No."> | <img src="docs-site/public/img/day.png" alt="The Day tab with today's events and tasks."> |

Sample data, with several extensions switched on. A new install shows only the Fleet tab.

## Install

```sh
curl -fsSL https://harshaannihal.github.io/lazynotch/install.sh | bash
```

You need macOS 15 or later, Apple silicon, Apple's Command Line Tools (`xcode-select --install`, a small free download) and Claude Code, Codex or Devin. Apple has not checked the app, and a zip downloaded in a browser is blocked by macOS. You can [read the script first](https://harshaannihal.github.io/lazynotch/docs/install.html#read-script). The [5-minute start](https://harshaannihal.github.io/lazynotch/docs/start.html) walks you through it.

To [build from source](https://harshaannihal.github.io/lazynotch/docs/install.html#build) instead, you need macOS 26.6 and Xcode 27.3: clone the repo and run `scripts/build-local.sh --install`.

A notch is not required. On other screens, lazyNotch draws a small black bar at the top centre.

lazyNotch opens. There is no Dock icon: click the notch to open the panel. Then:

1. Setup opens with a switch for each agent and the files it will change. **Customize** has **Show changes**, the exact edits. Click **Connect**. Nothing is edited before that, and **Settings › What lazyNotch touches** can remove it all again.
2. For Codex, run `/hooks` in Codex and approve the lazyNotch hook under all three events. Codex ignores it until you do.
3. The connection is then tested by itself (**Send again** if it fails). Codex and OpenCode cannot be tested this way. **Check my setup**, also under **Settings › Providers**, shows what still needs you.
4. Send a prompt in any agent. Its creature appears in the notch.

To update, run the same command again. To uninstall, use **Settings › What lazyNotch touches** before you move the app to the Trash. [Install options](https://harshaannihal.github.io/lazynotch/docs/install.html) has the details, and [Troubleshooting](https://harshaannihal.github.io/lazynotch/docs/troubleshooting.html) helps when something is off.

## Extensions and themes

A new install starts with the Fleet tab, which shows your agents, and six themes to pick from or mix in **Settings › Appearance › Theme**. **Browse** there has more. Switch on anything else in **Settings › Extensions**. An extension that is off does no work.

| Extension | What it adds |
|---|---|
| [Day](https://harshaannihal.github.io/lazynotch/docs/extensions/day.html) | Calendar, reminders, a focus timer and notes |
| [Music](https://harshaannihal.github.io/lazynotch/docs/extensions/music.html) | What is playing, with controls and lyrics |
| [Screens](https://harshaannihal.github.io/lazynotch/docs/extensions/screens.html) | Recent screenshots to copy or hand to an agent |
| [Shelf](https://harshaannihal.github.io/lazynotch/docs/extensions/shelf.html) | Drop a file on the notch to keep it, AirDrop it or give it to an agent |
| [Rewrite](https://harshaannihal.github.io/lazynotch/docs/extensions/rewrite.html) | Rewrites the text you copied, through your Claude CLI |
| [Dispatch](https://harshaannihal.github.io/lazynotch/docs/extensions/dispatch.html) | Starts Claude on a task in tmux, in Herdr (a terminal for agents) or with no terminal |
| [Spend](https://harshaannihal.github.io/lazynotch/docs/extensions/spend.html) | What your agents cost, by day and by model |
| [Voice typing](https://harshaannihal.github.io/lazynotch/docs/extensions/voice.html) | Hold right Option, speak, and the words are typed at the cursor; or talk to your agents and answer their questions with right Command (macOS 26) |
| [Phone](https://harshaannihal.github.io/lazynotch/docs/extensions/phone.html) | Tells you in Telegram that an agent needs you, and takes your answer there |
| [Tools](https://harshaannihal.github.io/lazynotch/docs/extensions/tools.html) | Six switches for one page: search, controls, timers, clipboard, system and quick tools |
| [Edge glow](https://harshaannihal.github.io/lazynotch/docs/extensions/edge-glow.html) | A soft glow when an agent needs you |
| [Local services](https://harshaannihal.github.io/lazynotch/docs/extensions/local-services.html) | Status lights for your dev servers |
| [Agent tools](https://harshaannihal.github.io/lazynotch/docs/extensions/agent-tools.html) | Lets scripts and agents show a status in Fleet or add a reminder |

There are 20 [themes](https://harshaannihal.github.io/lazynotch/docs/themes.html), dark and light. Six come with lazyNotch, and the rest are in [the store](https://github.com/harshaanNihal/lazynotch-store):

<p align="center"><img src="assets/theme-gallery.png" width="830" alt="Cards for 17 of the themes, each with its own creatures, colours and type."></p>

## Privacy

Most of what lazyNotch shows is read on your Mac and stays there. It has no account, no analytics, and no update check unless you switch it on. A new install contacts only GitHub, through your own `gh` CLI, to show the pull request of a session's branch. Everything else that uses the network is off until you switch it on. [What lazyNotch reads and sends](https://harshaannihal.github.io/lazynotch/docs/privacy.html) lists what it reads and every host it contacts.

## Build your own

An extension lives in this repo, and a script writes its starting files. A theme is one JSON file for the [store](https://github.com/harshaanNihal/lazynotch-store). Pull requests are welcome in both:

```sh
scripts/new-extension.sh <id> "<Name>" "<Summary>" <sf-symbol>
lazynotch theme new <id>
```

Then follow [Build an extension](https://harshaannihal.github.io/lazynotch/docs/develop/extension.html) or [Build a theme](https://harshaannihal.github.io/lazynotch/docs/develop/theme.html). [CONTRIBUTING.md](CONTRIBUTING.md) covers tests and pull requests, and [How lazyNotch is put together](https://harshaannihal.github.io/lazynotch/docs/develop/index.html) explains the code. Bugs and ideas go in [the issue tracker](https://github.com/harshaanNihal/lazynotch/issues).

## Credits

lazyNotch started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban. The Omarchy and Clawdius themes are inspired by [omarchy-agent-notch](https://github.com/GNSB/omarchy-agent-notch) and [omarchy-clawdius](https://github.com/cybercivizen/omarchy-clawdius), and are not affiliated with them. Licences for the bundled [mascots](lazynotch/lazynotch/Extensions/Mascots/CREDITS.md), [icons](docs/third-party-licenses.md) and [third-party code](THIRD_PARTY.md) are in the repo.

## Donate

lazyNotch is free. If it helps you, you can [donate through GitHub Sponsors](https://github.com/sponsors/harshaanNihal).

## License

[GPL-3.0-only](LICENSE)
