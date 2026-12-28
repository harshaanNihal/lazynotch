---
title: "Themes"
description: "Choose a look for the panel and the notch, follow the system light and dark setting, and fine-tune any theme."
---

Choose a look for the panel and the notch, follow the system light and dark setting, and fine-tune any theme.

<dl class="glance">
<div><dt>What it is</dt><dd>A whole look for the panel and the notch. lazyNotch ships 20.</dd></div>
<div><dt>Where it lives</dt><dd>Settings › Appearance › Theme, under <strong>Presets</strong> and <strong>Mix your own</strong></dd></div>
<div><dt>Defaults</dt><dd>Night. All 20 are ready to pick; none needs a switch.</dd></div>
<div><dt>Needs</dt><dd>No permissions or network.</dd></div>
</dl>

## The themes {#list}

Each theme is a preset: a window, a background, a mascot, a font, colours and a feel that go together. You can swap any of them under [Mix your own](#mix).

| Theme | Look | Twin | Its own accent | Window | Details |
| --- | --- | --- | --- | --- | --- |
| Night | Dark | Daylight | Lime | Classic | Relit · light under the door |
| Daylight | Light | Night | Lime | Classic | Lift and shadow |
| Minimal Mono | Dark | None | Lime | Classic | Morphing dot |
| Neo Mirai | Dark | None | Gold | Classic | Horizon · sunrise · agenda rail |
| Lab | Dark | None | Sky | Classic | Split-flap · scan line |
| Fern | Dark ground, paper look | None | Sage | Classic | Leaf light · raked arcs |
| Velvet | Dark | Linen | Orchid | Classic | Relit · slow reveal |
| Linen | Light | Velvet | Orchid | Classic | Leaf light · linen grain |
| Phosphor | Dark | None | Green | Classic | Raster · warm-up |
| Constellation | Dark | None | Violet | Classic | Slow drift · starlight |
| Sticker | Light | None | Pink | Classic | Die-cut · halftone |
| Volt Brutal | Dark | Volt Paper | Chartreuse | Classic | Signal block · grid |
| Volt Paper | Light | Volt Brutal | Chartreuse | Classic | Signal block · grid |
| Swiss Signal | Light | Swiss Carbon | Emerald | Classic | Crosshair · drafting grid |
| Swiss Carbon | Dark | Swiss Signal | Emerald | Classic | Crosshair · drafting grid |
| Prism | Dark | Quartz | Ultraviolet | Classic | Caustic facets · reveal |
| Quartz | Light | Prism | Ultraviolet | Classic | Caustic facets · reveal |
| Omarchy | Dark | None | Mint | Focus card | Focus card · alert cards |
| Clawdius | Dark | Clawdius Light | Tide green | Moments | Moments · limits · three looks |
| Clawdius Light | Light | Clawdius | Tide green | Moments | Moments · limits · three looks |

Neo Mirai uses two bundled fonts, Chakra Petch and Azeret Mono. Phosphor, Constellation, Sticker, Volt Brutal, Swiss Signal and Prism also bring a character of their own: Sprite, Triangle, Flower, Signal block, Swiss mark and Facet. Volt Paper, Swiss Carbon and Quartz reuse their twin’s character. Omarchy brings the Orb face, and Clawdius and Clawdius Light a pixel crab.

## The three windows {#layouts}

A theme also chooses the window: what the first page of the panel looks like and how wide it is. Every other page keeps its usual layout. An agent that needs you always comes first, and you answer its requests the usual way.

- **Classic** lists every agent. Most themes use it.
- **Focus card**, from Omarchy, is wider and shows one agent on a card: its last step, what it is doing now and its task. The other agents are beside it; click one to see it on the card. Thin lines below show its context and your tightest usage limit. In the closed notch, up to four other agents stand together on the right.
- **Moments**, from Clawdius, is the widest and shows one moment at a time: a request, a finished reply, or an agent at work with its last three steps. Small creatures stand for the other agents, and a **Limits** card shows your usage. It has three looks: **Soft**, **Compact** and **Dense**.

The last two are only as tall as they need to be, and the page names become icons. Both also turn on [alert cards](/lazynotch/docs/alerts.html#cards), unless you switched those off yourself. If you chose what the right side of the closed notch shows, your choice stays.

Omarchy is inspired by [omarchy-agent-notch](https://github.com/GNSB/omarchy-agent-notch) and Clawdius by [omarchy-clawdius](https://github.com/cybercivizen/omarchy-clawdius). lazyNotch is not affiliated with either.

## What a theme is {#what-a-theme-is}

A theme, also called a pack, is a whole look for the panel and the notch: window, background, mascot, colours, type, corners, motion and glow. Night is the default when nothing is stored.

## Choose a theme {#choose}

1. Open the panel and choose **Settings › Appearance › Theme**.
2. Click a card in the gallery. The selected card shows a check mark.
Each card is a live preview: three creatures (working, needs you, idle), a sample row, the theme name and its window. Themes you saved come first.

Picking a preset sets every part, so anything you had mixed is replaced. When that happens, **Your changes were replaced** appears at the bottom with an **Undo** button. Your [mascots](/lazynotch/docs/extensions/mascots.html) stay as they are, unless you switched off **Keep them when I pick another preset**.

<details class="more">
<summary>Details: previews and accessibility</summary>

Card animation is paused until you select or hover the card. It stays paused when Motion is **Still** or **Reduce Motion** is on in System Settings.

If macOS **Increase contrast** is on, a theme’s backdrop texture is not drawn.

</details>

## Match system appearance and twins {#match}

Six themes come in pairs: Night and Daylight, Velvet and Linen, Volt Brutal and Volt Paper, Swiss Signal and Swiss Carbon, Prism and Quartz, Clawdius and Clawdius Light. Each names the other as its twin. Minimal Mono, Neo Mirai, Lab, Fern, Phosphor, Constellation, Sticker and Omarchy have no twin.

The **Match system appearance** row is off by default. When it is on, lazyNotch follows macOS: your picked theme is used when its lightness matches the system, and its twin is shown when it does not.  Changes in macOS appearance are picked up live.

The hint under the row says what will happen for the theme you picked:

- With a twin: “*Dark theme* in dark mode, *Light theme* in light mode.”
- Dark theme without a twin: “*Theme* has no light twin, so it stays.”
- Light theme without a twin: “*Theme* has no dark twin, so it stays.”

While Match is on, the card of the pair that is not on screen carries a note, **In dark mode** or **In light mode**. Clicking either card of the shown pair does nothing, because both are already in play.

Each half of a pair has its own changes. The twin starts with your changes the first time it shows, without colours. After that, edits to one half never reach the other. While the twin is on screen, **Mix your own** changes the twin. Turning Match off keeps what is on screen: the twin you were seeing becomes your pick.

## Mix your own {#mix}

<span id="customize"></span><span id="switched-off"></span>**Mix your own** starts from the preset you are on and swaps one part at a time. The preview at the top shows the result, with the real difference in width. Hovering a choice previews it; only a click saves.

| Part | Choices |
| --- | --- |
| Window | Classic, Focus card or Moments. Moments also has a **Look**: Soft, Compact or Dense. |
| Background | Plain, Paper, Stars, Grid, Blocks, Dots, Glass, Horizon or Screen lines, in the theme’s own colours. A background is drawn fainter in a theme where it would make text hard to read. |
| Mascots | One character for everyone, or one for each agent, and hats and glasses for the faces. See [Mascots](/lazynotch/docs/extensions/mascots.html). |
| Font | The theme’s own, Rounded, System, Serif or Mono. |
| Feel | **Corners**: Round, Soft, Square. **Motion**: Lively, Calm, Still. **Glow**: Off, Soft, Bright. **Reduce Motion** in System Settings always holds everything still. |

**Colours**, a closed row below the parts, holds the accent, a colour for each role and the chart colours. The accent and your Alive colour share one slot: choosing one clears the other.

### Colours

The **Colours** block opens with **Show colours** and closes with **Hide colours**. Its heading says **Custom** when any colour is overridden, and it opens by default in that case. You can set: Alive (working), Needs you, Resting, Asleep, Failed or error, Background, Well and selection, Primary text, Secondary text, Dim text and Prompt bubble. The black notch band is deliberately not recolourable. **Reset all colours** appears once any colour is overridden.

lazyNotch warns under a colour when it will be hard to use:

- “Low contrast: text should reach 4.5:1 on the background.”
- “Close to *other*. *Role* and *other* may look the same.”
- “Hard to see on the notch band, which always stays black.”
- “Reserved for Needs you”: a pick near amber is refused for every role except Needs you.

### Save and reset

Once you have changed something, **Save as preset** and **Reset to *Theme* defaults** appear. If your mix is already saved, it reads **Saved as *name*** instead. Reset leaves your mascots alone.

### Chart colours

**Chart colours** has a **Series colours** choice for charts only. Provider dots and prompts keep the theme’s colours. Choose Custom to get a picker for each series.

## Saved themes {#saved}

A saved theme is a preset of your own: a theme plus everything you swapped, mascots included. It is the first card in the gallery and reads **From *Theme***.

- **Save:** choose **Save as preset**. It is named **My *Theme***, then **My *Theme* 2**, **My *Theme* 3** and so on. Nothing is saved twice.
- **Apply:** click the card. If that replaces changes you had not saved, **Undo** appears at the bottom. A theme you saved before mascots were part of themes leaves your mascots alone.
- **Delete:** right-click the card and choose **Delete theme**. A line **Theme deleted** with **Undo** appears, and Undo puts it back in its old position.

## Settings {#settings}

The theme rows and their defaults are in the Settings reference under [Theme](/lazynotch/docs/settings.html#theme).

To build your own theme, see [Build a theme](/lazynotch/docs/develop/theme.html).
