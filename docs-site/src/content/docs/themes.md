---
title: "Themes"
description: "Choose a look for the panel and the notch, follow the system light and dark setting, and fine-tune any theme."
---

Choose a look for the panel and the notch, follow the system light and dark setting, and fine-tune any theme.

<dl class="glance">
<div><dt>What it is</dt><dd>A whole look for the panel and the notch. Six come with lazyNotch, and the store has more.</dd></div>
<div><dt>Where it lives</dt><dd>Settings › Appearance › Theme, under <strong>Presets</strong>, <strong>Browse</strong> and <strong>Mix your own</strong></dd></div>
<div><dt>Defaults</dt><dd>Night.</dd></div>
<div><dt>Needs</dt><dd>No permissions. The network only to browse, add or update a theme.</dd></div>
</dl>

<figure>
<img loading="lazy" src="/lazynotch/docs/img/settings-themes.png" width="1160" height="876" alt="The Theme page with its Presets, Browse and Mix your own tabs, and a preview card for each theme. Night is chosen.">
<figcaption>Settings › Appearance › Theme. Sample data.</figcaption>
</figure>

## The themes {#list}

Each theme is a preset: cards, a background, a mascot, a font, colours and a feel that go together. You can swap any of them under [Mix your own](#mix).

Night, Daylight, Minimal Mono, Omarchy, Clawdius and Clawdius Light come with lazyNotch. The others are in [the store](#store).

| Theme | Look | Twin | Its own accent | Cards | Details |
| --- | --- | --- | --- | --- | --- |
| Night | Dark | Daylight | Lime | Soft | Relit · light under the door |
| Daylight | Light | Night | Lime | Soft | Lift and shadow |
| Minimal Mono | Dark | None | Lime | Line | Morphing dot |
| Neo Mirai | Dark | None | Gold | Cut | Horizon · sunrise · agenda rail |
| Lab | Dark | None | Sky | Split | Split-flap · scan line |
| Fern | Dark ground, paper look | None | Sage | Soft | Leaf light · raked arcs |
| Velvet | Dark | Linen | Orchid | Stitched | Relit · slow reveal |
| Linen | Light | Velvet | Orchid | Stitched | Leaf light · linen grain |
| Phosphor | Dark | None | Green | Screen | Raster · warm-up |
| Constellation | Dark | None | Violet | Glass | Slow drift · starlight |
| Sticker | Light | None | Pink | Sticker | Die-cut · halftone |
| Volt Brutal | Dark | Volt Paper | Chartreuse | Block | Signal block · grid |
| Volt Paper | Light | Volt Brutal | Chartreuse | Block | Signal block · grid |
| Swiss Signal | Light | Swiss Carbon | Emerald | Ruled | Crosshair · drafting grid |
| Swiss Carbon | Dark | Swiss Signal | Emerald | Ruled | Crosshair · drafting grid |
| Prism | Dark | Quartz | Ultraviolet | Glass | Caustic facets · reveal |
| Quartz | Light | Prism | Ultraviolet | Glass | Caustic facets · reveal |
| Omarchy | Dark | None | Mint | Outlined | Focus card · alert cards |
| Clawdius | Dark | Clawdius Light | Tide green | Outlined | Moments · limits · three looks |
| Clawdius Light | Light | Clawdius | Tide green | Outlined | Moments · limits · three looks |

Neo Mirai uses two fonts that come with lazyNotch, Chakra Petch and Azeret Mono. Phosphor, Constellation, Sticker, Volt Brutal, Swiss Signal and Prism also bring a character of their own: Sprite, Triangle, Flower, Signal block, Swiss mark and Facet. Volt Paper, Swiss Carbon and Quartz reuse their twin’s character. Omarchy brings the Orb face, and Clawdius and Clawdius Light a pixel crab.

## Cards, sizes and windows {#layouts}

Every page of the panel sits on two cards: the main one holds what the page is about, and a narrower one beside it holds what supports it, such as your tasks beside today’s events. Each theme makes its cards from its own material, for example glass, stitched cloth or a ruled line.

You choose how big the panel is, in **Settings › Appearance › Panel size** or under [Mix your own](#mix). Step through the sizes with minus and plus:

| Size | Width | Page names | Cards |
| --- | --- | --- | --- |
| **Normal** | 402 points | Icons; only the open page has its name | One under the other |
| **Expanded** | 580 points | Icons with names | Side by side |
| **Large** | 780 points | Icons with names | Side by side, with more room |

**Theme’s own** is the default: Expanded for most themes, Large for Clawdius. A size you choose stays when you change theme, and a theme you save remembers its size. Where the names don’t fit, such as in a long language, the tabs show icons.

A theme also chooses the window, which decides the first page. An agent that needs you always comes first, and you answer its requests the usual way.

- **Focus card** shows one agent on a card: its last step, what it is doing now and its task. The other agents are beside it; click one to see it on the card. Thin lines below show its context and your tightest usage limit. Most themes use it.
- **Moments**, from Clawdius, shows one moment at a time: a request, a finished reply, or an agent at work with its last three steps. Small creatures stand for the other agents, and a **Limits** card shows your usage. It has three looks: **Soft**, **Compact** and **Dense**.
- **Classic** is the panel without cards: one column that lists every agent. Pick it under Mix your own.

Omarchy and both Clawdius also turn on [alert cards](/lazynotch/docs/alerts.html#cards), unless you switched those off yourself. In Omarchy, the right side of the closed notch shows up to four other agents, unless you chose something else there.

Omarchy is inspired by [omarchy-agent-notch](https://github.com/GNSB/omarchy-agent-notch) and Clawdius by [omarchy-clawdius](https://github.com/cybercivizen/omarchy-clawdius). lazyNotch is not affiliated with either.

## The store {#store}

**Browse**, beside **Presets**, shows the themes in the [store on GitHub](https://github.com/harshaanNihal/lazynotch-store). lazyNotch looks there only when you open that page, or add or update a theme.

- **Add** puts a theme on your Mac, with its dark or light twin. It then shows under **Presets** too.
- **Use** switches to it.
- **Update** appears when the store has a newer version.
- **Remove** takes it off your Mac. If you were using it, lazyNotch goes back to Night. A theme you mixed from it comes back when you add it again.

If the store can’t be reached, Browse shows the themes that lazyNotch already knows, and you can add those offline.

lazyNotch checks every file against the fingerprint in the store’s list and refuses one that doesn’t match. A theme holds colours and settings, never code.

If you used one of the themes that moved to the store, or mixed your own from one, the update keeps it for you.

### From a terminal {#command}

Install the `lazynotch` command under **Settings › General**. Then:

| Command | What it does |
| --- | --- |
| `lazynotch theme list` | Themes on this Mac |
| `lazynotch theme search dark` | Themes in the store |
| `lazynotch theme add fern` | Adds one. A folder or an https link works too. |
| `lazynotch theme use fern` | Switches to it |
| `lazynotch theme update` | Updates the store’s themes |
| `lazynotch theme remove fern` | Takes it off this Mac |

## What a theme is {#what-a-theme-is}

A theme, also called a pack, is a whole look for the panel and the notch: window, cards, background, mascot, colours, type, corners, motion and glow. Night is the default when nothing is stored.

## Choose a theme {#choose}

1. Open the panel and choose **Settings › Appearance › Theme**.
2. Click a card in the gallery. The selected card shows a check mark.
Each card is a live preview: three creatures (working, needs you, idle), a sample row on the theme’s own card, the theme name and what its cards are made of. Themes you saved come first.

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
| Window | Focus card, Moments or Classic. Moments also has a **Look**: Soft, Compact or Dense. |
| Size | Normal, Expanded or Large, or the theme’s own. |
| Card style | What the cards are made of: Soft, Outlined, Line, Ruled, Block, Screen, Glass, Stitched, Cut, Sticker or Split. |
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
