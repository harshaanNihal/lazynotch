# Notchfly

Formerly NotchDeck (renamed 2026-12-10).

A macOS notch companion that reacts to Claude Code and Codex activity in real-time.

https://github.com/user-attachments/assets/e417bd40-cae8-47c0-998a-905166cf3513

## What it does

- Reacts to Claude Code and Codex events in real-time (thinking, working, permission requests, compaction, errors, completions)
- Click to expand and see session time and usage quota
- Tracks daily cost and token usage over the last 30 days, per provider or combined
- Supports multiple concurrent sessions, each with its own glowing creature in the flock
- Sound effects for events with support for importable custom sounds (optional, auto-muted when terminal is focused)
- Available in English, 日本語, 简体中文 / 繁體中文, 한국어, and Tiếng Việt (follows your system language)

## Requirements

- macOS 15.0+ (Sequoia)
- MacBook with notch
- [Claude Code](https://docs.anthropic.com/en/docs/claude-code) and/or [Codex](https://openai.com/codex/) installed

## Install
Notchfly has no signed release yet. Build it from source:

    scripts/build-local.sh --install

### Finish Codex setup

If Codex shows **Needs Approval**, open **Settings → Agent Hooks → Codex**.

<img src="assets/codex-setup.png" alt="Codex hook approval setup in Notchfly" width="400">

Click **Open in Terminal**, enter `/hooks`, and approve the three Notchfly hooks. Then **start a new Codex chat and send a message**.

## How it works

```
Claude Code / Codex --> Hooks (shell scripts) --> Unix Socket --> Event Parser --> State Machine --> Animated Creatures
```

Notchfly registers shell script hooks with Claude Code and Codex on launch. When either agent emits events (tool use, thinking, prompts, permission requests, compaction, session start/end), the hook script sends JSON payloads to a Unix socket. The app parses these events, runs them through a state machine that maps to creature animations (idle, working, sleeping, compacting, waiting).

Each session gets its own creature in the notch. Clicking expands the notch panel to show a live activity feed, session info, and Claude/Codex usage stats.

## Contributing

If you have any bugs, ideas, or would like to contribute through pull requests, please check out [Contributing to Notchfly](CONTRIBUTING.md).

## Support

Notchfly is free and open source. If it's useful to you, you can [sponsor development](https://github.com/sponsors/sk-ruban), which helps cover the Apple Developer account that keeps builds signed and notarized.

## Community Ports

- [notchi-for-windows](https://github.com/AptatoX/notchi-for-windows) by [@AptatoX](https://github.com/AptatoX), a community-made Windows port of Notchi
- [pixel-companion](https://github.com/Emi-Dz/pixel-companion) by [@Emi-Dz](https://github.com/Emi-Dz), a community-made Windows desktop companion inspired by Notchi

## Credits

- Notchfly started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0).
- [Claude Island](https://github.com/farouqaldori/claude-island): design inspiration for the app
- [Readout](https://readout.org): design inspiration for [notchi.app](https://notchi.app)
- [Aseprite](https://www.aseprite.org/): sprite design
- Go gopher designed by Renee French, CC BY 4.0. Pixel gophers by Egon Elbre, CC0.
- Ferris the Rustacean by Karen Rustad Tölva, CC0.
- Claude, Codex and Devin mascots from Notchi by sk-ruban, GPL-3.0.
- Neo Mirai theme inspired by the Impeccable Neo Mirai world.
- Every mascot asset with its source and licence: [notchi/notchi/Mascots/CREDITS.md](notchi/notchi/Mascots/CREDITS.md)

## License

GPL-3.0-only. See [LICENSE](LICENSE).

## Signals from your own scripts

With **Agent tools** on (Settings), any local script can put a short message in the notch through Notchfly's socket (it lives in a folder only your user can read). With it off, signals are refused:

```sh
printf '{"signal":{"title":"Build finished","url":"http://localhost:3000","level":"info"}}' \
  | nc -U "$HOME/Library/Application Support/Notchi/notchi.sock"
```

`title` is required. `url` (http or https only) opens on click. `level` is `info` (default) or `alert`, which shows in amber. Notchfly keeps the latest 4 signals for 30 minutes.
