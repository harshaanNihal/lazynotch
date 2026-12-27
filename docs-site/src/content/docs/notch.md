---
title: "The notch"
description: "What the closed notch shows, what each state means, and how to open it."
---

What the closed notch shows, what each state means, and how to open it.

<dl class="glance">
<div><dt>What it is</dt><dd>A band around the hardware notch. Its ears show your latest agent and your usage.</dd></div>
<div><dt>Open it</dt><dd>Click the notch, or turn on Expand on hover in Settings › General.</dd></div>
<div><dt>Defaults</dt><dd>Latest agent on the left, Usage ring on the right, Live ears on, hover off.</dd></div>
<div><dt>Needs</dt><dd>Usage ring: a provider with usage on, such as live quota in Settings › What lazyNotch touches, or Devin.</dd></div>
</dl>

## What the closed notch shows {#closed-states}

The closed notch is a dark band around the hardware notch, with an ear on each side. The ears tell you what your agents are doing without opening anything.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/notch-working.png" alt="The closed notch with three agents working: a creature in the left ear and a usage ring in the right ear.">
<figcaption>Three agents working. Notice the creature on the left and the usage ring on the right. Sample data.</figcaption>
</figure>

| What you see | What it means |
| --- | --- |
| A creature in the left ear and a usage ring in the right ear | The default resting state. The creature stands for your latest agent. By default the ring is your fullest usage limit. |
| A smaller, tighter band with nothing in the ears | Compact idle. No agent is running and there is nothing for the ears to show, because **Show ears when no agent is running** is off or no usage figure exists. The band shrinks slightly. |
| A creature that is alive and moving | That agent is working. |
| A glowing amber creature, the project name in amber in the left ear and a count with the ring on the right | An agent needs you. Open the panel and answer. In the Night theme an amber glow also leaks along the notch edge. |
| A dim creature | The agent is resting. It is idle. |
| A dark creature | The agent is asleep. It has been quiet for 5 minutes. |
| The ears widen and a word appears, such as **done** or **failed** | A Live Ears readout. See [Live Ears readouts](#live-ears). |
| A small red dot on the band | A hook is broken. Open **Fleet** for the banner that says which agent stopped reporting. |
| Album art on the left and moving bars on the right | Music is playing. See [Music and Focus in the notch](#islands). |
| A creature on the left and a countdown on the right | A Focus session is running or paused. |

<figure>
<img loading="lazy" src="/lazynotch/docs/img/notch-waiting.png" alt="The closed notch with one agent that needs you, shown as an amber creature with an alert badge.">
<figcaption>One agent needs you. Notice the amber creature and its alert badge. Sample data.</figcaption>
</figure>

A creature’s colour is its mood: amber and glowing for needs you, alive for busy, dim for resting, dark for asleep. The same four moods are used on the [Fleet](/lazynotch/docs/fleet.html) tab.

## Quiet {#quiet}

During a call, or with **Quiet now** on, the closed notch shows one creature on the left and, on the right, how many agents need you. No names, words, ring, song or countdown show. The panel is covered until you click **Show**. See [Quiet during calls](/lazynotch/docs/guides/quiet-setup.html#calls).

## Which state wins {#priority}

The closed notch shows one thing at a time, except that [quiet](#quiet) replaces all of this. From highest to lowest priority:

1. **An agent needs you.** It always wins. It also folds an open compact music player so the needs-you ears show.
2. **A Focus session**, running or paused, if **Show Focus in the notch** is on.
3. **Music that is playing**, if **Show Now Playing in the notch** is on. Paused music does not count.
4. **Your ear slots**: the left and right content you chose, and any Live Ears readout.

One exception: while a **done**, **failed** or **quiet** readout is on screen, the normal ears show for its few seconds, even if Focus or music would otherwise hold them. The Focus or music ears come back afterwards.

## The ears {#ears}

Each ear shows one of these. Choose them in **Settings › Appearance** under **Notch left** and **Notch right**.

| Content | What it shows |
| --- | --- |
| Latest agent | A creature for the agent that last did something. Its colour shows its mood. |
| Usage ring | A ring for your fullest usage limit, or for one provider’s. See [Usage ring and line](#usage). |
| Usage line | A thin coloured line along the notch edge in place of an icon. |
| Focus &amp; next meeting | The Focus clock while a session runs, else a meeting that starts within 15 minutes, else a paused clock, else a **Focus session complete** tick for 60 seconds. It is listed only while the Day extension is on. |
| Claude, Codex, Devin | That provider’s creature, with the mood of its active session. |
| Nothing | The ear stays empty. |

The defaults are **Latest agent** on the left and **Usage ring** on the right. The two ears cannot hold the same content, and **Latest agent** cannot sit beside a provider creature. If you pick a conflicting option, the picker offers **Swap** or **Replace**. With **Replace**, the other ear falls back to **Usage ring**.

An empty ear folds inward when the other ear has content. If both are empty, the band keeps its width. A small preview at the top of the **Appearance** screen updates live as you change the ears. When music plays or Focus runs, the preview says the notch is showing that instead and that the slots return when it ends.

## Live Ears readouts {#live-ears}

With **Live ears** on, the notch widens for a few seconds to say what changed and for which agent. The project name sits on the left and a status word on the right.

| Word | What it means |
| --- | --- |
| done | The agent finished its turn. |
| failed | The turn ended in failure. |
| quiet 5m | A working agent has said nothing for that long. Set the delay with **Mark a working agent quiet after**. No sound plays. |
| waiting 5m | An agent has waited that long for you. This is the wait reminder. |
| needs you | An agent needs you. While one really waits, the left ear shows its project name in amber and the right ear keeps the count and ring. |

Hover the pointer over the closed notch to hold a readout in place until you leave. A click, or opening the panel, clears it. Click a readout’s project name to open that session. **Preview ears** in **Settings › Alerts** plays a sample.

<details class="more">
<summary>Details: timings and queueing</summary>

- done, failed and quiet stay for 4 seconds. waiting and needs you stay for 8.
- Readouts do not show while the panel is open, while the pointer rests on the notch, or while the notch is hidden for a fullscreen app.
- A done or failed readout hidden for fullscreen is held for up to 10 minutes and shown when the fullscreen app ends, with no second sound.
- When several agents need attention at once, one readout is on screen and at most one waits.

</details>

## Usage ring and line {#usage}

The ring and line show while at least one provider has usage on: **Claude live quota** or **Codex live quota** in **Settings › What lazyNotch touches**, or Devin, which reads local data. By default, the **Usage ring** shows the fullest limit across your enabled Claude accounts, Codex, Devin and Antigravity. It turns red at 90% or more. At that point the ring grows and shows the percentage inside it. Beside the ring it can also show a percentage, or a time-to-exhaustion such as **25m** or **1h** when you are on pace to run out before the limit resets.

To follow one provider only, open **Settings › Appearance › Usage ring** and choose it under **Show**. **Automatic** is the default. With a provider chosen, the ring, its tooltip and the usage view it opens follow that provider alone. If it is off, signed out or has no figure, the ring is hidden. The panel’s usage footer still warns about the other providers. See [Settings reference](/lazynotch/docs/settings.html#usage-ring).

The **Usage line** is the same figure drawn as a 2 pt coloured line along the notch edge. Click the ring to open the usage view. [Fleet and agents](/lazynotch/docs/fleet.html#usage-footer) says where the figures come from.

If a refresh fails after earlier success, the old figures stay visible dimmed until their window resets.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/usage.png" alt="The usage view on Claude, with the percentage used, the time until reset and daily spend bars.">
<figcaption>The usage view, opened by clicking the ring. Notice the percentage and the reset time. Sample data.</figcaption>
</figure>

## Music and Focus in the notch {#islands}

Music and Focus take over both ears as an island, in place of your ear slots.

- **Focus:** the creature in the left ear and the remaining time as `M:SS` in the right ear, with a line along the band that drains as the run goes. A paused session shows a dimmed clock and a sleeping creature. Clicking the ears opens the full panel. It needs the [Day](/lazynotch/docs/extensions/day.html) extension and **Show Focus in the notch**, which is on by default.
- **Music:** album art in the left ear (16 pt), five animated bars in the right ear, and a thin progress line along the band in the art’s colour. It shows only while a track plays, and needs the [Music](/lazynotch/docs/extensions/music.html) extension and **Show Now Playing in the notch**, which is on by default.

A Focus island stays up while the timer is paused. A music island leaves as soon as playback pauses, and the slots return.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/island.png" alt="The compact music player under the closed notch.">
<figcaption>The compact player that opens from the music island. Sample data.</figcaption>
</figure>

## Hover and click {#hover-click}

- **Click** the closed notch or any ear to open the panel. Click again to close it. With music showing, a click opens the compact player instead. With Focus showing, it opens the full panel.
- **Expand on hover** is off by default. When on, resting the pointer on the middle of the notch, the part over the hardware notch, opens the panel. The ears, ring and creature are buttons and do not trigger it.
- Over a [music island](#compact-player), the whole band, ears included, opens the compact player. It needs **Expand on hover** on. Hover does nothing while the notch is hidden for fullscreen.
- A hover-opened panel closes when the pointer leaves it. It stays open if the panel is pinned, you are typing in a field, a mouse button is held, or a system sheet is open.

Use the **Pin panel** button in the panel header to keep the panel open when you click elsewhere or move the pointer away. You can also open lazyNotch again from Spotlight or Finder, or turn on **Show in the menu bar**. Other ways in are in [Keyboard and mouse](/lazynotch/docs/keyboard.html).

## Floating the panel {#floating}

Once the panel is pinned, **Float panel** appears to the right of the pin. It detaches the panel from the notch so you can drag it by the empty part of its header to any spot on any display. The notch goes back to a plain notch while the panel floats, and the panel keeps its size.

- While it floats, the pin’s place holds **Dock panel**, which returns the panel to the notch, still open and pinned.
- Clicking outside it or moving the pointer away never closes it. **Close**, <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span> and the toggle shortcut close it, and the next open is docked. <kbd>Esc</kbd> steps back a level but does not close it.
- lazyNotch remembers where you left it and uses that spot the next time you float it. If that spot is gone, because a display was unplugged or the panel size changed, the panel moves back onto a visible screen. The first time, it opens just below the notch.

<details class="more">
<summary>Details: hover timings</summary>

Hover opens the panel or the compact player after 300 ms of rest. A hover-opened panel closes 500 ms after the pointer leaves it.

</details>

## The compact music player {#compact-player}

A small player that drops from the notch: art, the title, the artist (or the lyric line), a scrubber with times, previous, play or pause and next buttons, and two links to the full panel: **Open Fleet** and **Open Music** (the Music tab).

- It opens when you click the notch while music shows, or when you rest the pointer on the music band.
- The player closes when the pointer leaves it, unless the panel is pinned. A click on the notch, a click outside, or <kbd>Esc</kbd> closes it.
- It closes by itself when an agent starts needing you, so the needs-you ears show.
- Shortcuts and automatic opens never open it. <kbd>Space</kbd> plays or pauses while it has the keyboard.

See [Music](/lazynotch/docs/extensions/music.html) for the full player, lyrics and sources.

<details class="more">
<summary>Details: sizes and timing</summary>

The player is 360 pt wide with 48 pt art. It closes 1 second after the pointer leaves it.

</details>

## Fullscreen apps {#fullscreen}

With **Hide in fullscreen apps** on (off by default), the closed notch and its hover area are hidden while a fullscreen window is on the notch’s screen. It stays hidden when an agent needs you; sounds and the [edge glow](/lazynotch/docs/extensions/edge-glow.html) still tell you. It comes back when lazyNotch is the frontmost app. A window that is only zoomed, such as a maximised browser, does not count as fullscreen.

## Screens without a notch {#screens}

On a display with no hardware notch, lazyNotch draws its own. **On screens without a notch** chooses the shape:

- **Notch** (default): a notch-shaped band attached to the top edge, as tall as the menu bar.
- **Pill**: a floating capsule a few points below the menu bar.

Everything else on this page works the same on both.

<details class="more">
<summary>Details: size of the drawn notch</summary>

The drawn notch is about 224 pt wide.

</details>

## Multiple displays {#displays}

The notch lives on one display at a time. Choose which in **Settings › General** under **Screen**:

- **Automatic** (default): the built-in display, or the main display if there is none.
- **Follow active display**: the display under the pointer. It never moves while the panel is open or pinned.
- A named display, tagged **Built-in** or **Main** where that applies.

<details class="more">
<summary>Details: follow delay</summary>

Follow active display waits 1.5 seconds before it moves.

</details>

## Settings {#settings}

| Setting | Default | What it does |
| --- | --- | --- |
| Notch left (**Settings › Appearance**) | Latest agent | Content of the left ear. |
| Notch right (**Settings › Appearance**) | Usage ring | Content of the right ear. |
| Show ears when no agent is running | On | Keeps the ears visible while nothing runs. Off gives compact idle. |
| On screens without a notch | Notch | Notch band or Pill on displays with no hardware notch. |
| Hide in fullscreen apps | Off | Hides the closed notch over fullscreen windows. |
| Usage ring (**Settings › Appearance**) | Automatic | Whose limit the ring and line show: the fullest of every provider, or one provider. |
| Main usage bar | Session | Which window the usage bar uses. Choose Session or Weekly. |
| Live ears (**Settings › Alerts**) | On | Shows agent name and status beside the notch. |
| Mark a working agent quiet after | 5 min | Off, 5, 10 or 15 minutes. Shows a word like **quiet 5m** in the ears and flock. No sound. |
| Expand on hover (**Settings › General**) | Off | Opens the panel when the pointer rests on the middle of the notch. |
| Screen (**Settings › General**) | Automatic | Which display carries the notch. |
| Show Now Playing in the notch (**Settings › Extensions › Music**) | On | Music island. |
| Show Focus in the notch (**Settings › Extensions › Day**) | On | Focus island. |

All of these are stored on your Mac. None makes a network request. Every other setting is in the [Settings reference](/lazynotch/docs/settings.html).
