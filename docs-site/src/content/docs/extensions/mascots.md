---
title: "Mascots"
description: "Mascots replaces the theme’s creature with a character sprite or icon for each agent provider."
---

Mascots replaces the theme’s creature with a character sprite or icon for each agent provider.

<dl class="glance">
<div><dt>What it is</dt><dd>Per-provider character sprites and icons in Fleet and the closed notch. Part of the theme.</dd></div>
<div><dt>Where it lives</dt><dd>Settings › Appearance › Theme › Mix your own › Mascots</dd></div>
<div><dt>Defaults</dt><dd>The theme’s own creature for every agent</dd></div>
</dl>

## What it does {#what-it-does}

Mascots assigns a character — pixel mascots, Go gophers, Ferris the crab, Bot, Owl, four faces, a pixel crab, or a theme avatar — to each agent provider in **Fleet** and the closed notch.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/mascots.png" width="1160" height="430" alt="Three agents drawn as pixel mascots in the Fleet list. The Claude one that needs you raises an alert, another has finished, and a Codex robot is working.">
<figcaption>Two Claude Code sessions and a Codex one with their mascots. Notice that the one that needs you raises an alert. Sample data.</figcaption>
</figure>

## Pick one {#turn-it-on}

1. Open **Settings › Appearance › Theme** and choose **Mix your own**, then **Mascots**.
2. Leave **Everyone** selected to give all agents the same character, or pick **Each its own** for Claude’s mascot on Claude, Codex’s on Codex and so on.
3. <span class="tag">Optional</span> Click one agent’s name to change only that agent.

**Theme’s own** goes back to the creature the theme brings. If you had mascots on before they became part of themes, you keep them.

## What you see {#what-you-see}

Each slot (**Claude**, **Codex**, **Devin**, **Cursor**, **OpenCode**, **Copilot**, and **Antigravity** (matching `agy`, `antigravity`, and `gemini` processes and Herdr panes) displays its chosen character in the **Fleet** flock strip, needs-you pop, session list, and (while **Show them in the closed notch** is on) the closed-notch ear.

- **Claude / Codex / Devin mascot:** Animated pixel sprites with bobbing and an amber `!` waiting state.
- **Go gopher, pixel / 2-bit:** Blinks while idle.
- **Ferris the crab:** Scuttles, breathes, and tilts when asleep.
- **Bot &amp; Owl:** Drawn paths tinted in the session’s mood color.
- **Orb, Cat, Dog and Hamster:** Faces that look around while busy and close their eyes when asleep. Their eyes follow the pointer. **Hats and glasses** gives them a hat, headphones or glasses: ten choices.
- **Crab:** A pixel crab in the session’s mood color. It types, thinks, waves when it needs you, celebrates, slumps and sleeps. In the Moments window it sweats when a limit reaches 90%.
- **Simple shapes:** **Glow**, **Orb**, **Monogram**, **Dot** and **Sun disc**, in the theme’s colours.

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
- **Reduced motion &amp; previews:** Under macOS Reduce Motion, the **Still** theme motion style, or paused animations, all mascots hold frame 0 without bobbing. Theme cards always draw the theme’s own creature.
- **Themes with their own character:** Omarchy keeps its orb and Clawdius its crab for every agent you have not picked a mascot for.
</details>

## How to use it {#how-to-use-it}

- **Try a preset without losing them.** **Keep them when I pick another preset** is on, so your mascots follow you from theme to theme. Switch it off to see each theme with its own creature.
- **Save them with a theme.** **Save as preset** stores the mascots and hats too. Picking that saved theme brings them back.
- **Keep the closed notch simple.** Switch off **Show them in the closed notch** to keep the theme’s creature there, whose mood reads at a glance. A **Simple shapes** pick applies there either way.

## Settings {#settings}

They are in **Settings › Appearance › Theme › Mix your own › Mascots**.

| Setting | Default | What it does |
| --- | --- | --- |
| Everyone, or one agent | The theme’s own | The character for all agents, or for Claude, Codex, Devin, Cursor, OpenCode, Copilot or Antigravity (which covers Gemini sessions). |
| Hats and glasses | None | What a face wears. Shown while an agent has a face. |
| Show them in the closed notch | On once you pick a mascot | Shows mascots beside the closed notch as well as in the panel. |
| Keep them when I pick another preset | On | Off goes back to the theme’s creature when you pick a preset. |

## Permissions and network {#permissions}

Mascots requires no macOS permissions and makes no network requests; emotion states are computed locally from tool status counts and timestamps without reading prompt text.

## Go back to the theme’s creature {#when-its-off}

Choose **Everyone**, then **Theme’s own**. Live creatures change at once.

## Related {#related}

- [Themes](/lazynotch/docs/themes.html), for avatar styles and motion settings
- [Fleet and agents](/lazynotch/docs/fleet.html)
- [The notch](/lazynotch/docs/notch.html)
- [Settings reference](/lazynotch/docs/settings.html)
