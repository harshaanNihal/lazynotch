---
title: "Music"
description: "Music shows what is playing on your Mac in the panel and beside the notch, and lets you control it."
---

Music shows what is playing on your Mac in the panel and beside the notch, and lets you control it.

<dl class="glance">
<div><dt>What it is</dt><dd>Now playing in a Music tab, a Fleet strip and the closed notch, with controls and optional synced lyrics.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Music</dd></div>
<div><dt>Defaults</dt><dd>Off. Once on, notch art and bars are on, lyrics are off.</dd></div>
<div><dt>Needs</dt><dd>Automation permission for Music and Spotify. Network only for lyrics and Spotify artwork.</dd></div>
</dl>

## What it does {#what-it-does}

Music shows what is playing on your Mac in a tab, in a one-line strip on Fleet and beside the closed notch, with controls to pause, skip and seek. A compact player opens under the notch, and synced lyrics are available if you opt in.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/music.png" alt="The Music tab with album art over a blurred copy of the cover, the title and artist, a scrubber with elapsed and remaining time, Previous, Pause and Next buttons, and two lines of lyrics.">
<figcaption>The Music tab with lyrics on. Notice the current lyric line with the next line dimmed below it. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions**.
2. Under **Features**, switch on **Music**. Its hint reads “Now playing in the panel and the closed notch.”
3. Play something. A **Music** tab is next to **Day** or **Fleet**, and the closed notch grows while a track plays.

First-run Setup also offers it as **Music · now playing**. If you upgraded from a build that had no extensions, Music stays on unless you had turned it off. Turning Music on does not raise a permission prompt.

## How to use it {#how-to-use-it}

- Click **Prev**, **Play** or **Pause**, or **Next** on the Music page or in the compact player. The command goes to whichever source is supplying the track.
- Drag or click the scrubber to seek. Seeking is off when the track length is unknown.

| Key | What it does |
| --- | --- |
| <kbd>Space</kbd> | Plays or pauses on the Music page, and while the compact player has keyboard focus. Needs no modifier key. |
| <kbd>Left</kbd> / <kbd>Right</kbd> | Seek back or forward 10 seconds, with the Music page scrubber focused (press <kbd>Tab</kbd> to reach it). VoiceOver increment and decrement also seek 10 seconds. The compact player’s scrubber has no arrow-key seeking. |
| <kbd>Up</kbd> / <kbd>Down</kbd> | Move the Fleet selection, not the music. |
| <kbd>Esc</kbd> | Closes the compact player. |

### Show lyrics

**Show lyrics** is off by default. Turn it on in **Music settings**. lazyNotch then looks up synced lyrics at lrclib.net for tracks from Music and Spotify that have a title and an artist. Browser tracks are never sent.

- On the Music page, you see the current line and the next line dimmed.
- In the compact player, the current line replaces the artist, and the artist comes back in gaps.
- Instrumental gaps show a ♪.
- Lyrics do not appear in the closed-notch ears or in the Fleet strip.

lazyNotch looks a track up once. A “no lyrics” answer is remembered, and a failed request is tried again the next time the track shows. Only synced lyrics are used.

<details class="more">
<summary>Details: lyrics cache</summary>

The cache holds 50 tracks and is then emptied.

</details>

## What you see {#what-you-see}

### Sources

Music follows whatever plays anywhere on the Mac. It uses the first of two sources that reports a track:

1. The system-wide media stream, which covers browsers and any app that reports what it plays.
2. AppleScript for the Music and Spotify apps. It starts only when the system stream is unavailable or has nothing playing, and it never launches Music or Spotify.

Artwork comes from the stream, from Music, or from Spotify’s artwork address over https. A track with no title is ignored.

<details class="more">
<summary>Details: helper, polling and retry timings</summary>

- The system stream runs through a helper bundled with lazyNotch, which runs under `/usr/bin/perl`. It leaves a link under `~/Library/Caches/Notchfly`.
- AppleScript polls once a second while a track plays, every 5 seconds while a player is open but paused, and every 8 seconds when neither is running.
- If the helper keeps exiting, lazyNotch retries after 2, 4, 8, 16 and 32 seconds, then skips it for 10 minutes while AppleScript covers Music and Spotify, and then tries again.
- Music artwork comes from a temporary file written by AppleScript. Spotify artwork is 5 MB at most.

</details>

### Switching source

<details class="more">
<summary>Details: switching source by hand</summary>

When more than one source is possible, the bottom of the Music page reads **Playing in &lt;app&gt;** with a text action. **Switch to &lt;player&gt;**, for example **Switch to Spotify**, shows while the system source is current and Music or Spotify is running. **Switch to system audio** shows when you chose a source by hand and system audio is available.

The chosen source is tried first. If it has nothing playing, the normal order applies. The choice is remembered across relaunches. **Switch to system audio** clears it.

</details>

### The Music page

- Album art over a blurred copy of the cover, a kicker that reads **Now Playing · &lt;app&gt;** or **Paused · &lt;app&gt;**, the title in a large serif, and the artist.
- A scrubber with elapsed time on the left and remaining time, such as `-2:30`, on the right. Unknown times show `--:--`, and times past an hour read like `1:02:03`.
- **Prev**, **Play** (or **Pause**) and **Next** text buttons.
- With **Show lyrics** on and synced lyrics found, the current line (up to two lines) and the next line dimmed. In an instrumental gap, it shows a ♪ instead.

If nothing is playing, the page says **Nothing playing** and “Start audio in Music, Spotify, or a browser to control it here.” If macOS refused Automation, it says **Music needs permission**, “Allow lazyNotch to control Music and Spotify under Privacy &amp; Security › Automation, then play something.” and an **Open System Settings** action.

