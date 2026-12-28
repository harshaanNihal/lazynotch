---
title: "Mascots"
description: "Mascots replaces the theme’s creature with a character sprite or icon for each agent provider."
---

Mascots replaces the theme’s creature with a character sprite or icon for each agent provider.

<dl class="glance">
<div><dt>What it is</dt><dd>Per-provider character sprites and icons on Fleet and optionally the closed notch.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Mascots</dd></div>
<div><dt>Defaults</dt><dd>Off; Use in the notch: Off; Claude/Codex/Devin mascots, Bot for Cursor &amp; pixel Go gopher</dd></div>
</dl>

## What it does {#what-it-does}

Mascots assigns a character — pixel mascots, Go gophers, Ferris the crab, Bot, Owl, four faces, a pixel crab, or a theme avatar — to each agent provider across **Fleet** and optionally the closed notch.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/mascots.png" width="780" height="290" alt="Three agents drawn as the Claude pixel mascot. The one that needs you is larger and raises an alert, one is busy and one is resting.">
<figcaption>Three Claude Code sessions with Mascots on. Notice that the one that needs you is larger and raises an alert. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Mascots**.
2. <span class="tag">Optional</span> Click **Mascots settings** to pick a character per provider or enable **Use in the notch**.

<details class="more">
<summary>Details: install defaults and hint text</summary>

Mascots is off on a new install; upgrades from builds before extensions keep it on. Its Extensions hint reads “Give each agent its own character.” Turning it on switches live creatures immediately with no background polling or permissions.

</details>

## What you see {#what-you-see}

Each slot (**Claude**, **Codex**, **Devin**, **Cursor**, and **Antigravity** (matching `agy`, `antigravity`, and `gemini` processes and Herdr panes) displays its chosen character in the **Fleet** flock strip, needs-you pop, session list, and (when **Use in the notch** is on) the closed-notch ear.

- **Claude / Codex / Devin mascot:** Animated pixel sprites with bobbing and an amber `!` waiting state.
- **Go gopher, pixel / 2-bit:** Blinks while idle.
- **Ferris the crab:** Scuttles, breathes, and tilts when asleep.
- **Bot &amp; Owl:** Drawn paths tinted in the session’s mood color.
- **Orb, Cat, Dog and Hamster:** Faces that look around while busy and close their eyes when asleep. Their eyes follow the pointer. **Accessory** gives them a hat, headphones or glasses: ten choices.
- **Crab:** A pixel crab in the session’s mood color. It types, thinks, waves when it needs you, celebrates, slumps and sleeps. In the Clawdius theme it sweats when a limit reaches 90%.
- **Theme avatars / Theme creature:** **Glow**, **Orb**, **Monogram**, **Dot**, **Sun disc**, or follows the active theme.

### Moods and motion

The **Claude**, **Codex**, and **Devin** pixel mascots show five local emotions based on recent tool errors and clean turns:

| Emotion | When it appears |
| --- | --- |
| Sob | 3 or more tool errors within 10 minutes, or waiting longer than 10 minutes. |
| Sad | Any tool error within the last 5 minutes. |
| Elated | 3 or more consecutive clean turns, with the last turn ending within 2 minutes. |
| Happy | The last turn finished cleanly. |
| Neutral | Default state when none of the rules above apply. |

<details class="more">
<summary>Details: frame rates, waiting badges, and Reduce Motion</summary>

- **Animation &amp; waiting badge:** Pixel mascot sprite sheets run at 2–7 fps. When only one agent needs you, they show their own amber `!` sheet instead of the theme’s waiting badge; when more than one needs you, the badge returns. Go gophers blink every 3.4 seconds while idle.
- **Reduced motion &amp; previews:** Under macOS Reduce Motion, the **Still** theme motion style, or paused animations, all mascots hold frame 0 without bobbing. Theme gallery cards and theme previews always draw the theme’s own avatar.
- **Themes with their own character:** Omarchy keeps its orb and Clawdius its crab for every agent you have not picked a mascot for.
- **Theme Avatar setting:** While any slot resolves to a mascot, **Settings › Appearance › Theme › Customize › Avatar** is dimmed with “Agent mascots are on, so live sessions show mascots.” and a **Mascots settings** link.

</details>

## How to use it {#how-to-use-it}

- **Pick per-provider characters.** In **Settings › Extensions › Mascots settings** (or via the link from **Theme › Customize › Avatar**), click **Claude**, **Codex**, **Devin**, **Cursor** or **Antigravity** to expand its picker.
- **Closed-notch behavior.** Leave **Use in the notch** off to keep the theme’s abstract creature beside the closed notch for quick mood-color reading, or switch it on to show mascots there too. Choosing a **Theme avatars** style applies in the closed notch even with **Use in the notch** off.

<details class="more">
<summary>Details: picker previews</summary>

Expanded provider pickers render live 22 pt working previews.

</details>

## Settings {#settings}

Open **Settings › Extensions › Mascots settings** while Mascots is on.

| Setting | Default | What it does |
| --- | --- | --- |
| Mascots | Off | Replaces theme creatures with per-provider characters on live sessions. |
| Use in the notch | Off | Shows mascots beside the closed notch as well as in the panel. Off keeps the theme’s creature in the closed notch. |
| Claude | Claude mascot | Character or theme avatar used for Claude Code sessions. |
| Codex | Codex mascot | Character or theme avatar used for Codex sessions. |
| Devin | Devin mascot | Character or theme avatar used for Devin sessions. |
| Cursor | Bot | Character or theme avatar used for Cursor sessions. |
| Antigravity | Go gopher, pixel | Character or theme avatar used for Antigravity and Gemini sessions. |

## Permissions and network {#permissions}

Mascots requires no macOS permissions and makes no network requests; emotion states are computed locally from tool status counts and timestamps without reading prompt text.

## When it’s off {#when-its-off}

- Live session creatures in **Fleet** and the closed notch revert to the active theme’s avatar at once.
- **Settings › Appearance › Theme › Customize › Avatar** becomes active again.
- Your per-provider picks and **Use in the notch** choice stay saved in preferences.

## Related {#related}

- [Themes](/lazynotch/docs/themes.html), for avatar styles and motion settings
- [Fleet and agents](/lazynotch/docs/fleet.html)
- [The notch](/lazynotch/docs/notch.html)
- [Settings reference](/lazynotch/docs/settings.html)
