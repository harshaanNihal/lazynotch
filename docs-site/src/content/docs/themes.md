---
title: "Themes"
description: "Choose a look for the panel and the notch, follow the system light and dark setting, and fine-tune any theme."
---

Choose a look for the panel and the notch, follow the system light and dark setting, and fine-tune any theme.

<dl class="glance">
<div><dt>What it is</dt><dd>A whole look for the panel and the notch. lazyNotch ships 17.</dd></div>
<div><dt>Where it lives</dt><dd>Settings › Appearance › Theme</dd></div>
<div><dt>Defaults</dt><dd>Night. New installs show only Night and Daylight until you switch theme extensions on.</dd></div>
<div><dt>Needs</dt><dd>No permissions or network.</dd></div>
</dl>

## The themes {#list}

Core themes are always on. Every other theme appears in the gallery only while its extension is on.

| Theme | Look | Twin | Its own accent | Switched on by | Tagline on its card |
| --- | --- | --- | --- | --- | --- |
| Night | Dark | Daylight | Lime | Core | Relit · light under the door |
| Daylight | Light | Night | Lime | Core | Lift and shadow |
| Minimal Mono | Dark | None | Lime | Minimal Mono | Morphing dot |
| Neo Mirai | Dark | None | Gold | Neo Mirai | Horizon · sunrise · agenda rail |
| Lab | Dark | None | Sky | Lab | Split-flap · scan line |
| Fern | Dark ground, paper look | None | Sage | Fern | Leaf light · raked arcs |
| Velvet | Dark | Linen | Orchid | Velvet &amp; Linen | Relit · slow reveal |
| Linen | Light | Velvet | Orchid | Velvet &amp; Linen | Leaf light · linen grain |
| Phosphor | Dark | None | Green | Phosphor | Raster · warm-up |
| Constellation | Dark | None | Violet | Constellation | Slow drift · starlight |
| Sticker | Light | None | Pink | Sticker | Die-cut · halftone |
| Volt Brutal | Dark | Volt Paper | Chartreuse | Volt Brutal &amp; Volt Paper | Signal block · grid |
| Volt Paper | Light | Volt Brutal | Chartreuse | Volt Brutal &amp; Volt Paper | Signal block · grid |
| Swiss Signal | Light | Swiss Carbon | Emerald | Swiss Signal &amp; Swiss Carbon | Crosshair · drafting grid |
| Swiss Carbon | Dark | Swiss Signal | Emerald | Swiss Signal &amp; Swiss Carbon | Crosshair · drafting grid |
| Prism | Dark | Quartz | Ultraviolet | Prism &amp; Quartz | Caustic facets · reveal |
| Quartz | Light | Prism | Ultraviolet | Prism &amp; Quartz | Caustic facets · reveal |

Neo Mirai uses two bundled fonts, Chakra Petch and Azeret Mono. Phosphor, Constellation, Sticker, Volt Brutal, Swiss Signal and Prism also bring a character of their own, shown as **Default (*name*)** on the **Avatar** row: Sprite, Triangle, Flower, Signal block, Swiss mark and Facet. Volt Paper, Swiss Carbon and Quartz reuse their twin’s character.

## What a theme is {#what-a-theme-is}

A theme, also called a pack, is a whole look for the panel and the notch: colours, type, avatar style, corners, motion and glow. Some add a backdrop texture, a character of their own, or a card border style.

**Night** and **Daylight** are core and never listed in **Settings › Extensions**. The other 15 ship as 11 theme extensions, each switched on or off as one unit. A dark and light pair is always one extension. Night is the default when nothing is stored.

## Choose a theme {#choose}

1. Open the panel and choose **Settings › Appearance › Theme**.
2. Click a card in the gallery. The selected card shows a check mark.
3. To add themes, click **More themes in Extensions**. It opens **Settings › Extensions**, where each theme extension has a switch in the **Themes** section. Rows use the pack names joined with &amp;, for example **Velvet &amp; Linen**.

<figure>
<img loading="lazy" src="/lazynotch/docs/img/settings-themes.png" width="808" height="880" alt="The Theme screen with the Match system appearance row, and the first cards of the theme gallery.">
<figcaption>The Theme screen on Night. Notice the check mark on the selected card. The Customize section is below the gallery. Sample data.</figcaption>
</figure>

Each card is a live preview: three creatures (working, needs you, idle), a sample row, the theme name and its tagline. Hovering a Customize option previews it without saving. Only a click saves.

Selecting a different theme keeps your **Font**, **Corners**, **Motion** and **Glow** picks. It clears your **Avatar**, **Accent** and colour picks, because those are tuned to one theme. When that clears something, a line **Customizations reset** appears under the gallery with an **Undo** button that restores the previous theme and picks.

<details class="more">
<summary>Details: previews and accessibility</summary>

Card animation is paused until you select or hover the card. It stays paused when Motion is **Still** or **Reduce Motion** is on in System Settings.

Once the gallery scrolls out of view, a slim preview strip pins to the top of the screen so you can see changes while you scroll through Customize.

If macOS **Increase contrast** is on, a theme’s backdrop texture is not drawn.

</details>

## Match system appearance and twins {#match}

Five themes come in pairs: Night and Daylight, Velvet and Linen, Volt Brutal and Volt Paper, Swiss Signal and Swiss Carbon, Prism and Quartz. Each names the other as its twin. Minimal Mono, Neo Mirai, Lab, Fern, Phosphor, Constellation and Sticker have no twin.

The **Match system appearance** row is off by default. When it is on, lazyNotch follows macOS: your picked theme is used when its lightness matches the system, and its twin is shown when it does not. The twin shows only if its extension is on. Changes in macOS appearance are picked up live.

The hint under the row says what will happen for the theme you picked:

