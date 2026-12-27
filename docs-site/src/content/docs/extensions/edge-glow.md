---
title: "Edge glow"
description: "Edge glow draws a soft animated glow around the notch, top bar, or screen edges when an agent needs you, finishes, or fails."
---

Edge glow draws a soft animated glow around the notch, top bar, or screen edges when an agent needs you, finishes, or fails.

<dl class="glance">
<div><dt>What it is</dt><dd>Soft peripheral glow burst along screen edges on agent events.</dd></div>
<div><dt>Turn it on</dt><dd>Settings › Extensions › Edge glow</dd></div>
<div><dt>Defaults</dt><dd>Off; when on: Needs you, Whole screen, Mood, Short · 2s</dd></div>
</dl>

## What it does {#what-it-does}

Edge glow plays a brief visual burst along the edges of your screen so you spot waiting, finished, or failed agents even when you are not looking at the notch or when sounds are muted.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/edge-glow.png" width="1200" height="200" alt="The closed notch with an amber creature. An amber glow runs along the top of the screen and under the notch.">
<figcaption>The moment an agent needs you. The glow runs along the screen edges you choose; this shows the top. Sample data.</figcaption>
</figure>

## Turn it on {#turn-it-on}

1. Open **Settings › Extensions** and switch on **Edge glow**.
2. <span class="tag">Optional</span> Click **Edge glow settings** to pick triggers, placement, color, size, and screens.

<details class="more">
<summary>Details: install defaults, upgrades, and hint text</summary>

Edge glow is off on a new install. Pre-extension installs that had the older muted-only edge flash enabled keep Edge glow on with only **When an agent needs you** and **Only when sounds are muted** switched on. Its Extensions hint reads “A soft glow at the screen edge when an agent needs you.”

</details>

## What you see {#what-you-see}

Glow bursts pour outward from the notch along your chosen edges and fade out (or fade in place under macOS Reduce Motion or the **Still** theme motion style). Glow windows ignore clicks and never take keyboard focus.

- **Where:** Combine **Notch only**, **Top bar**, and **Whole screen** (at least one stays checked).
- **Colors:** **Needs you** always glows amber; **Failed** always glows fault red; **Finished** uses your chosen **Colour** preset.

<details class="more">
<summary>Details: geometry and Night sky sparkles</summary>

Each burst stacks four stroked layers. **Notch only** traces the visible notch band or hardware cutout, fading 48 pt past the corners (or draws along the menu bar from top center on non-notch screens), while **Top bar** runs along the bottom edge of the menu bar toward the screen corners. The **Night sky** preset adds sparse white twinkling dots after the pour when motion is active. No text or error messages appear during a burst.

</details>

## How to use it {#how-to-use-it}

- **Pick triggers and placement.** In **Edge glow settings**, enable any combination of **When an agent needs you**, **When an agent finishes**, and **When an agent fails**, optionally check **Only when sounds are muted**, and select one or more areas under **Where**.
- **Preview changes.** Adjusting any option plays a preview burst automatically, or pick a status under **Preview as** and click **Preview**.
- **Priority, Focus, and fullscreen.** Higher-priority events interrupt lower ones (**Needs you** &gt; **Failed** &gt; **Finished**). **Finished** and **Failed** glows are held during Focus or fullscreen apps, while **Needs you** still glows.

<details class="more">
<summary>Details: timings, quiet rules, Focus, and fullscreen</summary>

- **Preview &amp; rate limit:** Adjusting an option plays a preview after 0.35 seconds (picking a **Colour** preset switches **Preview as** to **Finished**). Bursts are limited to one every 3 seconds (or burst length + 0.3 seconds if longer), unless interrupted by higher priority.
- **Sleep &amp; focused pane:** Bursts are skipped while the display sleeps, and replaced by a subtle quiet dip when **Stay quiet when you’re already in that agent’s pane** is on in **Settings › Alerts** and that pane is in front.
- **Focus &amp; fullscreen:** **Finished** and **Failed** glows are suppressed while a [Day](/lazynotch/docs/extensions/day.html) Focus session runs with **Hold finished-agent sounds during Focus** on. When the notch is hidden in a fullscreen app, they wait up to 600 seconds and replay on exit unless you opened the panel or the session moved on.

</details>

## Settings {#settings}

Open **Settings › Extensions › Edge glow settings** while Edge glow is on. (**Preview as** and **Preview** are for testing only and are not saved.)

| Setting | Default | What it does |
| --- | --- | --- |
| Edge glow | Off | Enables edge glow bursts on agent state events. |
| When an agent needs you | On | Glows amber when an agent asks for permission or input. |
| When an agent finishes | Off | Glows in your chosen Colour preset when an agent completes a turn. |
| When an agent fails | Off | Glows fault red when an agent run fails. |
| Only when sounds are muted | Off | Plays edge glows only while lazyNotch’s sounds are muted. |
| Where | Whole screen | Multi-select of **Notch only**, **Top bar**, and **Whole screen** (last remaining area stays on). |
| Colour | Mood | Preset for finished glows: **Mood**, **Firefly**, **Accent spectrum**, **Intelligence**, **Aurora**, **Ocean**, **Glacier**, **Orchid**, **Mono**, or **Night sky**. |
| Intensity | Normal | **Subtle**, **Normal**, or **Bright**. |
| Thickness | Thin | **Thin** or **Medium** stroke width and blur. |
| Duration | Short · 2s | **Short · 2s** or **Long · 3s**. |
| Screens | Notch screen | **Notch screen** or **All screens**. |

<details class="more">
<summary>Details: exact intensity, thickness, and duration values</summary>

**Intensity:** **Subtle** (0.62×), **Normal** (1.0×), **Bright** (1.35×, capped at full opacity). **Thickness:** **Thin** (1×), **Medium** (2× stroke width and blur). **Duration:** **Short · 2s** (2.25 s normal, 1.75 s Still), **Long · 3s** (3.3 s normal, 2.6 s Still).

</details>

## Permissions and network {#permissions}

Edge glow requires no macOS permissions and makes no network requests; it renders locally using Core Animation.

## When it’s off {#when-its-off}

- Event-triggered glow bursts stop at once, and **Edge glow settings** is hidden.
- No background timers or overlay windows remain active.
- All your Edge glow preferences stay saved.

## Related {#related}

- [Day](/lazynotch/docs/extensions/day.html), whose Focus mode holds finished and failed glows
- [Settings reference](/lazynotch/docs/settings.html)
- [The notch](/lazynotch/docs/notch.html)
- [Themes](/lazynotch/docs/themes.html)
