---
title: "Alerts and sounds"
description: "Choose when lazyNotch makes a sound, reminds you or stays quiet."
---

Set these in **Settings › Alerts**; every row and default is in the [Settings reference](/lazynotch/docs/settings.html#alerts). The bell in the panel header mutes and unmutes sounds.

- **Sound.** **Notification sound** plays when an agent needs you. The default is Purr. You can choose another built-in sound, **None**, or add your own audio file. **When an agent finishes** can use a different sound. Its default is **Same sound**.
- **Stay quiet.** **Quiet while a terminal is in front** skips the sound while a terminal app is in front, for needs-you as well as finished replies. **Stay quiet when you’re already in that agent’s pane** skips the glow and the sound when you are looking at that pane. The ear and the card still show. For an agent in Herdr or tmux it needs a terminal app in front, so working in an editor never silences it.
- **Wait reminder.** **Remind me once if an agent is still waiting** adds one reminder after 3, 5 (default) or 10 minutes. It shows as **waiting 5m** in the ears. It is dropped during a running Focus session.
- **Quiet watch.** A working agent that says nothing for 5 minutes (default; or Off, 10, 15) is marked **quiet 5m** in the [ears](/lazynotch/docs/notch.html#ears), the two sides of the closed notch, and in Fleet. No sound.
- **Live ears.** The readouts described on [The notch](/lazynotch/docs/notch.html#live-ears).
- **Alert cards.** <span id="cards"></span>A card drops from the notch when an agent needs you, finishes or fails, then leaves by itself: after 8 seconds for an agent that needs you, 7 for the others. It stays while the pointer is on it. Click it to open that agent. It never takes the keyboard. Cards stay away during calls, in Quiet, during a Focus session and while the notch is hidden in fullscreen. **Alert cards** is off by default; the Omarchy and Clawdius themes turn it on, unless you switched it off yourself.
- **Haptics.** **Haptic feedback** in **Settings › General** gives a light trackpad tap when you toggle, select or press things in the panel.

<details class="more">
<summary>Details: sound and VoiceOver limits</summary>

- One session never plays a sound twice within 2 seconds.
- VoiceOver announces attention events at most once per 10 seconds for each session. Three or more arriving within 2 seconds are grouped.

</details>

To turn things down step by step, see [Make it quiet](/lazynotch/docs/guides/quiet-setup.html).
