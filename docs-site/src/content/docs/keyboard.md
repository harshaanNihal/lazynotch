---
title: "Keyboard and mouse"
description: "Every shortcut and mouse gesture in one place, and how the panel decides whether to take your keyboard."
---

Every shortcut and mouse gesture in one place, and how the panel decides whether to take your keyboard.

<dl class="glance">
<div><dt>What it is</dt><dd>Every shortcut and mouse gesture, plus the keyboard focus rules</dd></div>
<div><dt>Where it lives</dt><dd>Settings › General</dd></div>
<div><dt>Defaults</dt><dd>All global shortcuts and the double-tap are off. Panel keys are fixed.</dd></div>
<div><dt>Needs</dt><dd>Accessibility access, for the double-tap only</dd></div>
</dl>

## Global shortcuts {#global}

Global shortcuts work from any app. All of them are unset by default, so nothing on this list fires until you record a key. lazyNotch does not prompt you to set them.

| Shortcut | Default | What it does |
| --- | --- | --- |
| Toggle panel | Not set | Opens or closes the panel. |
| Next agent waiting | Not set | Opens the panel on the next agent that needs you. |
| Rewrite (**Settings › Extensions › Rewrite**) | Not set | Opens Rewrite with the copied text loaded. It does nothing unless the Rewrite extension is on. See [Rewrite](/lazynotch/docs/extensions/rewrite.html). |

### Keys you hold to speak {#hold-to-speak}

These are fixed keys. They work from any app while [Voice typing](/lazynotch/docs/extensions/voice.html) is on. They cannot be changed.

