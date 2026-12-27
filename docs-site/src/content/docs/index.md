---
title: "Overview"
description: "lazyNotch sits in your MacBook notch, shows what your coding agents are doing, and tells you when one needs you."
---

lazyNotch sits in your MacBook notch, shows what your coding agents are doing, and tells you when one needs you.

<dl class="glance">
<div><dt>What you get</dt><dd>Fleet, plus the Night and Daylight themes.</dd></div>
<div><dt>Add more</dt><dd>Settings › Extensions, or the Minimal and Everything presets there and in Setup.</dd></div>
<div><dt>Off costs nothing</dt><dd>An extension that is off uses no CPU and no memory. <a href="/lazynotch/docs/concepts/core-and-extensions.html#why">Why</a>.</dd></div>
<div><dt>Needs</dt><dd>macOS 15 or later on Apple silicon. Building it yourself needs macOS 26.6 and Xcode 27.3.</dd></div>
</dl>

## What lazyNotch is {#what-it-is}

lazyNotch watches Claude Code, Codex and Devin through hooks it adds to their config. It can watch [Cursor](/lazynotch/docs/guides/cursor.html) too, once you switch it on. It also lists other agent processes it finds running. Each agent session gets a creature, a small glowing character. With the panel closed, the left side of the notch shows the latest agent’s creature. A creature turns amber when its agent needs you.

Click the notch to open the panel, which shows one creature for each session. You answer Claude Code permission requests there. [What lazyNotch reads and sends](/lazynotch/docs/privacy.html) lists what leaves this Mac.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/fleet.png" width="808" height="880" alt="The open panel on the Fleet tab. The heading reads 1 agent needs you. Three creatures stand in a row, the first marked with an alert, above a now-playing line and three session rows.">
<figcaption>The panel open on Fleet, with one agent that needs you. Sample data.</figcaption>
</figure>

## Who it is for {#who-its-for}

lazyNotch is for developers who run several agent sessions on a Mac with a notch and want to see which one is waiting without opening its terminal.

It also helps when:

- You want to answer a Claude Code permission request from the notch.
- You keep your day in Calendar and Reminders and want it next to your agents, with the [Day](/lazynotch/docs/extensions/day.html) extension.

Do not use it when:

- You need an app that Apple has notarized, or automatic updates. There is neither: [Install options](/lazynotch/docs/install.html#limit) explains. There is no update check unless you switch it on.
- Your Mac runs a macOS older than 15, or has an Intel processor.
- You need live activity from an agent other than Claude Code, Codex, Devin or Cursor. lazyNotch only shows that they run. With Herdr, a terminal tool for agents, it also shows working, needs you or idle.

## Start here {#start-here}

- [5-minute start](/lazynotch/docs/start.html)<br>Install it, connect an agent, see it in the notch.
- [Install options](/lazynotch/docs/install.html)<br>What the install command checks, Setup, building from source.
- [The notch](/lazynotch/docs/notch.html)<br>What the closed notch and the panel show.
- [Extensions overview](/lazynotch/docs/extensions/index.html)<br>Day, Music, Screens, Voice typing, Shelf and the rest, and how to switch them on.
- [Themes](/lazynotch/docs/themes.html)<br>Seventeen looks (Night, Daylight and fifteen from the eleven theme extensions), and how to pick one.
- [Build on lazyNotch](/lazynotch/docs/develop/index.html)<br>How it is put together, and how to add an extension or theme.

## Core and extensions {#core-and-extensions}

The core is Fleet, which shows each session’s activity and takes your answers to permission requests, plus the Night and Daylight themes. Everything else is an extension. [Off costs nothing](/lazynotch/docs/concepts/core-and-extensions.html#why).

A new install starts with the core only, and Setup offers the extensions that add a tab under **Customize**. Pages under Using lazyNotch describe the core, and each extension has its own page.

## Credits and licence {#credits}

lazyNotch is under [GPL-3.0-only](https://github.com/harshaanNihal/lazynotch/blob/planner/LICENSE). It started as a fork of [Notchi](https://github.com/sk-ruban/notchi) by sk-ruban (GPL-3.0).

Licences for what the app bundles are in the repo: [mascots](https://github.com/harshaanNihal/lazynotch/blob/planner/lazynotch/lazynotch/Extensions/Mascots/CREDITS.md), [icons](https://github.com/harshaanNihal/lazynotch/blob/planner/docs/third-party-licenses.md) and [third-party code](https://github.com/harshaanNihal/lazynotch/blob/planner/THIRD_PARTY.md).
