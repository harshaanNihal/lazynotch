---
title: "Build a theme"
description: "Make a theme from one JSON file, check it, and send it to the store."
---

Make a theme from one JSON file, check it, and send it to the store.

<dl class="glance">
<div><dt>What you write</dt><dd>One <code>theme.json</code>. Three colours are enough to start.</dd></div>
<div><dt>Rebuild</dt><dd>Not needed. A theme is data, and it can’t hold code.</dd></div>
<div><dt>What you need</dt><dd>lazyNotch, and its command from <strong>Settings › General</strong>.</dd></div>
<div><dt>Easy to miss</dt><dd>Amber always means an agent needs you, so a theme can’t use it for anything else.</dd></div>
</dl>

## The path {#path}

```sh title="Terminal"
lazynotch theme new ember
lazynotch theme add ./ember
lazynotch theme use ember
lazynotch theme check ember
```

1. `new` writes `ember/theme.json` in the folder you are in.
2. `add` puts a copy in lazyNotch, and `use` switches to it.
3. Change the file, then run `add` again to see the change. lazyNotch redraws at once.
4. `check` runs the same checks as the store and names what to fix.

## The file {#fields}

<span id="scaffold"></span><span id="code-backed"></span><span id="strings-fonts"></span>This is a whole theme. The table lists every other field.

```json title="ember/theme.json"
{
  "format": 1,
  "id": "ember",
  "name": "Ember",
  "version": "1.0.0",
  "author": "Your name",
  "licence": "MIT",
  "about": "A low fire",
  "scheme": "dark",
  "colours": {
    "ground": "#101418",
    "ink": "#e8edf2",
    "alive": "#7cc7e8"
  },
  "font": { "design": "system" },
  "corners": "round",
  "motion": "calm",
  "glow": "soft",
  "background": "plain",
  "cards": "soft"
}
```

| Field | Needed | What it takes |
| --- | --- | --- |
| `format` | Yes | `1` |
| `id` | Yes | Small letters, digits and dashes. It can’t be the id of a theme that comes with lazyNotch. |
| `name` | Yes | 1 to 30 characters |
| `version` | Yes | Three numbers, such as `1.0.0` |
| `author`, `licence` | Yes | Text. The store needs both filled in. |
| `scheme` | Yes | `dark` or `light` |
| `colours` | Yes | See [Colours](#colours) |
| `about` | No | One line about the theme |
| `twin` | No | The id of its dark or light counterpart |
| `font` | No | `design`: `rounded`, `system`, `serif` or `mono`. `family`: a font by name. `data`: a font for times and costs. `titles`: `true` puts page titles in the same font. |
| `avatar` | No | `glow`, `orb`, `monogram`, `dot` or `sunDisc` |
| `creature` | No | `triangle`, `sprite`, `diamond`, `flower`, `cross` or `block`, instead of a face |
| `corners` | No | `round`, `soft` or `square` |
| `motion` | No | `lively`, `calm` or `still` |
| `glow` | No | `off`, `soft` or `bright` |
| `background` | No | `plain`, `paper`, `stars`, `grid`, `blocks`, `dots`, `glass`, `horizon` or `scan` |
| `image` | No | A picture beside `theme.json`, instead of `background`. JPEG, PNG or HEIC, 2 MB at most. |
| `backgroundStrength` | No | How strongly the background shows, from `0.05` to `1` |
| `cards` | No | `soft`, `outline`, `line`, `rule`, `block`, `screen`, `glass`, `stitched`, `cut`, `sticker` or `split` |
| `frame` | No | A border round cards: `stroke`, `opacity`, `usesInk` and `shadow` |
| `fonts` | No | Font files beside `theme.json`, 1 MB each at most. Only used in a theme from the store. |
| `link` | No | An https page about the theme |

The themes in the [store](https://github.com/harshaanNihal/lazynotch-store/tree/main/themes) are good examples to start from.

## Colours {#colours}

`ground`, `ink` and `alive` are needed. lazyNotch works out the rest, and keeps small text readable as it does. Set any of these to choose it yourself:

| Colour | Where it shows |
| --- | --- |
| `ground` | Behind everything below the black band |
| `well` | Cards and selections |
| `ink`, `inkSecondary`, `inkDimText` | Text, from strongest to faintest |
| `inkDim`, `slate` | Shapes: resting and sleeping agents |
| `alive`, `aliveInk` | A working agent, and the same colour as text |
| `needsYouInk` | The text form of amber, for light themes. Dark themes ignore it. |
| `fault` | Something failed |
| `avatarRing` | A thin ring round faces |

The black band under the notch and the providers’ own colours can’t be changed.

## Contrast {#contrast}

<span id="register"></span><span id="tests"></span>
Text needs 4.5:1 against the ground and the well, and against every pixel of the background. If `check` says a background makes text hard to read, lower `backgroundStrength`.

When someone picks another background for your theme, lazyNotch fades it to keep the text readable.

## Light and dark pairs {#twins}

Make two themes, one `dark` and one `light`, and put each one’s id in the other’s `twin`. **Match system appearance** then switches between them. Adding one from the store adds both.

## Send it to the store {#store}

<span id="checklist"></span><span id="stills"></span><span id="existing"></span>A pull request puts it in front of everyone.

1. Fork [lazynotch-store](https://github.com/harshaanNihal/lazynotch-store).
2. Copy your folder into `themes/`. The folder’s name must be the theme’s id.
3. Open a pull request. The checks run by themselves, and a person reviews it.

A font needs its licence text beside it, as a `.txt` file. When you change a theme later, raise its `version`, so that people who have it are offered the update.

You can also share a theme without the store. Anyone can add it from a link to its folder:

```sh title="Terminal"
lazynotch theme add https://github.com/you/your-repo/tree/main/ember
```

A theme from a link or a folder can’t bring fonts, because a broken font file can harm the app that opens it.
