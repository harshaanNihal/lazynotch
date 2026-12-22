<h1 align="center">lazyNotch</h1>

<p align="center">See what your coding agents are doing in your MacBook notch, and know when one needs you.</p>

<p align="center"><a href="https://harshaannihal.github.io/lazynotch/">Website</a> • <a href="https://harshaannihal.github.io/lazynotch/docs/index.html">Docs</a> • <a href="#install">Install</a> • <a href="#extensions-and-themes">Extensions</a> • <a href="#privacy">Privacy</a> • <a href="#build-your-own">Contribute</a></p>

<p align="center">
  <img src="assets/demo.gif" width="480" alt="The closed notch while agents work. One turns amber, the panel opens on three agents, and then on one agent's request to run a command.">
  <br>
  <sub>Recorded from the app with sample data.</sub>
</p>

lazyNotch watches Claude Code, Codex and Devin. Each session gets a small creature, and it turns amber when that agent needs you. Click the notch to see every session and answer Claude Code's permission requests without going to the terminal.

It is free and open source. There is no download, so you build it yourself with one script.

## What it looks like

| Every agent at a glance | Answer from the notch | Your day beside them |
|---|---|---|
| <img src="site/docs/img/fleet.png" alt="The Fleet tab. One of three agents needs you."> | <img src="site/docs/img/permission.png" alt="An agent asks to run a database command, with Yes and No."> | <img src="site/docs/img/day.png" alt="The Day tab with today's events and reminders."> |

Sample data, with several extensions switched on. A new install shows only the Fleet tab.

## Install

You need:

- macOS 26.6 or later and Xcode 27.3 or later to build it. The built app runs on macOS 15 or later.
- Claude Code, Codex or Devin.

A notch is not required. On other screens, lazyNotch draws a small black bar at the top centre.

```sh
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh --install
```

This builds the app, puts it in `/Applications` and opens it. Then:

1. Setup opens. Choose your agents, click **Show changes** to see the exact edits to their config files, then click **Connect**. Nothing is edited before that, and **Settings › What lazyNotch touches** can remove it all again.
2. For Codex, run `/hooks` in Codex and approve the lazyNotch hook under all three events. Codex ignores it until you do.
3. Click **Send a test** to check the Claude Code or Devin hook. With only Codex connected, there is no test step.
4. Send a prompt in any agent. Its creature appears in the notch.

There is no Dock icon: click the notch to open the panel.

To update, run `git pull` and the script again. macOS then asks for permissions such as Calendar again, unless you [sign your builds](https://harshaannihal.github.io/lazynotch/docs/install.html#signing). [Install and first run](https://harshaannihal.github.io/lazynotch/docs/install.html) has the details, and [Troubleshooting](https://harshaannihal.github.io/lazynotch/docs/troubleshooting.html) helps when something is off.

## Extensions and themes

A new install starts with the Fleet tab, which shows your agents, and two themes. Switch on anything else in **Settings › Extensions**. An extension that is off does no work.

| Extension | What it adds |
|---|---|
| [Day](https://harshaannihal.github.io/lazynotch/docs/extensions/day.html) | Calendar, reminders, a focus timer and notes |
| [Music](https://harshaannihal.github.io/lazynotch/docs/extensions/music.html) | What is playing, with controls and lyrics |
| [Screens](https://harshaannihal.github.io/lazynotch/docs/extensions/screens.html) | Recent screenshots to copy or hand to an agent |
| [Rewrite](https://harshaannihal.github.io/lazynotch/docs/extensions/rewrite.html) | Rewrites the text you copied, through your Claude CLI |
| [Dispatch](https://harshaannihal.github.io/lazynotch/docs/extensions/dispatch.html) | Starts Claude on a task in tmux or Herdr, a terminal for agents |
| [Spend](https://harshaannihal.github.io/lazynotch/docs/extensions/spend.html) | What your agents cost, by day and by model |
| [Mascots](https://harshaannihal.github.io/lazynotch/docs/extensions/mascots.html) | A character for each agent |
| [Edge glow](https://harshaannihal.github.io/lazynotch/docs/extensions/edge-glow.html) | A soft glow when an agent needs you |
| [Local services](https://harshaannihal.github.io/lazynotch/docs/extensions/local-services.html) | Status lights for your dev servers |
| [Agent tools](https://harshaannihal.github.io/lazynotch/docs/extensions/agent-tools.html) | Lets scripts and agents show a status in Fleet or add a reminder |

There are 17 [themes](https://harshaannihal.github.io/lazynotch/docs/themes.html), dark and light:

<p align="center"><img src="assets/theme-gallery.png" width="830" alt="Cards for the 17 themes, each with its own creatures, colours and type."></p>

## Privacy

Most of what lazyNotch shows is read on your Mac and stays there. It has no account, no analytics and no update check. A new install contacts only GitHub, through your own `gh` CLI, to show the pull request of a session's branch. Everything else that uses the network is off until you switch it on. [What lazyNotch reads and sends](https://harshaannihal.github.io/lazynotch/docs/privacy.html) lists what it reads and every host it contacts.

## Build your own

Extensions and themes live in this repo, and pull requests are welcome. A script writes the starting files:

```sh
scripts/new-extension.sh <id> "<Name>" "<Summary>" <sf-symbol>
scripts/new-theme.sh <id> "<Display Name>" <dark|light>
```

Then follow [Build an extension](https://harshaannihal.github.io/lazynotch/docs/develop/extension.html) or [Build a theme](https://harshaannihal.github.io/lazynotch/docs/develop/theme.html). [CONTRIBUTING.md](CONTRIBUTING.md) covers tests and pull requests, and [How lazyNotch is put together](https://harshaannihal.github.io/lazynotch/docs/develop/index.html) explains the code. Bugs and ideas go in [the issue tracker](https://github.com/harshaanNihal/lazynotch/issues).

## Credits

lazyNotch started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban, with design inspiration from [Claude Island](https://github.com/farouqaldori/claude-island). Go gopher designed by Renee French, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Pixel gophers by Egon Elbre, CC0. Ferris the Rustacean by Karen Rustad Tölva, CC0. Claude, Codex and Devin mascots from Notchi by sk-ruban, GPL-3.0. More sources and licences: [mascots](lazynotch/lazynotch/Extensions/Mascots/CREDITS.md), [icons](docs/third-party-licenses.md) and [third-party code](THIRD_PARTY.md).

## License

[GPL-3.0-only](LICENSE)
