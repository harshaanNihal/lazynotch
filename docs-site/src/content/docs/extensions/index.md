---
title: "Extensions overview"
description: "Extensions add features to Fleet. Each is off until you switch it on."
---

Extensions add features to Fleet. Each is off until you switch it on.

<dl class="glance">
<div><dt>What it is</dt><dd>Optional features for Fleet, each with one switch.</dd></div>
<div><dt>Where it lives</dt><dd>Settings › Extensions</dd></div>
<div><dt>Defaults</dt><dd>Everything beyond the core (Fleet, Night, Daylight) is off on a new install.</dd></div>
<div><dt>Needs</dt><dd>Nothing until you use a feature. Dispatch needs Herdr or tmux. Voice typing needs macOS 26.</dd></div>
</dl>

## All feature extensions {#all-extensions}

Every feature starts off on a new install.

| Extension | What it does | Default |
| --- | --- | --- |
| [Day](/lazynotch/docs/extensions/day.html) | Calendar, reminders, notes and a focus timer. | Off |
| [Music](/lazynotch/docs/extensions/music.html) | Now playing in the panel and the closed notch. | Off |
| [Screens](/lazynotch/docs/extensions/screens.html) | Your latest screenshots, one tap away. | Off |
| [Shelf](/lazynotch/docs/extensions/shelf.html) | Keep files at the notch, to AirDrop or give to an agent. | Off |
| [Rewrite](/lazynotch/docs/extensions/rewrite.html) | Rewrite what you copied, with a shortcut. | Off |
| [Dispatch](/lazynotch/docs/extensions/dispatch.html) | Start an agent in Herdr or tmux from the panel. Needs Herdr or tmux. | Off |
| [Spend](/lazynotch/docs/extensions/spend.html) | What your agents cost, by day and by model. | Off |
| [Local services](/lazynotch/docs/extensions/local-services.html) | Lights for the dev servers you run. | Off |
| [Agent tools](/lazynotch/docs/extensions/agent-tools.html) | Let agents add reminders and show you a note. | Off |
| [Edge glow](/lazynotch/docs/extensions/edge-glow.html) | A soft glow at the screen edge when an agent needs you. | Off |
| [Mascots](/lazynotch/docs/extensions/mascots.html) | Give each agent its own character. | Off |
| [Voice typing](/lazynotch/docs/extensions/voice.html) | Hold right Option, speak, and your words are typed at the cursor. Needs macOS 26. | Off |

## What an extension is {#what-an-extension-is}

An extension is one feature with one switch. It can add a tab to the panel, a setting, a light in the notch or a background watcher. Each has its own page in this section, and they follow the same outline: what it does, how to turn it on, what you see, how to use it, its settings, permissions, and what stops when it is off.

## Core and extensions {#core-and-extensions}

The core is always there: Fleet, and the two themes Night and Daylight. Everything else is an extension. A new install starts with the core only, so every extension is off until you switch it on.

If you upgraded from a build before extensions existed, your features keep the state they had, and every theme extension is switched on once. An extension added in a later version starts off for everyone.

## Turn one on or off {#turn-one-on-or-off}

<figure>
<img loading="lazy" src="/lazynotch/docs/img/settings-extensions.png" alt="The Extensions screen in Settings, with Minimal and Everything actions above the Features list, each row with a switch.">
<figcaption>Settings › Extensions. The Themes list is below Features. Notice the settings link under a switched-on feature. Sample data.</figcaption>
</figure>

1. Open **Settings › Extensions**.
2. Find the extension under **Features** or **Themes**. Each row has an icon, a name, a one-line hint and a switch.
3. Flip the switch. The change applies at once.

While a feature is on and has its own settings, a quiet link such as **Day settings** shows under its row. Day, Music, Rewrite, Mascots, Edge glow, Dispatch, Agent tools and Voice typing have one, and Local services has its own settings screen. Agent tools keeps its link while off, for its remove command. Screens, Spend and Shelf have none. Rows follow switches you change elsewhere, such as in Setup or Privacy.

**Dispatch** needs Herdr or tmux. If neither is installed, its row is greyed out and the hint reads **Needs Herdr or tmux**.

Under **Customize**, first-run Setup offers **Day**, **Music**, **Screens**, **Shelf** and **Rewrite**, and **Dispatch** when Herdr or tmux is installed, all off by default. It offers no theme switches. Everything else is reached from this screen later.

## Presets {#presets}

Two actions at the top of **Settings › Extensions**, and under **Customize** in Setup, set every switch at once.

| Preset | What it does |
| --- | --- |
| Minimal | Switches every feature and every theme extension off. |
| Everything | Switches every feature and every theme extension on, except what this Mac can’t run: Dispatch without Herdr or tmux, and Voice typing below macOS 26. The hint says it also turns on 11 theme extensions, and that it may ask for Music and Desktop folder access. |

A preset flips switches only. It never changes a setting inside an extension, such as **Show lyrics**.

## When an extension is off {#when-its-off}

An extension that is off costs nothing. It starts no timers, watchers or helper processes, holds nothing in memory, makes no requests, and has not asked macOS for any permission. Turning it off stops what it was doing. Turning it back on starts it again.

Your settings and saved data for it are kept. Each extension page lists what stops, under **When it’s off**.

lazyNotch raises permission prompts only when you use the feature, not when you switch it on. Each page names the permission it needs.

## Themes are extensions too {#themes}

Night and Daylight are core. The other 15 themes come as 11 theme extensions under **Themes**, and a dark and light pair is one switch, for example **Velvet &amp; Linen**. A theme extension that is off is missing from the gallery in **Settings › Theme**, which also has a **More themes in Extensions** link.

If you switch off the extension that owns the theme you are using, lazyNotch saves your tweaks as saved themes and moves you to Night, or to Daylight if the theme was light. Switching an unrelated theme extension off leaves your theme alone. Switching it back on brings its saved themes back. [Themes](/lazynotch/docs/themes.html) covers the gallery and how to customise one.

## Related {#related}

- [Themes](/lazynotch/docs/themes.html)
- [Settings reference](/lazynotch/docs/settings.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
- [Build an extension](/lazynotch/docs/develop/extension.html)
