---
title: "Screens"
description: "Screens lists your latest screenshots so you can copy one, drag it out, or hand it to an agent."
---

Screens lists your latest screenshots so you can copy one, drag it out, or hand it to an agent.

<dl class="glance">
<div><dt>What it is</dt><dd>A Screens tab with your latest screenshots to copy, drag out or send to an agent.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Screens</dd></div>
<div><dt>Defaults</dt><dd>Off, with no settings of its own. List view, newest 12.</dd></div>
<div><dt>Needs</dt><dd>Files &amp; Folders permission if screenshots save to Desktop, Documents or Downloads. No network.</dd></div>
</dl>

## What it does {#what-it-does}

Screens lists your latest screenshots in the panel so you can copy one, drag it into an app, or hand it to an agent without opening Finder.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/screens.png" width="1160" height="853" alt="The Screens tab: the newest screenshot large, with its file name and Copy, and a card with five earlier ones and their times.">
<figcaption>The Screens tab. Notice Copy under the newest one, and the earlier ones beside it. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions**.
2. Switch on **Screens**. Its hint reads “Your latest screenshots, one tap away.”
3. Open the panel. A **Screens** tab is there. With [Shelf](/lazynotch/docs/extensions/shelf.html#together) on too, it is **Screenshots** on the **Shelf** tab.

Screens is off on a new install, and it stays off for upgraders. First-run Setup offers it as **Screens · screenshots**. Screens has no settings screen.

## What you see {#what-you-see}

The tab lists your most recent screenshots, newest first, at most 12, grouped by day with a kicker for earlier days. The headline reads “N screen(s) today”, or **No screens today** or **No screens yet**, or names a folder problem (**Can’t read your screenshots**, **Screenshot folder not found**).

A **Grid** / **List** switch appears when there are screenshots. List is the default. A list row has a thumbnail, the time and age (`now`, `5m`, `2h`, `3d`), the file name, and **Send to agent** (when there is an agent to send to) and **Copy** actions.

A small lime dot beside the **Screens** tab (VoiceOver says “new”) means screenshots arrived while the page was closed. Opening the page clears it. A line reading “Click to copy · drag onto an agent or into a terminal” explains the gestures, and it hides after your first copy or drag.

<details class="more">
<summary>Details: layout sizes</summary>

The grid has 3 columns. A list thumbnail is 164 pt, and the file name takes two lines, truncated in the middle.

</details>

### What it watches

lazyNotch reads the screenshot folder you set in macOS, or your Desktop when none is set. It runs a live Spotlight query for items marked as screen captures in that folder, so only files Spotlight marks as screenshots appear, and other images in the folder do not. Thumbnails come from Quick Look.

The folder is read when Screens is turned on or at launch, and again each time you open the Screens page. If you change the macOS screenshot location, open the page to watch the new folder. Screenshots you hid are shown again then.

### Empty and error states

| Message | What it means |
| --- | --- |
| Take one with ⇧⌘4 and it shows up here. Then drag it onto an agent on the Fleet tab, or into a terminal, to hand it over. | The folder has no screenshots. |
| The screenshot folder &lt;name&gt; doesn’t exist. Pick another folder in the Screenshot app’s Options, or create this one. | The folder is missing. |
| lazyNotch can’t read the screenshot folder &lt;name&gt;. Allow access in System Settings › Privacy &amp; Security › Files &amp; Folders. | macOS blocked access. Use **Open System Settings**. |
| File not found | The file is no longer on disk. |
| Couldn’t copy | The clipboard write failed. |

## How to use it {#how-to-use-it}

- **Copy.** Click a screenshot. The file goes to the clipboard, so you can paste it into Finder or any app that accepts files. **Copied** flashes over it.
- **Drag out.** Drag a screenshot from the panel into a terminal or any app that accepts files.
- **Hand to an agent.** Drag it, or any file, onto a creature on the **Fleet** tab, or choose **Send to agent** from the row or the right-click menu. lazyNotch types the screenshot’s file path into that agent’s prompt and presses <kbd>Return</kbd>. The panel says **Sent to &lt;name&gt;** or **Couldn’t send**. The creature’s name well lights while a drop would land, and the creature hops once when the terminal took the path (not under Reduce Motion or the Still motion style). If another tab is open, dragging a file over the Fleet tab opens Fleet so you can drop it.
- **Right-click** a screenshot for **Send to agent**, **Copy path**, **Show in Finder** and **Hide from Screens**.
- **Hide.** **Hide from Screens** hides a screenshot for this session only. It is not deleted, and it returns after Screens is switched off and on or after a relaunch. **Undo** shows for 4 seconds.

Hand-off works only for agents in Herdr, tmux or WezTerm panes. iTerm2, Terminal, Kitty and app-only terminals cannot receive it. A creature whose terminal is shared with another session cannot be targeted, and an agent that needs you is never a target.

### Keys and Quick Look

| Key | What it does |
| --- | --- |
| <kbd>Tab</kbd> | Moves to a screenshot. |
| <kbd>Return</kbd> | Copies the focused screenshot. |
| <kbd>Space</kbd> | Opens Quick Look on the focused screenshot. With the pointer over a screenshot, it opens Quick Look without needing focus. In Quick Look, it closes. |
| <kbd>Delete</kbd> | Hides the focused screenshot. |
| <kbd>Left</kbd> / <kbd>Right</kbd> | In Quick Look, steps to the previous or next screenshot. They act only while the panel owns the keyboard. |
| <kbd>Esc</kbd> | Closes Quick Look. |

The Quick Look target is the screenshot under the pointer, otherwise the focused one (focus wins after keyboard use). Quick Look zooms out of the screenshot’s frame, and under the Still motion style it opens without the zoom. VoiceOver offers **Quick Look**, **Copy**, **Copy path**, **Show in Finder**, **Hide from Screens** and **Send to &lt;name&gt;** as actions.

## Settings {#settings}

Screens has no settings screen. Its only control is its switch in **Settings › Extensions**.

| Setting | Default | What it does |
| --- | --- | --- |
| Screens | Off | Adds the Screens tab and starts watching the screenshot folder. |

Which folder it watches comes from macOS. Take screenshots with <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>4</kbd></span>, and set the save location in the Screenshot app’s Options.

## Permissions and network {#permissions}

macOS asks for folder access the first time the watched folder is in Desktop, Documents or Downloads. <span class="perm">Requires permission: Files &amp; Folders</span> macOS shows one of these:

- Desktop: “lazyNotch shows recent screenshots from your screenshot folder in Screens.”
- Documents and Downloads: “lazyNotch shows recent screenshots in Screens when your screenshot folder is in Documents, and reads the git branch of agent projects kept there. It opens no other files.”

:::tip[Privacy]
Screens makes no network requests. It reads file names, dates and thumbnails, and keeps them in memory only. Sending a screenshot to an agent types its path into a terminal through the Herdr command line, tmux or WezTerm. lazyNotch does not upload the image.
:::

## When it’s off {#when-its-off}

- The Spotlight query and thumbnailing stop, and the screenshot list, the hidden list, the new dot and the watched folder are cleared from memory.
- The **Screens** tab goes, and the Quick Look keys and the hover <kbd>Space</kbd> shortcut do nothing.
- Your screenshot files are never touched, moved or deleted by lazyNotch.

Dropping a file onto a creature on Fleet works while Screens or [Shelf](/lazynotch/docs/extensions/shelf.html) is on. With both off, a drop does nothing.

## Related {#related}

- [Extensions overview](/lazynotch/docs/extensions/index.html)
- [Fleet and agents](/lazynotch/docs/fleet.html), where you drop a screenshot on a creature
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