- With a twin: “*Dark theme* in dark mode, *Light theme* in light mode.”
- Dark theme without a twin: “*Theme* has no light twin, so it stays.”
- Light theme without a twin: “*Theme* has no dark twin, so it stays.”

While Match is on, the card of the pair that is not on screen carries a note, **In dark mode** or **In light mode**. Clicking either card of the shown pair does nothing, because both are already in play.

Each half of a pair has its own Customize picks. The twin starts with your picks the first time it shows, without colours. After that, edits to one half never reach the other. While the twin is on screen, Customize edits the twin. Turning Match off keeps what is on screen: the twin you were seeing becomes your pick.

## Customize {#customize}

The **Customize** section changes the selected theme without leaving it. Every row is a segmented choice whose first segment is **Default (*the theme’s own value*)**. The theme’s own value is not offered a second time, and a pick equal to it counts as the default.

| Row | Choices | Default | What it changes |
| --- | --- | --- | --- |
| Avatar | Glow, Orb, Monogram, Dot, Sun disc | The theme’s own avatar (or its own character) | The character that stands for each agent. A pick replaces a theme’s own character. Dimmed with the hint “Agent mascots are on, so live sessions show mascots.” and a **Mascots settings** action while Agent mascots are on. |
| Accent | Lime, Mint, Glacier, Lilac, Orchid | The theme’s own accent | Creatures, meters and the notch ring. On a light theme the accent keeps its bright fill and its text is darkened to stay readable. The hint reads “Custom colour set under Colours” when you set a custom Alive colour. |
| Font | Rounded, System, Serif, Mono | The theme’s own type | Body text, kickers and headlines. |
| Corners | Round, Soft, Square | The theme’s own corners | Wells, cards and monogram tiles. Round is fully round, Soft is 75 percent of that, Square is at most 2 pt. |
| Motion | Lively, Calm, Still | The theme’s own motion | How much moves. **Reduce Motion** in System Settings always holds everything still. |
| Glow | Off, Soft, Bright | The theme’s own glow | The halo around creatures. Bright is about 40 percent stronger than Soft. |
| Colours | A collapsed block | No overrides | Per-role colours, below. |

The Accent and your Alive colour share one slot: choosing one clears the other.

### Colours

The **Colours** block opens with **Show colours** and closes with **Hide colours**. Its heading says **Custom** when any colour is overridden, and it opens by default in that case. You can set: Alive (working), Needs you, Resting, Asleep, Failed or error, Background, Well and selection, Primary text, Secondary text, Dim text and Prompt bubble. The black notch band is deliberately not recolourable. **Reset all colours** appears once any colour is overridden.

lazyNotch warns under a colour when it will be hard to use:

- “Low contrast: text should reach 4.5:1 on the background.”
- “Close to *other*. *Role* and *other* may look the same.”
- “Hard to see on the notch band, which always stays black.”
- “Reserved for Needs you”: a pick near amber is refused for every role except Needs you.

### Save and reset

Once you have any pick, the Customize header shows **Save as theme** and **Reset to *Theme* defaults**. If your picks already match a saved theme, it shows **Saved as *name*** instead. The selected card shows **Customized** under its tagline while picks exist.

### Chart colours

Below Customize, **Chart colours** has a **Series colours** choice for charts only. Provider dots and prompts keep the theme’s colours. Choose Custom to get a picker for each series.

## Saved themes {#saved}

A saved theme is a theme plus a set of Customize picks, shown as a card after the packs. Its tagline reads **From *Theme***.

- **Save:** choose **Save as theme**. It is named **My *Theme***, then **My *Theme* 2**, **My *Theme* 3** and so on. Nothing is saved when you have no picks, or when the same theme and picks are already saved.
- **Apply:** click the card. If that replaces unsaved edits, an **Undo** offer appears under **Customizations reset**.
- **Delete:** right-click the card and choose **Delete theme**. A line **Theme deleted** with **Undo** appears, and Undo puts it back in its old position.

Saved themes of a theme whose extension is off are hidden but stay stored. They return when you switch the extension back on.

## When the theme in use is switched off {#switched-off}

Switch off the extension that owns the theme you are using, and lazyNotch never leaves you on a theme the gallery no longer offers:

- Your Customize picks are saved as **My *Theme*** saved themes, including the twin’s picks if the twin was showing.
- The app moves to Night, or to Daylight if the theme on screen was light.
- Switching the extension back on brings the saved themes back.

Switching off a theme extension you are not using leaves your theme alone. If a stored pick belongs to an extension that was switched off elsewhere, it still renders, and the gallery shows no selected card.

:::note[Note]
Match system appearance never swaps to a twin whose extension is off. The **Minimal** preset in **Settings › Extensions** switches every theme extension off, so you land on Night or Daylight.
:::

An install from before extensions existed kept every theme on, once. A theme extension added later starts off for everyone.

## Settings {#settings}

| Setting | Default | What it does |
| --- | --- | --- |
| Match system appearance | Off | Follows macOS light and dark using the picked theme’s twin. |
| Theme gallery | Night | Picks the theme. |
| Avatar | Default (theme) | Character for each agent. |
| Accent | Default (theme) | Colour for creatures, meters and the notch ring. |
| Font | Default (theme) | Body, kicker and headline type. |
| Corners | Default (theme) | Round, Soft or Square. |
| Motion | Default (theme) | Lively, Calm or Still. |
| Glow | Default (theme) | Off, Soft or Bright. |
| Colours | No overrides | Per-role colours. |
| Series colours | Brand | Brand, Moon &amp; teal or Custom. Chart colours only. |
| Theme extensions (Settings › Extensions) | Off on a new install | One switch per theme extension. |

To build your own theme, see [Build a theme](/lazynotch/docs/develop/theme.html).
