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

The closed notch is a dark band around the hardware notch (the black cut-out at the top of the screen), with an ear on each side. The ears tell you what your agents are doing without opening anything.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/notch-working.png" width="800" height="120" alt="The closed notch with three agents working: a creature in the left ear and a usage ring in the right ear.">
<figcaption>Three agents working. Notice the creature on the left and the usage ring on the right. Sample data.</figcaption>
</figure>

| What you see | What it means |
| --- | --- |
| A creature in the left ear and a usage ring in the right ear | The default resting state. The creature stands for your latest agent. By default the ring is your fullest usage limit. |
| A smaller, tighter band with nothing in the ears | Compact idle. No agent is running and there is nothing for the ears to show, because **Show ears when no agent is running** is off or no usage figure exists. The band shrinks slightly. |
| A creature that is alive and moving | That agent is working. |
| A glowing amber creature, the project name in amber in the left ear and a count with the ring on the right | An agent needs you. Open the panel and answer. In the Night theme an amber glow also leaks along the notch edge. |
| A dim or dark creature | Resting or asleep: see [the five states](/lazynotch/docs/concepts/agents-and-sessions.html#states). |
| The ears widen and a word appears, such as **done** or **failed** | A Live Ears readout. See [Live Ears readouts](#live-ears). |
| A small red dot on the band | A hook is broken. Open **Fleet** for the banner that says which agent stopped reporting. |
| Album art on the left and moving bars on the right | Music is playing. See [Music and Focus in the notch](#islands). |
| A creature on the left and a countdown on the right | A Focus session is running or paused. |

<figure>
<img loading="lazy" src="/lazynotch/docs/img/notch-waiting.png" width="800" height="120" alt="The closed notch with one agent that needs you, shown as an amber creature with an alert badge.">
<figcaption>One agent needs you. Notice the amber creature and its alert badge. Sample data.</figcaption>
</figure>

A creature’s colour is its mood, here and on the [Fleet](/lazynotch/docs/fleet.html) tab.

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

**Other agents** shows up to four small creatures, one for each agent that is not on the other side.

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

To follow one provider only, choose it in [Settings › Appearance › Usage ring](/lazynotch/docs/settings.html#usage-ring).

The **Usage line** is the same figure drawn as a 2 pt coloured line along the notch edge. Click the ring to open the usage view. [Fleet and agents](/lazynotch/docs/fleet.html#usage-footer) says where the figures come from.

## Music and Focus in the notch {#islands}

Music and Focus take over both ears as an island, in place of your ear slots. What each shows, and its switch, is on its own page: [Music in the closed notch](/lazynotch/docs/extensions/music.html#closed-notch-and-compact-player) and [Focus in the closed notch](/lazynotch/docs/extensions/day.html#in-the-closed-notch).

## Hover and click {#hover-click}

- **Click** the closed notch or any ear to open the panel. Click again to close it. With music showing, a click opens the compact player instead. With Focus showing, it opens the full panel.
- **Expand on hover** is off by default. When on, resting the pointer on the middle of the notch, the part over the hardware notch, opens the panel. The ears, ring and creature are buttons and do not trigger it.
- Over a [music island](/lazynotch/docs/extensions/music.html#closed-notch-and-compact-player), the whole band, ears included, opens the compact player. It needs **Expand on hover** on. Hover does nothing while the notch is hidden for fullscreen.
- With **Expand on hover** on, the panel closes when the pointer leaves it, also if you opened it with a click. It stays open if the panel is pinned, you are typing in a field, a mouse button is held, or a system sheet is open.

The **gear** in the panel header opens [Settings](/lazynotch/docs/settings.html#open). Use the **Pin panel** button in the panel header to keep the panel open when you click elsewhere or move the pointer away. You can also open lazyNotch again from Spotlight or Finder, or turn on **Show in the menu bar**. Other ways in are in [Keyboard and mouse](/lazynotch/docs/keyboard.html).

## Floating the panel {#floating}

Once the panel is pinned, **Float panel** appears to the right of the pin. It detaches the panel from the notch so you can drag it by the empty part of its header to any spot on any display. The notch goes back to a plain notch while the panel floats, and the panel keeps its size.

- While it floats, the pin’s place holds **Dock panel**, which returns the panel to the notch, still open and pinned.
- Clicking outside it or moving the pointer away never closes it. **Close**, <span class="keys"><kbd>Cmd</kbd>+<kbd>W</kbd></span> and the toggle shortcut close it, and the next open is docked. <kbd>Esc</kbd> steps back a level but does not close it.
- lazyNotch remembers where you left it and uses that spot the next time you float it. If that spot is gone, because a display was unplugged or the panel size changed, the panel moves back onto a visible screen. The first time, it opens just below the notch.

<details class="more">
<summary>Details: hover timings</summary>

Hover opens the panel or the compact player after 300 ms of rest. With **Expand on hover** on, an open panel closes 500 ms after the pointer leaves it.

</details>

## The compact music player {#compact-player}

A small player drops from the notch while music shows: [Closed notch and compact player](/lazynotch/docs/extensions/music.html#closed-notch-and-compact-player).

## Fullscreen apps {#fullscreen}

With **Hide in fullscreen apps** on (off by default), the closed notch and its hover area are hidden while a fullscreen window is on the notch’s screen. It stays hidden when an agent needs you; sounds and the [edge glow](/lazynotch/docs/extensions/edge-glow.html) still tell you. It comes back when lazyNotch is the frontmost app. A window that is only zoomed, such as a maximised browser, does not count as fullscreen.

To keep the notch in fullscreen apps and lose it only for video, leave that off and switch on **Hide while a video plays in fullscreen**. The notch goes when a video plays, muted or not, and comes back when it pauses. Music alone does not hide it. A video call or a slideshow that keeps the screen awake counts as a video.

## Screens without a notch {#screens}

On a display with no hardware notch, lazyNotch draws its own, as a band or a pill: [Choose the shape](/lazynotch/docs/guides/no-notch-or-several-screens.html#shape). Everything else on this page works the same on both.

## Multiple displays {#displays}

The notch lives on one display at a time: [Choose the display](/lazynotch/docs/guides/no-notch-or-several-screens.html#display).

## Settings {#settings}

The notch rows are in the Settings reference under [Appearance](/lazynotch/docs/settings.html#appearance), [Alerts](/lazynotch/docs/settings.html#alerts) and [General](/lazynotch/docs/settings.html#general). **Show Now Playing in the notch** is in [Music](/lazynotch/docs/extensions/music.html#settings) and **Show Focus in the notch** in [Day](/lazynotch/docs/extensions/day.html#settings). All of these are stored on your Mac. None makes a network request.