| Hold or press | What it does |
| --- | --- |
| Hold right <kbd>Opt</kbd> | Types what you say at the cursor when you let go. <kbd>Esc</kbd> cancels. |
| Hold right <kbd>Cmd</kbd> | With **Talk to agents** on (off by default): sends what you say to an agent, or answers its question. <kbd>Esc</kbd> stops it. See [Answer by voice](/lazynotch/docs/extensions/voice.html#answer-by-voice). |
| Hold right <kbd>Opt</kbd> and right <kbd>Cmd</kbd> | With **Control the Mac** on (off by default): does what you say in the front window. <kbd>Esc</kbd> stops it. |
| <kbd>Return</kbd> or <kbd>Enter</kbd> | Sends spoken words that are waiting, when **Send by itself after a moment** is off. It is taken from every app while they wait, at most 20 seconds. |

### Record a shortcut

1. Open **Settings › General**. The two shortcuts are under **Keyboard shortcuts**.
2. Click the button that reads **Not set**. It changes to **Press keys**.
3. Press the keys. Include at least one of <kbd>Cmd</kbd>, <kbd>Opt</kbd> or <kbd>Ctrl</kbd>. <kbd>Shift</kbd> alone is not enough, and a modifier on its own is rejected.

While you record, <kbd>Esc</kbd> cancels, and <kbd>Delete</kbd> or <kbd>Forward Delete</kbd> without a modifier clears the shortcut. So does the reset arrow, labelled **Clear shortcut**. Clicking away cancels. A key already used by another lazyNotch action beeps and is not saved, with the hint **That shortcut is already used by another action.** Global shortcuts are paused while you record and come back afterwards. VoiceOver announces each step.

## Double-tap to open {#double-tap}

**Open with a double-tap** is off by default. Turn it on to open the next waiting agent, or the panel if none waits, by double-tapping a modifier key. Choose <kbd>Ctrl</kbd> (default) or <kbd>Opt</kbd>. The two taps must come within 0.35 seconds.

It needs macOS Accessibility access. Turning it on asks for it. Until it is granted the setting shows **Needs Accessibility — Open System Settings**, then **Accessibility is on.** after. If you revoke access later, double-tap stops working.

## Panel keys {#panel-keys}

These keys are fixed and work while the panel is open and has the keyboard. Most do nothing while a text field has focus, so you can type freely. During [quiet](/lazynotch/docs/guides/quiet-setup.html#calls), the approve, deny, jump and reply keys do nothing until you click **Show**. **Settings › General › Panel keys** lists them in the app.

| Keys | What it does |
| --- | --- |
| <span class="keys"><kbd>Up</kbd> / <kbd>Down</kbd></span> | Move between agents on Fleet. Wraps at the ends. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> | Approve a permission request. A Danger request needs a second press within 3 seconds, and its Yes then reads **Press again to allow**. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>Delete</kbd></span> | Deny a permission request. |
| <kbd>Return</kbd> | Open Fleet from the compact player. |
| <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>Return</kbd></span> | Approve every read-only request. It needs two or more requests waiting. See [How to answer](/lazynotch/docs/fleet.html#answering). |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>J</kbd></span> | Jump to the agent’s terminal. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>R</kbd></span> | Reply to the agent. Focuses the reply field. |
| <span class="keys"><kbd>1</kbd> to <kbd>9</kbd></span> | Answer a question with that option. |
| <span class="keys"><kbd>Ctrl</kbd>+<kbd>1</kbd> to <kbd>5</kbd></span> | Jump to Fleet, Day, Music, Screens or Rewrite. The numbers are fixed positions, so <span class="keys"><kbd>Ctrl</kbd>+<kbd>3</kbd></span> is always Music even if Day is off. |
| <span class="keys"><kbd>Left</kbd> / <kbd>Right</kbd></span> | Move along the page tabs while they have focus. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>\[</kbd></span> | Go back one screen. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>,</kbd></span> | Open Settings. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span> | Close the panel. |
| <kbd>Esc</kbd> | Step back, or close the panel. See [Esc and stepping back](#esc). |
| <kbd>Space</kbd> | Play or pause on Music and in the compact player. Start or pause on Focus. |
| <kbd>Return</kbd> | In the compact player, open the full panel on Fleet. |

### Keys that belong to an extension

| Keys | What it does |
| --- | --- |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd> to <kbd>9</kbd></span> | Load a clipboard entry in [Rewrite](/lazynotch/docs/extensions/rewrite.html). |
| <span class="keys"><kbd>Shift</kbd>+<kbd>Cmd</kbd>+<kbd>C</kbd></span> | Copy the latest Rewrite reply. It works while the instruction field has focus. |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>1</kbd> to <kbd>3</kbd></span> | Switch between Day sections. See [Day](/lazynotch/docs/extensions/day.html). |
| <span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> | In Notes, turn the current line into a task. |
| <span class="keys"><kbd>Left</kbd> / <kbd>Right</kbd></span> | Seek back or forward 10 seconds with the Music scrubber focused. The compact player has no arrow-key seeking. See [Music](/lazynotch/docs/extensions/music.html). |

<span class="keys"><kbd>Cmd</kbd>+<kbd>M</kbd></span> and <span class="keys"><kbd>Opt</kbd>+<kbd>Cmd</kbd>+<kbd>M</kbd></span> are swallowed so macOS cannot minimise the panel. When first-run Setup is open, the arrow keys do not switch agents behind it.

## Esc and stepping back {#esc}

<kbd>Esc</kbd> works one level at a time:

- In a Settings subscreen, or in the usage detail, it steps back one screen.
- At the top level it closes the panel, unless the panel is [floating](/lazynotch/docs/notch.html#floating). A floating panel stays open; close it with **Close** or <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span>.
- On the compact music player it closes the player.

The **Panel keys** list in Settings reads “Go back a level in Settings or usage, otherwise close the panel” for <kbd>Esc</kbd>. <span class="keys"><kbd>Cmd</kbd>+<kbd>\[</kbd></span> goes back one screen without ever closing the panel. <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span> always closes.

## Arrows and digits {#arrows-digits}

- **Up and Down** move the selection between sessions, on Fleet and on a session or hookless agent page. They do nothing in Settings or on extension tabs. They need the panel open, with the keyboard, and no text field focused.
- **Digits** answer a multi-option question: <kbd>1</kbd> picks the first option, up to <kbd>9</kbd>. They are off for permission requests, so a stray digit cannot allow one. They are also off when the panel opened by hover, while a text field has focus, and for held keys.
- **<span class="keys"><kbd>Cmd</kbd>+<kbd>Return</kbd></span> and <span class="keys"><kbd>Cmd</kbd>+<kbd>Delete</kbd></span>** answer once per press. Holding the key does not repeat or arm a Danger request.

## Mouse and drag and drop {#mouse}

| Gesture | What it does |
| --- | --- |
| Click the closed notch or an ear | Opens the panel, or closes it if open. With music showing, opens the compact player. See [The notch](/lazynotch/docs/notch.html#hover-click). |
| Rest the pointer on the middle of the notch | Opens the panel after 300 ms, if **Expand on hover** is on. |
| Rest the pointer on a music band | Opens the compact player after 300 ms, if Expand on hover is on, wherever the pointer is on the band. |
| Move the pointer away from a hover-opened panel | Closes it after 500 ms, or 1 second for the compact player. It stays open if pinned. |
| Click the pin in the header | Keeps the panel open when you click elsewhere or move away. |
| Click the float button beside the pin | Detaches a pinned panel from the notch. Drag its header to move it; the dock button returns it. See [Floating the panel](/lazynotch/docs/notch.html#floating). |
| Click outside the panel | Closes it, unless it is pinned. |
| Click a creature or session row | Selects that session. |
| Point at a session row | Shows the **✕** beside the token count. Click it to dismiss the row; the agent keeps running. |
| Click your message or a cut reply in the feed | Opens it, or closes it. With it focused, <kbd>Space</kbd> or <kbd>Return</kbd> does the same. |
| Click **N earlier tool calls** | Shows the folded tool calls. |
| Click a readout in the ears | Opens that session. |
| Click the usage ring or footer bar | Opens the usage detail. |
| Click a signal pill | Opens its link, if it has one. Its cross dismisses it. |
| Click the diff badge | Shows the repository in Finder. |
| Drag or click a scrubber | Seeks in the track. |
| Drag a file to the closed notch | With [Shelf](/lazynotch/docs/extensions/shelf.html) on, shows places to drop it. |
| Drag a file over the **Fleet** tab from another tab | After 400 ms, switches to Fleet. |
| Open lazyNotch from Spotlight, Finder or the menu bar item | Opens the panel. There is no Dock icon. |

Hovering the closed notch pauses a Live Ears readout until you leave. Haptic feedback, if on, gives a light tap on the trackpad. Hover has a short cooldown so it does not buzz.

## Keyboard focus modes {#focus-modes}

When the panel opens, it can take your typing or leave it with the app you were using. **Keyboard focus when the panel opens** in **Settings › General** controls that. The panel’s shortcuts need it to have the keyboard.

| Mode | What it does |
| --- | --- |
| When I open it (default) | The panel takes the keyboard when you open it yourself: a click, a shortcut or a double-tap. A hover open does not. Typing stays in your app until you open it yourself. |
| Never | The panel never takes your typing on its own. Click a text field to type in it. Keyboard shortcuts for the panel will not fire until it has focus. |
| Always | The panel takes your typing whenever it opens, including on hover. |

A panel that opens by itself, such as first-run Setup, never takes the keyboard in any mode. The same rule covers the compact music player: a click-opened player takes the keyboard in **When I open it**, a hover-opened player only in **Always**. <kbd>Space</kbd> and <kbd>Return</kbd> work in the player only once it has the keyboard.

## Settings {#settings}

| Setting | Default | What it does |
| --- | --- | --- |
| Toggle panel | Not set | Global shortcut to open or close the panel. |
| Next agent waiting | Not set | Global shortcut to open the next waiting agent. |
| Open with a double-tap | Off | Double-tap <kbd>Ctrl</kbd> or <kbd>Opt</kbd> to open. Needs Accessibility. |
| Keyboard focus when the panel opens | When I open it | When I open it, Never or Always. |
| Expand on hover | Off | Open the panel when the pointer rests on the notch. |
| Show key hints on permission requests | On | Show the key caps on request cards. |
| After answering, go to the next waiting agent | On | Only when **Next agent waiting** opened the panel. |
| Haptic feedback | On | A light trackpad tap in the panel. |
| Show in the menu bar | Off | Adds a menu bar item with **Open lazyNotch**, **Settings…** and **Quit lazyNotch**. |

Shortcuts are stored on your Mac and send nothing anywhere. Every setting is in the [Settings reference](/lazynotch/docs/settings.html).
