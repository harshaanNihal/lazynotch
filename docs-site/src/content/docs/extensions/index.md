---
title: "Extensions overview"
description: "Extensions add features to Fleet. Each is off until you switch it on."
---

Extensions add features to Fleet. Each is off until you switch it on.

<dl class="glance">
<div><dt>What it is</dt><dd>Optional features for Fleet, each with one switch.</dd></div>
<div><dt>Where it lives</dt><dd>Settings › Extensions</dd></div>
<div><dt>Defaults</dt><dd>Everything beyond the core is off on a new install.</dd></div>
<div><dt>Needs</dt><dd>Nothing until you use a feature. Dispatch needs Claude Code. Voice typing needs macOS 26.</dd></div>
</dl>

<figure>
<img loading="lazy" src="/lazynotch/docs/img/settings-extensions.png" width="1160" height="876" alt="The Extensions page in Settings. Day is on, with a picture of what it adds below its name.">
<figcaption>Settings › Extensions. Each feature has a switch and a picture of what it adds. Sample data.</figcaption>
</figure>

## All feature extensions {#all-extensions}

Every feature starts off on a new install.

| Extension | What it does | Default |
| --- | --- | --- |
| [Day](/lazynotch/docs/extensions/day.html) | Calendar, reminders, notes and a focus timer. | Off |
| [Music](/lazynotch/docs/extensions/music.html) | Now playing in the panel and the closed notch. | Off |
| [Screens](/lazynotch/docs/extensions/screens.html) | Your latest screenshots, one tap away. | Off |
| [Rewrite](/lazynotch/docs/extensions/rewrite.html) | Rewrite what you copied, with a shortcut. | Off |
| [Dispatch](/lazynotch/docs/extensions/dispatch.html) | Start an agent from the panel, with or without a terminal. Needs Claude Code. | Off |
| [Spend](/lazynotch/docs/extensions/spend.html) | What your agents cost, by day and by model. | Off |
| [Edge glow](/lazynotch/docs/extensions/edge-glow.html) | A soft glow at the screen edge when an agent needs you. | Off |
| [Agent tools](/lazynotch/docs/extensions/agent-tools.html) | Let agents add reminders and show you a note. | Off |
| [Local services](/lazynotch/docs/extensions/local-services.html) | Lights for the dev servers you run. | Off |
| [Voice typing](/lazynotch/docs/extensions/voice.html) | Hold right Option, speak, and your words are typed at the cursor. Needs macOS 26. | Off |
| [Shelf](/lazynotch/docs/extensions/shelf.html) | Keep files at the notch, to AirDrop or give to an agent. | Off |
| [Phone](/lazynotch/docs/extensions/phone.html) | Hear from your agents in Telegram, and answer them there. | Off |
| [Search](/lazynotch/docs/extensions/tools.html#search) | Find an app or a file and open it. | Off |
| [Controls](/lazynotch/docs/extensions/tools.html#controls) | Volume, sound output, brightness, microphone and keep awake. | Off |
| [Timers](/lazynotch/docs/extensions/tools.html#timers) | Timers and alarms that ring at the notch. | Off |
| [Clipboard](/lazynotch/docs/extensions/tools.html#clipboard) | What you copied, to search and copy again. | Off |
| [System](/lazynotch/docs/extensions/tools.html#system) | Processor, memory, disk, battery and network while you look. | Off |
| [Quick tools](/lazynotch/docs/extensions/tools.html#quick-tools) | Pick a colour, copy text from the screen, change the wallpaper. | Off |

## What an extension is {#what-an-extension-is}

An extension is one feature with one switch. It can add a tab to the panel, a setting, a light in the notch or a background watcher. Each has its own page in this section, and most follow the same outline: what it does, how to turn it on, what you see, how to use it, its settings, permissions, and what stops when it is off.

## Core and extensions {#core-and-extensions}

The core is always there: Fleet, the themes and the mascots. Everything else is an extension. A new install starts with the core only, so every extension is off until you switch it on.

For what an upgrade keeps on, see [Minimal and Everything presets](/lazynotch/docs/install.html#presets).

## Turn one on or off {#turn-one-on-or-off}

1. Open **Settings › Extensions**. The line beside the title says how many are on.
2. Find the extension under **In the panel**, **On the Tools page**, **For your agents** or **Around the notch**. Click its row to see a picture of it.
3. Flip the switch. The change applies at once.

While an extension is on and has its own settings, a gear on its row opens them. Day, Music, Rewrite, Dispatch, Edge glow, Agent tools, Local services, Phone and Voice typing have one. Agent tools keeps its gear while off, for its remove command. Screens, Spend, Shelf and the six tools have none. Rows follow switches you change elsewhere, such as in Setup or Privacy.

**Dispatch** needs Claude Code. Without it, its switch is greyed out and the row reads **Needs Claude Code**.

First-run Setup also offers a few feature switches under **Customize**: see [Setup, choice by choice](/lazynotch/docs/install.html#first-run).

## Presets {#presets}

In first-run Setup, **Minimal** and **Everything** set every switch at once: [Minimal and Everything presets](/lazynotch/docs/install.html#presets).

## When an extension is off {#when-its-off}

An extension that is off costs nothing: [Why it works this way](/lazynotch/docs/concepts/core-and-extensions.html#why). Turning it off stops what it was doing. Turning it back on starts it again.

Your settings and saved data for it are kept. Each extension page lists what stops, under **When it’s off**.

lazyNotch raises permission prompts only when you use the feature, not when you switch it on. Each page names the permission it needs.

## Plugins {#plugins}

A plugin is a small tool from [the store](https://github.com/harshaanNihal/lazynotch-store). It shows a card on the **Tools** tab.

1. In **Settings › Extensions**, under **Plugins**, click **Browse**.
2. Pick one. lazyNotch lists what it may do, such as the website it reads.
3. Add it if you agree.

A plugin runs in a locked process of its own. It cannot read your files or run commands. The same works in Terminal with `lazynotch plugin add`. To make one, see [Build a plugin](/lazynotch/docs/develop/plugin.html).

## Themes and mascots {#themes}

Themes and mascots are not extensions. Both are in **Settings › Appearance › Theme**, always available: see [Themes](/lazynotch/docs/themes.html) and [Mascots](/lazynotch/docs/extensions/mascots.html).

## Related {#related}

- [Themes](/lazynotch/docs/themes.html)
- [Settings reference](/lazynotch/docs/settings.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
- [Build an extension](/lazynotch/docs/develop/extension.html)