### Fleet music strip

On **Fleet**, one line sits above the session feed: small art, **Title · Artist** (the title alone if there is no artist), and a play/pause action. A paused track reads dimmer. Click the line to open the Music tab, or the action to toggle playback.

The strip shows only on the Fleet overview, only with Music on, and only while a track is loaded. It is hidden on a selected creature’s detail and when exactly one session is shown.

### Closed notch and compact player

<figure>
<img loading="lazy" src="/lazynotch/docs/img/island.png" alt="The compact music player under the closed notch, with album art, title, artist, a scrubber and Previous, Pause and Next buttons.">
<figcaption>The compact player under the notch. Notice the lyric line that stands in for the artist when Show lyrics is on. Sample data.</figcaption>
</figure>

With **Show Now Playing in the notch** on and a track playing, the closed notch grows: album art in the left ear, five animated bars in the right ear, and a thin progress line in the art’s colour (never warm or amber). Paused music shows no ears, and with an unknown track length the progress line stays empty. VoiceOver reads “Now playing: &lt;title&gt; by &lt;artist&gt;”.

The closed notch shows one thing at a time, in this order: an agent that needs you, a done or failed readout, a Focus session, then music.

The compact player opens under the notch with art, title, artist (or the lyric line), animated bars, a scrubber with times, **Prev**, play or pause, **Next**, and two links to the full panel: **Open Fleet** and **Open Music** (the Music tab). It opens in two ways while music shows in the closed notch:

- Click the notch. This opens the compact player instead of the full panel.
- With **Expand on hover** on in **Settings › General**, rest the pointer on the music band, ears included.

<details class="more">
<summary>Details: closing the player and keyboard focus</summary>

A click on a hover-opened player keeps it open, and a second click on the notch closes it. Otherwise it closes when the pointer has been off it for a moment (unless the panel is pinned), when you click outside it or press <kbd>Esc</kbd>, or when an agent starts needing you. Keyboard shortcuts and automatic opens never open it. Without music, a click or hover opens the full panel. <kbd>Space</kbd> plays or pauses while the player has the keyboard.

A click-opened player takes the keyboard under the default **Keyboard focus when the panel opens** setting, **When I open it**. A hover-opened one takes it only with **Always**.

</details>

<details class="more">
<summary>Details: sizes and delays</summary>

- Music page art is 96 pt. The Fleet strip art is 18 pt, the ear art 16 pt and the compact player art 48 pt.
- The compact player is 360 pt wide and as tall as the notch plus 96 pt.
- Hover opens after the pointer rests for 300 ms. The player closes after the pointer has been off it for 1 second.

</details>

## Settings {#settings}

Open **Settings › Extensions** and choose **Music settings**, which shows while Music is on. **Expand on hover** and **Keyboard focus when the panel opens** are in **Settings › General**.

| Setting | Default | What it does |
| --- | --- | --- |
| Show Now Playing in the notch | On | Shows album art and bars beside the notch while music plays. |
| Show lyrics | Off | Synced lyrics for Music and Spotify. Sends the song’s title, artist and album to lrclib.net. |
| Expand on hover (General) | Off | Resting the pointer on the music band opens the compact player. |
| Keyboard focus when the panel opens (General) | When I open it | Choices are When I open it, Never and Always. Decides whether a newly opened compact player takes the keyboard. |

## Permissions and network {#permissions}

The system stream needs no permission. AppleScript does: the first time lazyNotch asks a running Music or Spotify what is playing, macOS asks whether lazyNotch may control it. <span class="perm">Requires permission: Automation</span>

macOS shows one shared Automation message for every app lazyNotch controls, so it also names iTerm2 and Terminal, which lazyNotch uses to select an agent’s tab. The part for Music reads: “asks Music and Spotify which track is playing so it can show and control it.”

If you deny it, the page shows **Music needs permission**, but only when no source gave a track. A timeout or other AppleScript error is not treated as a permission problem. Grant it under **System Settings › Privacy &amp; Security › Automation**.

:::tip[Privacy]
Music downloads Spotify artwork from Spotify’s artwork address. With **Show lyrics** on, it also sends the song’s title, artist, album (if any) and length (if known) to lrclib.net, with the client name lazyNotch and its version. Both appear in the network receipts under **Settings › Privacy**. Nothing else leaves the Mac.
:::

<details class="more">
<summary>Details: request timeout</summary>

Lyrics requests time out after 10 seconds.

</details>

## When it’s off {#when-its-off}

- The Music tab, the Fleet strip, the closed-notch ears and the compact player are gone. A click on the notch opens the full panel again, and <kbd>Space</kbd> no longer controls playback.
- Once nothing needs it, the helper process stops, polling stops and the current track is cleared.
- Lyrics requests stop.
- Your **Show Now Playing in the notch** and **Show lyrics** choices are kept.

While Music is on, the source runs only while something needs it: the Music page open, the Fleet strip showing, or the closed notch able to show music. With the panel closed and **Show Now Playing in the notch** on, it runs in the background so the ears can appear. It stops while a higher-priority notch state, such as a waiting agent or a Focus session, holds the ears and the panel is closed.

## Related {#related}

- [Extensions overview](/lazynotch/docs/extensions/index.html)
- [The notch](/lazynotch/docs/notch.html)
- [Day](/lazynotch/docs/extensions/day.html), whose Focus timer outranks music in the notch
- [Keyboard and mouse](/lazynotch/docs/keyboard.html)
- [What lazyNotch reads and sends](/lazynotch/docs/privacy.html)
