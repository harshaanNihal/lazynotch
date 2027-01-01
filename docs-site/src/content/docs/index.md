---
title: "Overview"
description: "lazyNotch sits in your MacBook notch, shows what your coding agents are doing, and tells you when one needs you."
---

## What lazyNotch is {#what-it-is}

lazyNotch watches Claude Code, Codex and Devin through hooks, small scripts it adds to their config. It can watch [Cursor](/lazynotch/docs/guides/cursor.html) and [OpenCode, Gemini CLI and Copilot CLI](/lazynotch/docs/guides/opencode-gemini-copilot.html) too, once you switch them on. It also lists other agent processes it finds running. Each agent session gets a creature, a small glowing character. With the panel closed, the left side of the notch shows the latest agent’s creature. A creature turns amber when its agent needs you.

Click the notch to open the panel, which shows one creature for each session. You answer permission requests from Claude Code, OpenCode and Copilot CLI there. [What lazyNotch reads and sends](/lazynotch/docs/privacy.html) lists what leaves this Mac.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/fleet.png" width="808" height="880" alt="The open panel on the Fleet tab. The heading reads 1 agent needs you. Three creatures stand in a row, the first marked with an alert, above a now-playing line and three session rows.">
<figcaption>The panel open on Fleet, with one agent that needs you. Sample data.</figcaption>
</figure>

## Who it is for {#who-its-for}

lazyNotch is for developers who run several agent sessions on a Mac with a notch and want to see which one is waiting without opening its terminal.

It also helps when:

- You want to answer a permission request from the notch.
- You keep your day in Calendar and Reminders and want it next to your agents, with the [Day](/lazynotch/docs/extensions/day.html) extension.

Do not use it when:

- You need an app that Apple has notarized, or automatic updates. There is neither: [Install options](/lazynotch/docs/install.html#limit) explains. There is no update check unless you switch it on.
- Your Mac runs a macOS older than 15, or has an Intel processor.
- You need live activity from an agent other than Claude Code, Codex, Devin, Cursor, OpenCode, Gemini CLI or Copilot CLI. lazyNotch only shows that they run. With Herdr, a terminal tool for agents, it also shows working, needs you or idle.

<span id="start-here"></span><span id="core-and-extensions"></span>The core is Fleet, with the Night and Daylight themes. Everything else is an extension, off until you switch it on. [Off costs nothing](/lazynotch/docs/concepts/core-and-extensions.html#why).

## Credits and licence {#credits}

lazyNotch is under [GPL-3.0-only](https://github.com/harshaanNihal/lazynotch/blob/planner/LICENSE). It started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0).

Licences for what the app bundles are in the repo: [mascots](https://github.com/harshaanNihal/lazynotch/blob/planner/lazynotch/lazynotch/Extensions/Mascots/CREDITS.md), [icons](https://github.com/harshaanNihal/lazynotch/blob/planner/docs/third-party-licenses.md) and [third-party code](https://github.com/harshaanNihal/lazynotch/blob/planner/THIRD_PARTY.md).
