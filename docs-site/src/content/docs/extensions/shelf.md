---
title: "Shelf"
description: "Drag a file to the closed notch to keep it, AirDrop it or give it to an agent."
---

Drag a file to the closed notch to keep it, AirDrop it or give it to an agent.

<dl class="glance">
<div><dt>What it is</dt><dd>Places to drop a file at the notch, and a Shelf tab with the files you kept.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Shelf</dd></div>
<div><dt>Defaults</dt><dd>Off, with no settings of its own.</dd></div>
<div><dt>Needs</dt><dd>Nothing to switch it on. macOS may ask for folder access when lazyNotch looks up a kept file.</dd></div>
</dl>

<figure>
<img loading="lazy" src="/lazynotch/docs/img/shelf.png" width="1160" height="524" alt="The Shelf tab with three kept files. Under each are its age and buttons to AirDrop it, give it to an agent, copy it or remove it.">
<figcaption>The Shelf tab with three kept files. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions**.
2. Switch on **Shelf**.
3. Open the panel. A **Shelf** tab is there.

First-run Setup also offers it under **Customize**, as **Shelf · files**.

## Drop a file on the notch {#drop}

1. With the panel closed, drag a file or a folder to the notch.
2. The notch grows and shows the places.
3. Let go over one of them.

| Place | What happens |
| --- | --- |
| **Keep** | The file is listed on the Shelf tab. The notch says **Kept**. |
| **AirDrop** | macOS opens its AirDrop sheet. |
| An agent | The file’s path is typed into that agent’s prompt and sent as a message straight away. There is no countdown and no undo. The notch says **Given to** and its name, or **Couldn’t send**. |

Up to three agents are offered, the most recently active ones. Only resting agents are offered: not one that is working, has a helper running or is waiting on you, because Return could approve a permission request. After lazyNotch restarts, an agent is offered once it has been heard from again. The agent is checked once more when you let go. An agent must run in a Herdr, tmux or WezTerm pane that no other session shares.

With several files, only **Keep** and **AirDrop** are offered. The same applies during [quiet](/lazynotch/docs/guides/quiet-setup.html#calls), so no names show. If quiet starts while agents are showing, the places close.

The places do not open while the panel is open, or while the notch is hidden for a fullscreen app. Images and links dragged from a web page do not open them.

## The Shelf tab {#tab}

The tab lists kept files, newest first. The headline says how many, or **Nothing kept**.

- **Add files…** chooses files or folders to keep. You can also drop them on the tab.
- **Clear** empties the list at once. There is no undo.
- Each file has buttons for **AirDrop**, **Give to an agent**, **Copy** and **Remove**. **Give to an agent** lists resting agents only. With no agent able to take it, the menu reads **No agent can take it now**.
- Drag a file out to use it in another app.

**Copy** puts the file on the clipboard. **Remove** takes it off the list only.

## With Screens on too {#together}

Shelf and Screens share the **Shelf** tab: **Files** and **Screenshots** switch between them. It opens on the one you used last.

## What it remembers {#remembers}

The Shelf remembers where a file is. It never copies, moves or deletes the file. A file you move or rename is usually still found.

It holds at most 50 files. Keeping one more drops the oldest from the list. Keeping a file that is already listed moves it to the front.

The list is saved in <code>~/Library/Application Support/lazyNotch/shelf.json</code>.

If lazyNotch cannot read all of that file, the tab says **Couldn’t read all of the saved list. The old file is kept.** The entries it can read are listed. Before it saves the list again, it renames the old file to <code>shelf.json.damaged</code>, replacing an older one.

### “File is gone”

lazyNotch can no longer find the file. It was deleted, it is in the Trash, or it is on a disk that is not connected. Use **Remove** to take it off the list.

**Can’t read this file** is different: macOS refused access to it.

For files in Desktop, Documents, Downloads, iCloud Drive, other cloud folders or external disks, you see these messages only after you click a button on the file. Opening the tab does not look at them.

## Settings {#settings}

Shelf has no settings screen. Its only control is its switch in **Settings › Extensions**.

| Setting | Default | What it does |
| --- | --- | --- |
| Shelf | Off | Opens places at the notch for a dragged file, and adds the Shelf tab. |

## Permissions and network {#permissions}

While Shelf is on, lazyNotch notices mouse drags so it can show the places. It reads the file’s path only. The Shelf itself makes no network request. AirDrop is macOS’s own, and a path given to an agent goes to that agent’s provider like anything typed there.

## When it’s off {#when-its-off}

The drag watcher stops, and the **Shelf** tab goes. Your list is kept for next time, and your files are untouched.

## Related {#related}

- [Extensions overview](/lazynotch/docs/extensions/index.html)
- [Screens](/lazynotch/docs/extensions/screens.html)
- [Make it quiet](/lazynotch/docs/guides/quiet-setup.html)
