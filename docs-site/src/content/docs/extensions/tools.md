---
title: "Tools"
description: "Six small tools for your Mac share one page: search, controls, timers, clipboard, system and quick tools."
---

Six small tools for your Mac share one page: search, controls, timers, clipboard, system and quick tools.

<dl class="glance">
<div><dt>What it is</dt><dd>A Tools tab with a card for each tool that is on.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › On the Tools page. Each tool has its own switch.</dd></div>
<div><dt>Defaults</dt><dd>All off. The tab is there once one of them is on.</dd></div>
<div><dt>Needs</dt><dd>Screen Recording, only to copy text from the screen. No network.</dd></div>
</dl>

<figure>
<img loading="lazy" src="/lazynotch/docs/img/tools.png" width="1160" height="876" alt="The Tools tab with a search box on top and cards for Controls, Timers, Clipboard and Quick tools below it.">
<figcaption>The Tools tab with every tool on. Scroll down for the rest. Sample data.</figcaption>
</figure>

## Turn a tool on {#turn-it-on}

1. Open **Settings › Extensions**.
2. Under **On the Tools page**, switch on the tools you want.
3. Open the panel. A **Tools** tab is there, also with <span class="keys"><kbd>Ctrl</kbd>+<kbd>7</kbd></span>.

At the **Expanded** and **Large** sizes the cards stand in two columns. Plugins you add show their cards here too.

## Search {#search}

Type part of a name. Apps come first, up to four. Files follow from the third letter on, up to six. The first letters work too: `vsc` finds Visual Studio Code.

- <kbd>Up</kbd> and <kbd>Down</kbd> choose, <kbd>Return</kbd> opens.
- Files come from Spotlight and from your home folder only. The Library, hidden folders and the insides of apps are left out.

## Controls {#controls}

| Control | What it does |
| --- | --- |
| Volume | Sets the volume of the current output. The speaker mutes it. |
| Output | Chooses where sound plays. |
| Brightness | Sets the brightness of the built-in screen. The row is hidden when macOS gives lazyNotch no way to set it. |
| Microphone | Mutes the current microphone for every app. |
| Keep awake | Keeps the Mac and its screen awake for 30 minutes, 1 hour, 3 hours, or until you turn it off. |

**Keep awake** ends when you turn Controls off or quit lazyNotch. Closing the lid still puts the Mac to sleep.

## Timers {#timers}

Type a length or a time, then a name if you like, and press <kbd>Return</kbd>.

| You type | What you get |
| --- | --- |
| `10 tea` | A timer of 10 minutes, called tea |
| `1h 20m bread` | A timer of 1 hour and 20 minutes |
| `7:30 call`, `7pm call` or `at 7 call` | An alarm at that time, today or tomorrow |

When one ends, its name shows beside the notch with three chimes. During [quiet](/lazynotch/docs/guides/quiet-setup.html#calls) the chimes stay off. It stays on the card until you remove it, so a missed one is still there.

A timer lasts at most 24 hours. It cannot wake a sleeping Mac: it rings when the Mac wakes. One that ended while lazyNotch was closed rings when lazyNotch opens, up to a day late.

## Clipboard {#clipboard}

The card lists the text you copied, newest first. Type to search, and click a line to copy it again.

- It keeps the last 100 pieces of text, in memory only. They are gone when lazyNotch quits.
- Text that a password manager marks as secret is never kept. A password copied from somewhere else, such as a web page, looks like any other text.
- Pictures, files and text over 1 MB are left out.
- **Clear** forgets everything. Right-click a line to forget that one.

[Rewrite](/lazynotch/docs/extensions/rewrite.html) uses the newest nine.

## System {#system}

The card shows the processor, memory, disk, battery and network. It measures only while you look at it.

**Memory** is what apps use and macOS cannot free at once, close to what Activity Monitor calls Memory Used.

## Quick tools {#quick-tools}

- **Pick a colour** takes a colour from anywhere on the screen and copies it, such as `#7ac74f`. The last six stay on the card.
- **Copy text from the screen** lets you drag over a part of the screen, reads the words in it and copies them. It happens on this Mac, and the picture is deleted at once. macOS asks for Screen Recording the first time.
- **Wallpaper** shows the pictures in a folder. Click one to set it on every screen. **Folder…** chooses another folder. **Undo** brings the last wallpaper back; after one of macOS’s moving wallpapers it brings back a still picture.
- **Colour my theme from the wallpaper** changes the ground, the cards and the busy colour of the theme in use. **Undo the theme’s colours** takes that back.

## When a tool is off {#when-its-off}

It stops and its card goes. Turning **Timers** off removes your timers, and the switch warns you while one is set. Turning **Clipboard** off forgets what you copied, unless Rewrite is on, which keeps nine. The **Tools** tab goes with the last tool or plugin.

## Related {#related}

- [Extensions overview](/lazynotch/docs/extensions/index.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
