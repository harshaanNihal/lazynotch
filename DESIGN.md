---
name: lazyNotch
description: A small glowing flock of agent creatures living in the notch at night.
colors:
  notch-black: "#000000"
  night-field: "#0a0d1a"
  night-lift: "#141a33"
  night-well: "#161c36"
  firefly-lime: "#e9f7a1"
  needs-you-amber: "#ffb454"
  dusk-slate: "#6d7499"
  dusk-slate-text: "#7e84a5"
  deep-slate: "#3a4266"
  moon-ink: "#e6e8f2"
  mist-ink: "#9ea6c7"
  fault-red: "#ff4d4d"
  glacier: "#8fbeff"
  daylight-link: "#0b6572"
typography:
  headline:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "20px"
    fontWeight: 600
  machine:
    fontFamily: "SF Mono, ui-monospace, Menlo, monospace"
    fontSize: "12px"
    fontWeight: 400
  kicker:
    fontFamily: "SF Pro Rounded, -apple-system, system-ui, sans-serif"
    fontSize: "10px"
    fontWeight: 600
    letterSpacing: "0.09em"
  title:
    fontFamily: "SF Pro Rounded, -apple-system, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 600
  body:
    fontFamily: "SF Pro Rounded, -apple-system, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 400
  body-secondary:
    fontFamily: "SF Pro Rounded, -apple-system, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 400
  label:
    fontFamily: "SF Pro Rounded, -apple-system, system-ui, sans-serif"
    fontSize: "11px"
    fontWeight: 600
  caption:
    fontFamily: "SF Pro Rounded, -apple-system, system-ui, sans-serif"
    fontSize: "10px"
    fontWeight: 400
    fontFeature: "tnum"
  figure:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "34px"
    fontWeight: 600
    fontFeature: "tnum"
rounded:
  well: "6px"
  pill: "9999px"
spacing:
  hair: "2px"
  xs: "4px"
  sm: "6px"
  md: "8px"
  lg: "10px"
  xl: "12px"
components:
  quiet-tab:
    textColor: "{colors.mist-ink}"
    typography: "{typography.label}"
    padding: "5px 0"
  quiet-tab-selected:
    textColor: "{colors.moon-ink}"
    typography: "{typography.label}"
    padding: "5px 0"
  text-action:
    textColor: "{colors.moon-ink}"
    typography: "{typography.body-secondary}"
  text-action-quiet:
    textColor: "{colors.mist-ink}"
    typography: "{typography.body-secondary}"
  text-action-alive:
    textColor: "{colors.firefly-lime}"
    typography: "{typography.body-secondary}"
  text-action-needs-you:
    textColor: "{colors.needs-you-amber}"
    typography: "{typography.body-secondary}"
  text-action-destructive:
    textColor: "{colors.fault-red}"
    typography: "{typography.body-secondary}"
  flock-name-well-selected:
    backgroundColor: "{colors.night-well}"
    textColor: "{colors.moon-ink}"
    typography: "{typography.label}"
    rounded: "{rounded.well}"
    padding: "2px 6px"
  glow-pet-working:
    backgroundColor: "{colors.firefly-lime}"
    size: "22px"
  glow-pet-needs-you:
    backgroundColor: "{colors.needs-you-amber}"
    size: "34px"
  glow-pet-idle:
    backgroundColor: "{colors.dusk-slate}"
    size: "22px"
  feed-bullet-running:
    backgroundColor: "{colors.firefly-lime}"
    rounded: "{rounded.pill}"
    size: "5px"
---

# Design System: lazyNotch

The sections below describe the **Night pack**, the default theme. Other packs follow the Theme contract at the end.

## Overview

**Creative North Star: "The Firefly Jar"**

Your agents are a small flock of your own creatures living in the notch at night. The hardware notch continues as a pure black band, then the panel falls into a deep blue night field. Against that dark, state is carried by light: a creature glows lime and breathes while it works, dims and closes its eyes when it rests, and turns amber, grows, rises and bobs when it needs you. The grey-card-plus-status-dot list this category defaults to is not used here; the creature's glow, posture and eyes are the status.

The system is calm by default and spends attention on one thing only. Text is tinted toward the night (moon and mist inks, never neutral grey), surfaces separate by tone rather than borders, and the chrome type is SF Pro Rounded, so it shares the creatures' soft silhouette; each page gets a New York headline (Lab and Neo Mirai set it in their own face) and machine text sets in SF Mono. Density is that of a glance surface: a 450pt panel, 10 to 13pt type, short rows.

**Key Characteristics:**
- Pure black band under the notch fading into a night-blue field.
- One creature per agent session; mood is colour, glow, eyes and height.
- Lime means alive in Night; each pack names its own alive colour. Amber means needs you, slate means resting or done.
- Rounded for UI, New York for page headlines, SF Mono for machine text; tabular numerals for times and costs (a pack's data face, Azeret Mono in Neo Mirai, where it has one).
- Depth is glow, not elevation.

## Colors

A night palette: near-black blues for ground, two light sources (lime and amber), slate for everything at rest.

### Primary
- **Firefly Lime** (firefly-lime): the colour of a live agent. Working creatures, running-tool bullets in the feed, and the usage meter below 50%.

### Secondary
- **Needs-You Amber** (needs-you-amber): reserved for an agent blocked on the owner. The needs-you creature, its "!" badge, its name in the flock, and the guide-word summary while anything needs you.

### Neutral
- **Notch Black** (notch-black): the band that continues the hardware notch, the closed ears, and the top 8% of the expanded panel.
- **Night Field** (night-field): the panel ground; also the ink of creature eyes and of the "!" glyph.
- **Night Lift** (night-lift): the faint lift under the notch where the black band gives way (20% down the panel gradient).
- **Night Well** (night-well): selected flock name, hover rows, the `well` hover of a text action; at 50% opacity, subtle row backgrounds.
- **Dusk Slate** (dusk-slate): idle creatures, completed-tool bullets, overflow count. Decoration only; it is below 4.5:1 on the field.
- **Dusk Slate Text** (dusk-slate-text): the same hue lifted to 4.5:1 or more on both the field and the wells. Dimmed small text, hints, chevrons. Other packs carry their own equivalent; `ThemeTests` checks every pack.
- **Deep Slate** (deep-slate): asleep creatures; the flock baseline at 50% opacity.
- **Moon Ink** (moon-ink): primary text.
- **Mist Ink** (mist-ink): secondary text, unselected tabs, kickers, machine text, the non-amber summary, and Auto-mode indicators.
- **Fault Red** (fault-red): failed tools, usage at 90% or more (`ThemePalette.usageCriticalPercent`, the one red threshold for rows, strip, hero and ring), the reason text on a dangerous permission request, and destructive buttons (Remove all hooks, Uninstall everything). Errors and destructive actions only.

### Named Rules
**The One Amber Rule.** Amber means exactly one thing: an agent needs you. No warning, mode, setting or progress state may borrow it or a near-amber hue. Needs-you is #ffb454 in every pack (Daylight keeps that fill and darkens only its text ink, to #8c5902), and Customize refuses any status colour pick within 25 degrees of it (`hueClashDegrees`).

**The Readable Tone Rule.** Every pack re-tunes its secondary text tones (modes, git, chips, links) for its own ground: a share of the pack's ink is mixed in, then each tone is lifted, or deepened on a light pack, until it holds 4.5:1 on both the ground and the well (`tunedSecondaryTones`, `minimumTextContrast`). Daylight's link is dark teal #0b6572 (daylight-link). The Glacier accent is #8fbeff (glacier), 26 degrees clear of Antigravity teal.

**The Night Ink Rule.** Text and wells are tinted toward the night field. Pure white and neutral greys are off-system.

**The Black Band Rule.** The top of every notch surface is pure black (#000000) so it reads as the hardware notch continuing; the night field starts below it.

**The Provider Brand Rule.** Usage charts and provider dots use each provider's brand colour, the same in every theme: Claude orange, Codex blue, Devin yellow, Antigravity Google teal #4FC3D7 (owner decisions, 2026-12-04). They appear only in usage charts, stats and provider dots, never as a state, so they don't compete with amber. Never change them in a polish pass.

**Chart colours** (Settings > Appearance > Theme > Mix your own > Colours) are the one place a user can recolour a series. Brand is the default and keeps the provider colours above. Moon & teal and Custom change only chart series, never provider dots, and Custom takes any hex per series. Devin's brand colour is yellow; seafoam #5bd19a is only its Moon & teal option. Chart colours are a user setting, so this does not break the rule above; a polish pass still leaves Brand alone.

## Typography

**Display Font:** New York (system `.serif` design), semibold, page headlines only.
**Body Font:** SF Pro Rounded (system `.rounded` design; falls back to SF Pro).
**Machine Font:** SF Mono (system `.monospaced` design).
**Data Font:** a pack's tabular face where it has one (Azeret Mono in Neo Mirai, because Chakra Petch has no tabular figures); elsewhere the pack's face with monospaced digits.

**Character:** Rounded for UI, serif for headlines, mono for machine text. The rounding echoes the creatures, so the chrome never looks like a terminal or a dashboard; the serif gives each page a masthead.

### Hierarchy
- **Display / Headline** (New York 600, 20pt): page headlines only (`panelHeadline()`, `PanelHeadline`), Moon Ink, or Needs-You Amber while agents need you (the Fleet headline). Lab and Neo Mirai set it in the pack's own face (SF Mono, Chakra Petch SemiBold) through `ThemeTypography.headlineFollowsPack`, and a Font override in Customize sets the same flag in any pack; the other packs keep New York.
- **Figure** (New York 600, tabular): the 34pt hero figure (`panelFigure()`: the Usage percentage, the Focus clock) and the 19pt stat value (`panelFigure(.figureStat, size:)`, fitted down to its column). Figures pass an explicit serif design, so they stay New York in every pack.
- **Axis label** (rounded 500, 10pt, tabular, Dim Ink, no case change): every chart and strip axis (`panelAxisLabel()`). Any `panelFont(..., tabular: true)` that follows the pack, as this does, takes the pack's data face (Azeret Mono in Neo Mirai).
- **Icon** (`panelIcon(size:weight:)`): every SF Symbol takes its size from this role, scaled by the panel scale, in the system face rather than the pack's font.
- **Machine** (SF Mono 400, 12pt): paths, commands, branches and file names (`panelMachineText()`), Mist Ink.
- **Kicker** (rounded 600, 10pt, uppercase, tracked about 0.09em): small section labels (`panelKicker()`), Mist Ink, or amber only when it means "needs you". Data-bearing kickers use `PanelKickerLine`: the word part is uppercase, the detail ("0m", "13h", "6d ago") keeps its case, semibold 10, tracked 0.9pt, tabular.
- **Title** (600, 13pt): helper names and row heads in the activity feed.
- **Body** (400, 13pt): message text, yours and the agent's.
- **Body Secondary** (400, 12pt): tool descriptions (italic, dimmed), status words such as Completed and Failed.
- **Label** (600, 11pt; summary at 500): tab labels (12pt when regular), creature names, overflow count, guide-word summary.
- **Caption** (400, 10pt, tabular numerals): creature status line ("busy · 12m").

All sizes scale by 1.125 when the panel is enlarged. Counts are digits, never spelled out. Chakra Petch ships Light, Regular, Medium and SemiBold.

### Named Rules
**The Needs-You Headline Rule.** The Fleet headline is Needs-You Amber only while agents need you (`headlineNeedsYou`); otherwise it is Moon Ink. Kickers follow the same switch.

**The Lowercase Duration Rule.** Durations stay lowercase inside kickers ("0m", "13h", "6d ago"), so a unit never reads as millions or months. Set the word part in the kicker and the duration as `PanelKickerLine` detail.

**The Tabular Time Rule.** Any time, duration, count or cost uses monospaced digits so values do not jitter as they tick.

## Layout

Every page of the open panel sits on cards (`CardSplit`, see **Cards and sizes**). The rest of this section describes **Classic**, the one-column layout without cards, which Mix your own still offers.

**Cards and sizes.** A page is one main card, what the page is about, and one narrower side card for what supports it. `PanelSize` is a single choice for every theme: Normal (402pt, cards stacked, only the open tab has its name), Expanded (580pt, a 172pt side) and Large (780pt, a 220pt side); until the user picks one, the layout decides. A panel is as tall as its content up to 426pt, then the page scrolls as a whole; only lists, conversations and editors fill the height (`fills`). Settings keeps its menu as a leading side card, and drops it at Normal. The tab row (`CardTabRow`) names every tab where all names fit and otherwise shows icons; its trailing end says who needs you, in amber, with that agent's creature. Card padding is 15pt (side 13pt), the gap 12pt, the page inset 22pt. One headline per card; no kicker above it.

**Materials.** What cards are made of belongs to the theme (`CardMaterial`): soft fill, outlined, line, ruled, block, screen, glass, stitched, cut corners, sticker, split. A new theme picks one of these. Small-text inks are lifted until they hold 4.5:1 on the material, lit from below or not (`CardMaterial.legible`, measured for every theme with every material by `CardLayoutTests`). A ruled card has no side padding, so its text lines up with its rule.

In Classic the expanded panel is 450 by 450pt with a 48pt content inset, sitting under a roughly 185pt notch; the closed state has only the two ears beside the notch, each holding one creature or the usage ring at 15pt and each growing outward on its own side for what it carries (see Ear Creature); the hardware notch itself never moves. Inside the panel the order is fixed: header buttons around the notch, then one tab row (`PanelPageTabs`: a single top-size `QuietTabs` row of Fleet, Day, Music, Screens and Rewrite at left; Rewrite is named Dispatch when only Dispatch is on), then on Fleet the Fleet masthead, then the flock strip, then the selected agent's feed or permission request. The tab row is always first and sits at the same position and size on every page. The Fleet masthead sits under the tabs at the top of the Fleet content: the serif headline on the left ("N agents need you", amber only while agents need you) and, when read-only requests wait, `ApproveAllSafeButton` ("Approve N read-only" with its ⇧⌘↩ key chip) on the right. The tab row's trailing slot holds the guide words on every page, amber only while something needs you, and hides on Fleet while the Fleet headline shows.

The flock strip places up to five creatures on one shared baseline, each in a column up to 96pt wide, and pages beyond that: pagination dots appear under the strip, the active page is a capsule that stretches between dots, and a hidden page holding a needs-you creature gets an amber ring on its dot. Names appear only when there is more than one session; a single session's name already heads the feed. Classic panels separate by space and kickers: no cards, wells or card grids. The one allowed card grid is the theme gallery in Settings, because each card is a live preview of its pack. Every hit target is at least 24pt (`24 * panelScale`) in its short side; small glyphs widen their hit area to reach it. Spacing steps are small: 2, 4, 6, 8, 10, 12pt, scaled by the panel scale.

**Open conversation.** While a session's feed shows (one picked from the strip, or the only session there is), the feed gets the height: about 240pt of the 450pt panel. The masthead headline steps aside and the tab row's guide words say who needs you; the masthead keeps only "Approve N read-only" and the hook banner, when there is one. The flock strip becomes one 24pt line of 14pt creatures with their names (`FlockStrip(compact:)`), needs-you first, scrolled to the selected one, with its edges faded where more are hidden. The session header is one line: serif title, kicker, context ring, mode. A second line holds the branch, pull request, helpers and uncommitted changes, and exists only when one of them does. The Fleet overview keeps the headline and the full strip.

**Shared left edge.** Fleet, Music and the page tab labels start at one content inset: 22pt, `PanelMetrics.contentInset`, scaled by the panel scale (`.panelContentInset()` applies it to any view). The tab labels already sat there (12pt shell padding plus 10pt top-tab padding), so the tab row did not move. The flock strip, banners and usage footer keep their own 12pt padding; the other pages adopt the inset in their own passes.

## Elevation & Depth

Surfaces are flat and separate by tone: black band, night field, night well. A card's edge, shadow or shine comes from its theme's material and nowhere else. The night fade is halved: the lighter band under the black band is pulled halfway back toward the mid tone (`ThemePalette.fadeLiftSoftening` = 0.5), so Night Lift shows at half strength in the gradient. The only lift is light. A creature casts a soft coloured glow in its own mood colour, offset downward (radius 0.45 by size, y offset 0.14 by size), whose opacity pulses with its mood (`GlowStyle.opacity(lo:hi:wave:)`). The expanded panel itself carries a plain black drop shadow (70% opacity, 6pt radius) to sit above the desktop.

### Named Rules
**The Offset Glow Rule.** Glow is a soft shadow offset below the creature in the creature's own colour. Never a halo ring, never an outline, never a glow on chrome. One exception, the **wake glow**: once per launch the closed notch blooms the pack's alive colour from beneath (Firefly Lime in Night, orchid in Velvet; an Accent or Alive pick changes it too) (two blurred strokes of its outline, outside only, fading out toward the menu bar), 0.6 s in, 1.2 s held, 1.2 s out; skipped under Reduce Motion. No other colour, never on the expanded panel. Like every motion it is also skipped under the Still motion style, and in packs whose glow is off.

The **edge glow** is the second exception, opt-in and off by default, with a live preview in Settings. It has three areas, combinable: Notch only, which hugs the visible closed notch shape including the ears; Top bar, which runs along the menu-bar edge and fades toward the corners; and Whole screen. Ten presets set the colour (`EdgeGlowPreset`, with their raw colours in `Theme/EdgeGlowPalette.swift`), Mood (the default, which takes the theme's alive colour), Firefly, Accent spectrum (the five accents), Intelligence (the community Apple Intelligence set with its orange swapped for cyan, so amber stays needs-you's), Aurora, Ocean, Glacier, Orchid, Mono and Night sky. The colour travels along the edge and never rotates. Needs-you is always amber and failure is always fault red, in every preset.

The glow is four stacked layers that pour out from the notch and then fade over 1.2s; Short runs about 2.25s and Long about 3.3s. Under Reduce Motion or Still it fades in place, weighted toward the notch. Bursts are rate-limited so they never cut each other off, and Focus holds it except for needs-you. Settings > Alerts holds the edge glow controls: triggers, areas, preset, intensity, thickness, duration and screens. With Hide in fullscreen apps on and a fullscreen window in front, only needs-you still glows; finishes and failures stay out of fullscreen.

**The Length Is Time Rule.** A small capsule on the baseline under each creature grows from 8 to 38pt over a session's first two hours, in its mood colour at 35%. Its length always means time. When the agent keeps a todo list and every step can have at least 2pt, the capsule splits into one segment per step at the same total length: done steps solid, steps still to come a 1pt line, and the current step breathing with the working creature (held still under Reduce Motion and Still).

## Shapes

Everything is soft. Creatures are continuous-corner rounded rectangles (corner radius 0.46 by size, height 0.86 by width) with two capsule eyes in night field; closed eyes collapse to a 1pt line. Bullets are circles; tabs are text with an underline, not capsules. The selected flock name sits in a 6pt continuous-corner well. The panel clips to the notch's own curved outline. Hard corners and hairline borders around content do not appear; the single 1pt flock baseline is the only rule line. A pack may draw its own creature in place of these (Sprite, Triangle, Flower): the host still supplies its colours, badge, bob and glow, and its moods must differ by shape. A pack backdrop may draw texture under content; it is not a rule line, and it is off under Increase Contrast.

## Components

### Navigation (Quiet Tabs)
- **Shape:** left-aligned semibold rounded text, 12pt regular or 11pt compact and top; gaps of 18pt (regular), 14pt (compact), 2pt with 10pt padding (top). No capsule, no fill.
- **Default:** Mist Ink label. **Hover / Selected:** Moon Ink label.
- **Selected:** a 2pt Moon Ink underline that slides between tabs with `Motion.select` (matched geometry); instant under Reduce Motion. Tabs squash on press and take the shared focus ring (see Text Action).
- **Extras:** an optional 5pt lime dot after the title, announced as "new"; a dragged file dwelling 400ms on a spring-open tab opens it, with a 1pt Mist Ink outline while targeted.
- **Trailing:** the tab row takes its own width and aligns left; the trailing slot takes the rest, so a fixed-size switch beside it still reaches the page margin. `compact` is for the secondary switches: Day's section switch, Focus's pickers and Screens' Grid / List switch.
- **Guide words:** right-aligned summary ("1 needs you · 2 busy") in Mist Ink, in the tab row's trailing slot, switching wholly to amber when anything needs you. Hidden on Fleet while the Fleet headline shows.
- **One row:** never stack a second underlined tab row under the main one. Second-level choices are compact switches in a masthead row, or pickers on one line.
- Disabled sections drop out of the row; if the open one is switched off, the panel falls back to Fleet.

### Text Action
Every action in the panel is `PanelTextAction` (`PanelPillButton` and `CapsuleButton` are deleted): semibold, no fill, no border, an optional leading SF Symbol at one point smaller. Sizes: regular 12, small 11, tiny 10, kicker (11, set as a kicker).
- **Roles:** normal (Moon Ink), quiet (Mist Ink, Moon Ink on hover; secondary actions), alive (Firefly Lime; the page's main action), destructive (Fault Red), needs-you (the theme's needs-you ink). Disabled is dimmed slate text.
- **Hover:** underline by default; `well` swaps it for a 24pt-tall Night Well fill (12pt continuous corners, 8pt side padding) where a row needs a target. Press squashes on the `press` spring (0.97 scale, 3.5% brighter) and hover brightens the label 5%. `machine: true` sets the title in SF Mono at the machine role, for paths and folder names. A `trailing` view slot holds a key chip, whose keycap radius is the `well` token (6pt).
- `PanelTextActionLabel` is the look alone, for labels a `Menu` owns.

**The Shared Focus Ring Rule.** Every button, text action and tab uses `PressableButtonStyle`, which draws keyboard focus as a 2pt ring (6pt continuous corners) in the panel's primary ink. On the black band the ring takes the band's own ink (`bandInk`, through the `onBand` environment value), so it stays visible in Daylight, whose panel ink is dark. A new control that skips the style has no focus ring and is wrong.

### Glow Pet (Signature)
One agent as a creature. Four moods:
- **Working:** Firefly Lime, eyes open, glow breathing between 25% and 85% on a 2.4s cycle.
- **Needs you:** Needs-You Amber, 34pt instead of 22pt, raised 6pt (it pops up on the `pop` spring when the mood changes, and back down when it clears), bobbing 2.5pt on a 1.2s cycle (lively; calm packs 1.8pt on 1.8s, Still does not bob), glow 55% to 95% on 1.6s, an amber "!" disc at the top-right corner with a 1pt arc that closes over the first five minutes of the wait (`BlockedArc.span`). After those five minutes the creature stops bobbing and the glow holds steady at 85% instead of breathing.
- **Idle (resting):** Dusk Slate, eyes closed, glow barely breathing (12% to 24%, 5s).
- **Asleep:** Deep Slate, eyes closed, glow fixed at 6%, no animation.
- Open eyes blink for 0.12s every 4.3s. With Reduce Motion, or when animation is paused, every creature holds a still pose.
- A session that is processing between tool calls reads as working, not idle.
- **Finished, not seen:** an interactive session whose turn ended while you were elsewhere keeps its creature awake and carries a 4pt tick (its feed's own tick, Mist Ink; the fault red cross if the turn failed) at the creature's top-right corner, on the closed notch's lead creature and roll-call dots and on the flock strip. Static, never amber, no sound. It clears when you open that session's feed, jump to its terminal, focus its Herdr pane or send a new prompt.

### Flock Strip
- Creatures on a shared 1pt baseline (Deep Slate, 50%) with their time capsule. Over an open conversation the strip is one compact line instead (see Layout).
- Under each: name (Label, Moon Ink, or amber when it needs you) and status caption (Mist Ink). The name is the project, numbered only when two sessions share it, and long names lose their middle.
- Clicking a creature selects its session; the selected one's name sits in a Night Well.

### Ear Creature
The closed notch shows one session's creature at 15pt in an ear, using the same moods, so "does anything need me?" is answered without opening. A session that needs you always leads, ahead of the latest or pinned one. By default the creature sits in the left ear and the usage ring in the right (the left slot defaults to Latest, the right to Ring). In the needs-you state (closed ears, variant A) the left ear holds the creature with the project name in amber beside it (Live Ears), plus an amber count (`EarCountLabel`) next to the waiting creature from two waiting agents, and the right ear holds the usage ring with its percentage; the right ear shows no status word, because the count and ring already say it. The percentage steps aside while a Live Ears readout shows (`EarLayout.visiblePercent(_, readoutShowing:)`). **A waiting agent borrows the left slot** (`EarModel.leftIsTemporary`): when no ear shows a waiting creature (neither slot is a creature, or a provider-pinned slot's own agent is calm while another provider's waits), the left slot draws the waiting agent's creature, and its count from two, until the request is answered. The borrowed slot reserves no ring percentage width.

The ears grow per side, outward and independently (`earGrowthLeft`, `earGrowthRight`): a side gains only what its count, percentage or roll call needs (`EarLayout.maxLabelGrowth` 40pt), and a Live Ears readout takes `EarLayout.minGrowth` 54pt to `maxGrowth` 104pt. **Roll call** (`RollCallDots`): with two or more sessions, the others sit at rest just outside the lead creature as 6pt dots in their mood colour, needs-you first, at most three (two dots and a "+N" past that); they step aside while a readout shows. In the ear the creature is the theme's own unless Appearance > Mascots > "Use in the notch" is on (off by default).

### Closed-Notch Island
The closed notch shows one mode at a time (`ClosedNotchMode.resolve`, `Views/Island/ClosedNotchMode.swift`). The priority is needs-you, then Focus (running or paused), then music that is playing, then the slots. Needs-you always wins. **Agents come ahead of music (and Focus):** needs-you steps the island aside, folding an open player (`afterNeedsYou`), and a current done or failed Live Ears readout returns `.slots` for its 4s dwell so the full ears show the agent's name and status word; the island returns afterwards and an open player is left alone. The two island modes respect their Appearance settings, "Show Now Playing in the notch" and "Show Focus in the notch", both on by default.
- **Music:** the album art (16pt, 3.5pt corners) sits in the left ear, and five synth bars (stepped at 8 fps) sit in the right. A thin progress line in the art's tint runs along the band's outline, showing elapsed time.
- **Focus:** the Focus creature (15pt) sits in the left ear, with the remaining time in the right. A lime line along the band drains as the run goes.
- Otherwise the ears show the creature (Ear Creature).

A direct click on the closed notch while music shows opens the compact island player (`PanelPresentation`: closed, island, full; `Extensions/Music/IslandPlayerView.swift`). With Expand on hover on, resting the pointer anywhere on the music band (the ears included, since they hold art and bars rather than buttons) opens the same player instead of the full panel; a click on a player the pointer opened keeps it and gives it the keyboard, and a second click on the notch closes it. Every other open shows the full panel, and the shortcut and automatic opens never take the island. The player is 360pt wide with 322pt of content (the width less the opened band's corner insets), the notch's height plus a 96pt body. It holds the 48pt art, inset 10pt like the scrubber and rising 14pt into the notch row beside the hardware notch, the title and artist (the title starts 2pt below the notch, where it can be seen; with Show lyrics on, the line being sung takes the artist's place in Band Ink and cross-fades, and the artist returns in instrumental gaps, so the player never changes size), the bars, a scrubber with elapsed and remaining times in 11pt mono (artist 12pt, "Open Music" 11pt), Prev / Play-Pause / Next, and two quiet links to the full panel at either end of the transport row: "Open Fleet" (left) and "Open Music" (right, the Music tab). While it has the keyboard, Space plays and pauses and Return opens Fleet.
- It closes on an outside click, on a click on the notch, on Esc, or after the pointer has been off the island for about 1s. Pinning stops the timeout.
- An agent that starts needing you collapses it to the needs-you ears (`afterNeedsYou`).

### Floating Panel
A pinned, open panel can detach from the notch (`NotchPanelManager.float()`): Float sits right of the pin, the three buttons 3pt apart from 4pt inside the panel's edge so Float clears the camera housing, and while floating the pin's slot becomes Dock (SF Symbols in `PanelHeaderButton`, no new colour). The panel keeps its size and draws as an evenly rounded rectangle, the opened shape's bottom radius on all four corners and no wider than the docked body (`FloatingPanelShape`), with the same shadow. The header and the black band sit 6pt lower than docked (`floatingHeadroom`), since no screen edge is above them. The window stops being a screen-wide strip: it is the panel plus 8pt above for the shadow (`windowTopInset`, the one top inset docked and floating), and it sits at the `.floating` level, above windows and below menus. The header's empty area drags it, across displays; `panelRect` stays the single truth in screen coordinates, clamped so its header stays in reach on a visible screen while the rest may hang off the edge (`DisplayPolicy.clampedFloatingRect`), after a drag, a display change or a scale change, and remembered under `floatingPanelOrigin`. The first float sits 24pt below the notch. The notch shows plain meanwhile (no ears; the edge glow treats it as closed). Outside clicks and hover never close it, Esc steps back but does not close it, and Close, Cmd-W and the toggle shortcut do; the next open is docked. Floating shrinks the window in place and slides it 0.3s; Reduce Motion and Still switch instantly.

### Feed Rows
The feed reads as a chat: you on the right, the agent on the left, tools quieter than both.
- **Your message** (`UserPromptBubbleView`): a right-aligned bubble in the pack's `promptBubbleFill` with `promptBubbleInk` text (Body, 13pt), 12pt continuous corners, always 40pt clear of the left edge. It wraps, shows ten lines while it is nearly alone in the feed and five after that, and opens to the full text. Scrolled down to a strip too thin to read, it fades out whole. Code, file names and links inside it take the bubble ink; links are underlined. Colours are the pack's own and are not in Customize.
- **Your answer** (`AnswerRowView`): an answer sent from the question card sits on the same side in a smaller Night Well bubble, each answer after its question's short label ("Folder: Ask again").
- **Agent reply** (`AssistantTextRowView`): plain Moon Ink text on the left, no bubble and no bullet (Neo Mirai keeps its rail marker), formatted the same closed and open. A closed reply shows about eight lines, the newest about thirteen, and fades out where it is cut, with its chevron there.
- **Waiting with no card:** the panel was not told what is wanted, so "Waiting…" is followed by "Answer in the terminal", which opens it.
- **Tool call** (`ActivityRowView`): one line, the name in 12pt medium Mist Ink and the command or path in SF Mono, dimmed. Read, Write, Edit, Grep and Glob drop the name because their text already says it. In an unbroken run of calls the newest two stay and the older ones fold into "N earlier tool calls", with failures counted in Fault Red; it opens on click. A running call never folds.
- **Bullet:** a 5pt lime circle while a tool runs. On success it becomes a slate tick, on failure a red cross, each drawing itself in over 0.25s when the change happens live (instant under Reduce Motion), so status reads by shape as well as colour.
- **Text:** paths show the home folder as ~ and truncate in the middle; "Failed" is Fault Red.
- **Expand:** truncated messages show a Mist Ink chevron that rotates 90 degrees (0.2s ease-in-out).

## Motion

Motion confirms a change and then gets out of the way. Three tokens in `Theme/Motion.swift` cover press, selection and the needs-you pop:
- **press** (interactive spring, 0.16s): buttons and tabs scale to 0.97 while held.
- **select** (spring, 0.32s): the tab well slide, toggles, rolling numbers, and chat insertions.
- **pop** (spring, 0.42s): the needs-you creature growing and rising.

Each token resolves from the pack's motion style. **Lively** (Night) overshoots slightly. **Calm** (Daylight, Minimal Mono, Neo Mirai, Lab, Fern) keeps the same timing with no overshoot. **Still** changes instantly. Numbers that change because of an event (cost, usage, counts) roll digit by digit. Clocks that tick do not roll.

### Named Rules
**The Reduce Motion Rule.** With Reduce Motion on, every token is instant: no scale, slide, bounce or blur. The panel opens and closes on a plain 0.15s ease with no spring and no content slide, page swaps crossfade, and spinners hold one frame.

**The Frame Budget Rule.** Idle glow 4 fps, working glow 12 fps, `SynthVisualizer` as Core Animation layers at 8 fps in the ears and 12 fps in the island (hard cap 12), and every animation timeline paused when not visible (`isAnimationPaused`: display asleep or panel occluded).

## Do's and Don'ts

### Do:
- **Do** carry agent state on the creature (colour, glow, eyes, size, height), not on a separate dot or badge row.
- **Do** keep the top of every notch surface pure black (#000000) and let the night field start below it.
- **Do** use Firefly Lime for anything alive or running and slate for anything resting or finished.
- **Do** use rounded for UI, serif for headlines, mono for machine text, with tabular numerals for times, counts and costs.
- **Do** separate content by space and kickers, and draw every action as `PanelTextAction`; keep every hit target at 24pt or more.
- **Do** keep a kicker only when it carries data: the Day dateline, Session meta and the Usage window. The owner waived the "kicker above a heading" ban for these (2026-12).
- **Do** hold creatures still under Reduce Motion.
- **Do** give every button `PressableButtonStyle` so it has the shared focus ring and hover feedback, and set SF Symbols with `panelIcon` and tabular text with `panelFont(..., tabular: true)` or `panelFigure`.
- **Do** use `ThemePalette.usageCriticalPercent` (90) for every red usage state.

### Don't:
- **Don't** use amber, or any near-amber, for anything other than an agent that needs you.
- **Don't** draw glow as a halo ring or outline; it is an offset soft shadow in the creature's colour.
- **Don't** use pure white or neutral grey text; use Moon Ink and Mist Ink.
- **Don't** separate panel content with borders, cards, wells or card grids; separate by space, kickers and tone. The message bubbles are the one filled shape in the feed, because the side and the fill are what say who is speaking. The theme gallery cards are the one allowed card grid, because they are live previews.
- **Don't** add an eyebrow that only restates its headline; the waiver covers data-bearing kickers only.
- **Don't** uppercase a duration or unit inside a kicker.
- **Don't** colour a status within 25 degrees of amber, in any pack or Customize pick.
- **Don't** bring back the grass island, or let a mascot change a mood colour, the amber, or the needs-you logic.

### Agent mascots
Optional creatures that replace the theme avatar for a session's agent (Settings > Appearance > Theme > Mix your own > Mascots). They are a part of the theme and are saved with a preset. "Show them in the closed notch" turns on with the first pick; while it is off, the 15pt closed-notch ear draws the theme creature, and the flock and the needs-you pop keep the mascots. All code lives in `lazynotch/lazynotch/Mascots/` with its own `Mascots.xcassets`, and `GlowPet` has one narrow hook, so it can become an add-on later. There are four slots, one per agent family: Claude, Codex, Devin and Antigravity (which also covers the agy, antigravity and gemini process names). Hooked and unhooked agents of one family share a slot.
- **Mapping:** Claude, Codex and Devin each default to their own pixel mascot from the original project; Antigravity defaults to the pixel Go gopher. Each provider can pick any of thirteen (those three, the pixel or 2-bit Go gopher, Ferris, Bot, Owl, the Orb, Cat, Dog and Hamster faces with ten accessories, and the Crab), any of the five theme avatar styles (drawn in the live palette, listed under "Simple shapes"), or "Theme's own". Credits are not shown in the app; they live in the README. Theme gallery cards and other previews with no session keep the theme avatar.
- **Emotion is local:** neutral, happy, elated, sad or sob is derived from tool failures, finished turns and blocked time already in the session (`MascotEmotion.derive`). No prompt text is analysed. It only picks the upstream sheet; it never changes the mood, colours or needs-you logic. The other mascots ignore it.
- **Needs you:** the upstream sheets use their amber "!" recolouring; every other mascot gets the creature's normal amber badge. A count above one still shows in the badge.
- **Motion:** upstream sheets play at 2 to 7 fps with their own bob; the 2-bit gopher blinks, Ferris scuttles, breathes or tilts; Bot and Owl animate their parts. Reduce Motion, the Still motion style, or a paused panel holds frame 0 with no bob. Sizes stay 15pt in the ear, 22pt in the flock, and the 34pt needs-you pop.

### Day
The Day page leads with a serif headline: the event on now, "Standup in N min" for an event under an hour away (`DayHeadline.countdownLimit`), the clock time beyond that, or "Nothing scheduled" / "Nothing more today". Below it the full-day timeline rail runs 00:00 to 24:00 (`DayStripLayout`, axis labels at 06, 12, 18, 24) and shows event capsules in slate or well, reminder ticks, and a lime now marker that moves each minute with its "now · HH:mm" label. All-day events never sit on the rail: they sit on an "All day" kicker line above it. Under the rail is one chronological list: past items dimmed, a now divider (`NowDividerRow`), then an "Anytime" group for untimed reminders. The rail is hidden without calendar access or timed items. Below today's list a Tomorrow section opens with a kicker ("TOMORROW · FRI, 11 DEC", localized date), then tomorrow's timed events in time order and its all-day events on one line; nothing shows when tomorrow is empty. The headline looks across midnight, so a 00:00 call 40 minutes away reads "Call in 40 min".

Day's three sections (Today, Focus, Notes) share one second-level control: a compact switch (`DaySectionSwitch`, `QuietTabs` compact) at the right end of each section's masthead row (`DayMasthead`), the same pattern as Screens' Grid / List. ⌘1/2/3 switch sections from anywhere on Day. The mastheads: Today is the dateline kicker plus the headline, which wraps to two lines first; Focus is a tally kicker ("2 sessions today") plus a headline that states the run ("Focusing until 14:36", "Paused with 12:40 left"), with no status word under the clock; Notes is a "Notes" masthead. Focus's kind and length pickers share one compact line under its masthead.

### Screens
Screens (`ClipsView`) has a Grid / List switch, `QuietTabs` compact, defaulting to List. The grid is 3 columns of flexible items at 12pt spacing; the list is one row per screen. This is a content grid of the user's own captures, not a card grid: tiles carry no fill or border.

### Music
The tab order is Fleet, Day, Music, Screens, Rewrite (Music is hidden when its section is off; `visibleTabs` in `Views/PanelPageTabs.swift`). The Music page (`Views/Music/MusicView.swift`) is one player over a living cover. A softly blurred, toned copy of the album art (`MusicBackdrop`, `Services/NowPlaying/ArtworkCache.swift`) fills the top of the page and fades into the night field. It is one small bitmap made once per track on a background queue, with the blur, the darkening, a scrim and the edge fade baked in, so nothing re-renders live. Warm hues are desaturated so it never reads as amber, and its luminance is bounded by the theme's inks so text keeps 4.5:1 over it (a light theme gets a lightened wash instead). Paused, the backdrop dims; with nothing playing there is no backdrop. Over it, top-aligned: 96pt sharp art, then the kicker ("Now Playing · Chrome" or "Paused · Chrome"), the title in a 26pt serif, and the artist in Mist Ink. Below sit the full-width scrubber (the art's tint; the arrow keys seek 10 seconds when it has focus), the elapsed and remaining times in 11pt SF Mono with tabular digits, and Prev / Play-Pause / Next as text actions (`PanelTextAction`). With Show lyrics on (Settings › Extensions › Music, off by default) and synced lines found, a fixed 62pt block under the transport holds the line being sung (15pt medium, Ink, up to two lines; a dimmed ♪ in a gap) and the next line (12pt, dimmed), cross-fading on each change. Lyrics come from lrclib.net (`Extensions/Music/Lyrics.swift`), looked up once per track and only for Music and Spotify, never a browser's tab title. There are no bars on this page. At the bottom, only when there is another source to move to, one line reads "Playing in Chrome" with a quiet "Switch to Music" (or "Switch to Spotify", "Switch to system audio") text action. With nothing playing, the page shows "Nothing playing" in the serif headline, with a music note above it and a line that names Music, Spotify or a browser.

Every surface formats time with `MusicTime` ("1:05", "-2:30"), and decodes art through `ArtworkCache`, once per track and downsampled to the size drawn.

### Fleet Music Strip
While a track is loaded (`FleetMusicStrip`, `Views/Fleet/FleetMusicStrip.swift`), Fleet shows one quiet line above the feed: 18pt art, then "Title · Artist" in 12pt medium Mist Ink, then a small Play / Pause text action. Clicking the line opens the Music tab. It hides when the Music section is off or another page is open.

### Synth Visualizer
The bars (`SynthVisualizer`, `Views/Components/SynthVisualizer.swift`) are decoration. Heights come from seeded noise and a 2 Hz pulse, so no audio is analysed. The tint comes from the album art (`Services/NowPlaying/ArtworkTint.swift`). It picks the most saturated reasonably bright sample. Warm hues between 15 and 60 degrees move to blue (210), with their saturation capped at 0.35, so the tint never reads as amber. The result is then lifted toward white until it has at least 3:1 contrast against black. With no art, the tint is a theme ink. The bars are 5 (ears, 8 fps stepped) or 6 (island, 12 fps) wide, never faster than 12 fps, and freeze on one varied frame under Reduce Motion, the Still motion style, a paused animation switch, or when the track is paused (dimmed, never a flat row).

**The Never Amber Tint Rule.** The art tint may colour a scrubber, a progress line or the bars, but never amber or a near-amber hue. Warm album colours are moved to blue, not shown as they are.

### Live Ears
On by default (Settings > Alerts; someone who turned it off keeps it off). With the panel closed, a session that newly needs you or finishes widens the closed notch: its project name in the left ear, its status in the right ("needs you" in amber, "done" in Mist Ink, "failed" in Fault Red). Done and failed last 4s; needs-you lasts until it is answered, capped at 8s. Hover or opening the panel cancels it, and finishes stay silent during Focus. A working agent silent for the Quiet threshold (default 5 min, Settings > Alerts) gets one 4s "quiet 5m" word, or the running tool ("Bash 5m"), in Mist Ink: no sound, no glow, never amber. The width springs on `pop`; under Reduce Motion it snaps and the text fades.

### Usage Ring
The closed-notch ring shows the fullest fresh usage window across every enabled provider and account (Claude session or weekly, Codex, Devin, Antigravity), so a nearly spent weekly limit is never hidden behind a light session. Its tooltip names the window ("Claude weekly · 95% · resets Fri 11:09 · in 2d"). Settings > Appearance > Usage ring can limit it to one provider (`ringProvider`): it then shows that provider's fullest fresh window, and never another's. The panel footer's note still covers every provider. Usage detail opens with a one-line strip of each provider's tightest window. The Usage page's range tabs are 7d, 30d, Month and All time (`CostDashboardView`); 90d and Year stay valid saved ranges with no tab, and a saved one opens on the nearest tab shown. Usage is Firefly Lime (alive ink) below 50%, ink from 50% to 89%, and Fault Red from 90% (`usageCriticalPercent`).
When a session window's pace projection runs out before it resets, the label beside the ring reads the minutes left ("25m", then "1h") instead of the percent, and the tooltip adds "runs out in ~25m"; the ring's colour is unchanged, and the label returns to the percent once the pace eases or the window resets (`CollapsedRingLabel`).

### Plan Progress
When an agent keeps a todo list, its flock caption reads "2/4 · 12m" instead of "busy · 12m" and the feed's working line shows the current step. A plan-mode approval shows the plan itself in a 110pt scroll box above the options.

### Quiet Focus
"Agent finished" sounds are held while a focus run is running (not on a break or while paused; a pause keeps what was already held). The finished agents stack as small resting creatures in a line under the flock ("Focus · 3 finished"). Needs-you and permission requests always break through. When Focus ends, one sound plays and the line reads "3 finished while you focused" until clicked. A General setting turns it off. The wait reminder is the exception: a running Focus drops it rather than holding it (see Wait Reminder).

### Focus Page
The Focus page (`Planner/PlannerFocusView.swift`, `Planner/FocusTimer.swift`) has two parts.
- **Firefly dial:** a 94pt ring with one dot per minute of the run, around the creature. A focus dot is lime, a break dot is slate. Finished minutes fade (the last one to 38%, the one before to 18%) and then go dark in the well colour. The current minute pulses on a 1.8s cycle while the run goes. Idle, the dots show at 56%.
- **Session strip:** today's runs on a track from 09:00 to 18:00 (`FocusRiverLayout`, `Planner/FocusRiverLayout.swift`). The window widens to fit any session before or after those hours, rounded to the hour and clamped to the day. Focus segments are lime and breaks are slate. A running segment has a live growing edge that glows while it runs; idle, a now tick marks the time. Agents held during Focus (Quiet Focus) sit on a bank above the track as resting creatures. Axis labels show four times, and a legend reads "N focus · N break · N finished".

Lengths are 15, 25, 45 or 60 minutes, and a break is 5. Each run that is long enough to count is saved as a `FocusSessionRecord` (start, end, kind) under its own day key (`plannerFocusSessionHistory-<date>`), so the strip survives a relaunch.

### Wait Reminder
Off by default (Settings > Alerts). When an agent has been waiting for you for 3, 5 or 10 minutes (5 by default), it fires once for that wait: the needs-you glow, the notification sound, and an ear reminder. Each wait arms one timer that is cancelled when the agent stops waiting, so one wait never fires twice. A running Focus drops the reminder without replaying it later; a paused Focus does not block it.

### Settings Map
No settings page has an eyebrow above its headline (`SettingsPageHeader`; a count or tabs may share its line). Extensions is one list in three groups (In the panel, For your agents, Around the notch): icon tile, name, one line, gear when it has settings, switch; clicking a row opens its picture in place, one at a time. An extension without a picture of the app gets a small drawing (`ExtensionPicture`). Settings is a sidebar: General (Panel > Keyboard focus: "When I open it" by default, "Never" and "Always"; Always includes hover opens, Never refuses all, and automatic opens never take focus in any mode), Appearance (Theme with its mascots, ears, and fullscreen options; the notch's Show Now Playing toggle lives in Music settings and Show Focus in Day settings), Alerts (sounds, Focus, wait reminder, edge glow, live ears), Local services, Approvals, and What lazyNotch touches (privacy). Theme is pushed from Appearance, and Claude account pages open as pushed screens. Onboarding is the Setup view in the expanded panel.

### Agent Hours
A 7-day by 24-hour grid of dots, one row per local day. A lit dot is an hour with agent activity: firefly lime on dark packs, a deeper ink on light packs, growing in size and opacity with its share of the busiest hour. Empty hours are small dim slate dots. Hovering or pinning a cell draws its ring. The dots twinkle for ten seconds when a report lands, then hold still. Hours come from transcript timestamps: turns less than five minutes apart form one run, and a session never counts twice in the same hour.

### Permission Request
There is no card (variant A). A 2pt needs-you amber rule runs down the left edge with 12pt of leading padding, in place of a frame or fill. A tracked amber kicker heads it, with plain text on its right: "Read-only" in Firefly Lime for safe requests, the danger reason in Fault Red for dangerous ones, nothing for review. The command is the hero, SF Mono at 16pt (`QuestionPromptView`); other questions are prose. Yes and No are text actions in a list of rows, and a multi-option request is a vertical list of the options. A dangerous allow shows "Hold to allow" with an amber hold bar filling along the row (or "Needs a second click to allow" when motion is off) and never promises ⌘↩. Otherwise Yes is ⌘↩ and No is ⌘⌫. Key hints (⌘J for the terminal, ⇧⌘↩ for all read-only) show only when Show keys on request cards is on. A plan preview scrolls in a 110pt box above the options.

A question's option labels and descriptions wrap and show whole. Once the hook stops waiting (`HookInteractionRequest.responseWaitTimeout`), the card stays for reading until the agent moves on: it opens with "This can't be answered here anymore. Answer in the terminal." and an amber "Open terminal" (⌘J), lists every question at once with dim numbers, and offers no answers.

## Signature Moments
Each pack owns a few event-driven moments, chosen by the owner in the Signature Lab (2026-12-09). Creature moments are gated by avatar style (Relit for glow, split-flap and scan line for monogram, horizon and sunrise for sun disc, leaf light for orb); ground moments are gated by pack. Each gallery card names its pack's moments. All fall back to a still frame under Reduce Motion or the Still motion style.
- **Night:** Relit (answering an agent drops the creature and flares its glow once, cutting amber to lime at 175ms; its name and caption hold amber until the same cut); light under the door (with the panel closed, a new needs-you leaks amber under the notch beside that ear, 0.6s in, 1.2s held, 1.2s out); uncovering the jar (on open, glows come up needs-you first, then left to right, 60ms apart).
- **Daylight:** needs-you lift (the orb rises while a soft ink shadow stays on the baseline and widens).
- **Minimal Mono:** morphing dot (a ring fills inward to solid, swells with the badge on needs-you, hollows out on finish; colour cuts, never blends toward amber).
- **Neo Mirai:** horizon drift (a working sun's bands sink and widen over 7s); sunrise (a needs-you disc rises from behind the baseline and turns amber as it clears it); agenda rail (feed rows hang on one spine with ring markers that close as tools finish); horizon ground (the pack's sun, half risen at the foot of the panel in 5% of the alive colour and cut by three bands; static, off under Increase Contrast).
- **Lab:** split-flap (a tile flips to amber in 0.35s, then pops); scan line (a faint hairline sweeps a working tile every 4s).
- **Fern:** leaf light (a working orb's highlight drifts slowly); raked arcs (amber arcs spread once along the ground under a new needs-you); paper grain (a static fibre texture on the moss ground, off under Increase Contrast).
- **Velvet:** Relit (the glow creature's reveal; the needs-you leak stays Night's).
- **Linen:** leaf light (the orb's highlight drifts slowly) and paper grain, as in Fern.
- **Phosphor:** sprite (a 7 by 7 pixel creature steps between two frames while working, raises its arms when it needs you, is a hollow block at rest and an underscore asleep); raster (lines of the alive colour every 3pt at 10%, corners falling off to black, and one faint refresh bar crossing the panel every 9s; still under Reduce Motion, off under Increase Contrast); warm-up (on open the glows come up needs-you first, as in Night).
- **Constellation:** triangle (a creature drawn in line: a breathing core while working, empty at rest, smaller asleep, and filled solid, pointing down, only when it needs you); slow drift (fourteen line triangles joined by hairlines wander a few points over about a minute; still under Reduce Motion, off under Increase Contrast); starlight (on open the glows come up needs-you first, as in Night).
- **Sticker:** die-cut (a flower sticker with an ink outline is peeled up on a hard offset shadow while it works or needs you, and lies flat with its eyes shut at rest; asleep it is a small flower with no face); halftone (a static screen of label-white dots fading out from the top right corner; off under Increase Contrast).
- **Volt Brutal:** signal block (a notched industrial chassis with a 4-step quantized equaliser window while working, an exclamation slab when it needs you, a hollow frame with a resting dash at rest, and a low datum bar flanked by ticks asleep); grid (a 28pt orthogonal hairline grid with crosshair ticks, inset L-brackets, a top seam rule, and a stepped seam telemetry blip when animated; still under Reduce Motion, off under Increase Contrast).
- **Swiss Signal:** Swiss mark (a solid square with a Swiss cross cutout while working, a caution diamond when it needs you, an open drafting reticle at rest, and a datum bar with end-ticks asleep); drafting grid (static 24pt hairline rules, a top seam rule beneath the black band, and 72pt registration cross-ticks; off under Increase Contrast).
- **Prism:** facet (a faceted diamond optical prism: filled with shifting inner refraction cuts while working, a bright cross-cut when it needs you, a hollow outline with a girdle line at rest, and a low resting shard asleep); caustic facets (diagonal refractive bands, subtle specular hairlines and quiet corner caustic arcs drifting slowly in opaque mixes near the ground; still under Reduce Motion, off under Increase Contrast); reveal (on open the glows come up needs-you first, as in Night).

- **Omarchy:** focus card (one agent's last step, current step and task on a card, the others as chips beside it, hairline meters below); the Orb face; four small agents in the right ear.
- **Clawdius:** moments (one card at a time: request, finished, working with its last three steps); a Limits card; a pixel crab whose colour is its mood; three looks, Soft, Compact and Dense.

**Layouts.** `PanelLayout` decides the Fleet page: Focus card (one agent, the others as chips) or Moments (one moment, the limits beside it), which may carry a faint status tint at the foot of the card (8% of the mood colour). Every other page is the same in both. What never bends: amber only for needs-you, needs-you first, the black band, 4.5:1 text, the shared request card with its usual Yes and No. The panel springs between sizes, and cuts under Reduce Motion or Still.

**Alert cards.** Off by default, on in Omarchy and both Clawdius (`dropsAlertCards`), and the user's own switch always wins. One card of 440 by 86pt hangs from the closed notch for 7s (finished, failed) or 8s (needs you), held while the pointer is on it. It never takes the keyboard, and it stays away wherever the ears stay quiet: calls, Quiet, Focus and a hidden notch.

The light-under-the-door leak is the third glow exception, after the wake glow and the edge glow: amber, Night only, closed notch only, once per new needs-you.

## Avatars and Customize
Each pack names an avatar style, and every style carries mood by shape as well as colour:
- **Glow** (Night): the creature described above.
- **Orb** (Daylight): a radially shaded sphere with the same eyes.
- **Dot** (Minimal Mono): solid when working, a hollow ring when idle, small and dim asleep with a 1pt ring, larger with the badge when it needs you.
- **Sun disc** (Neo Mirai): a disc cut by three bands across its lower half, with the dot's mood cues.
- **Monogram** (Lab): a square or rounded tile holding the agent's first letter, full ink when working or needing you, dimmed at rest.

Resting reads by form in every style: the glow creature's asleep body settles lower, the orb's idle form is a flat pebble without highlight and its asleep form is smaller, the monogram's resting tile is outlined (asleep smaller still), and same-letter sessions read "N1", "N2". The needs-you badge carries a 1pt knockout ring in the surface colour so it never fuses with the body at 15pt.

Glow strength is off, soft or bright. Bright lifts the glow's low and high opacity by 1.4x but caps the top at 1, so needs-you still breathes (0.77 to 1.0) instead of clipping flat. Settings > Appearance > Theme has three tabs. **Browse** shows the store's themes, drawn live from their files, with Add, Use, Update and Remove under each card. **Presets** is the gallery: saved themes first, then every pack, each drawn on its own card and naming its material. Picking one sets every part, with Undo; mascots stay unless "Keep them when I pick another preset" is off. **Mix your own** keeps a preview of the open panel in place (`ThemeStage`, every window at the same scale so width is seen) above five parts: Window (`PanelLayout`, the size with minus and plus, and the card style), Background (`ThemeBackdrop`), Mascots, Font and Feel (corners, motion, glow). Colours is a closed row below. Choices are pictures with a name (`PartCell`), ringed when in use. A background borrowed from another pack is faded per pack until every text ink keeps 4.5:1 (`ThemeBackdrop.strength`, measured by `ThemeBackdropTests`). Match system appearance, a toggle in the Theme gallery, swaps a pack for its twin: Night and Daylight, Velvet and Linen. Each twin keeps its own saved Customize picks, so the dark and light halves can differ. Save as theme, beside Reset to X defaults and shown while the picks are not empty and no saved mix already equals them, keeps the picks as a card named "My Night" (then "My Night 2"). The card sits in the gallery after the pack cards with the line "From Night"; a click applies it. Accent (Lime #e9f7a1, Mint #9df2c6, Glacier #8fbeff, Lilac #d8b8ff, Orchid #f5b0ec) and the Colours > Alive pick write the same slot, so choosing one clears the other. Needs you is amber in every pack and has no colour row; status colour picks within 25° of amber are refused (`ThemePalette.isReserved`). A picked Background sets light or dark for the controls and ink darkening. Corners also rounds the monogram tile, the gallery card and the selection well. Voice was removed until something reads it.

## Theme contract

Six packs are built in (Night, Daylight, Minimal Mono, Omarchy, Clawdius, Clawdius Light). Every other theme is a `theme.json` in the store, held to the same contract by `ThemeCheck`.

Every pack, and every Customize combination, must keep these:
- Needs-you is unique: its colour is used for nothing else and is never offered as an accent.
- The hardware edge stays pure black (#000000) under the notch.
- Text ink is at least 4.5:1 against its ground; avatar shapes at least 3:1.
- Mood is carried by shape as well as colour, so it survives colour-blindness.
- Reduce Motion and Increase Contrast are honoured.
- Increase Contrast lifts the well, then holds the status inks, the mode, git, link and chip tones and the Auto-mode ink at 4.5:1 on the lifted well again. Fills and band colours do not change.

**The Provider Hue Rule.** A pack's alive colour sits at least 25° of hue from amber and from each provider colour (Claude orange, Devin yellow, Antigravity teal, Codex blue), the same clearance `hueClashDegrees` gives amber. New packs follow it. Owner-kept packs are exempt: Night, Daylight and Minimal Mono use lime (23.5° from Devin yellow) and Lab uses sky blue (17.9° from Antigravity teal). Neo Mirai uses citron gold, #CCCC38, 60.0° (26° clear of amber). Velvet and Linen use orchid, 307.8°. Phosphor uses green, 142.1°. Constellation uses violet, 269.7°. Sticker uses pink, 325.1°, 17.2° from orchid and told from it by saturation. Volt Brutal uses acid chartreuse, 85.7° (39.4° clear of Devin yellow); Volt Paper uses 85.5°. Swiss Signal and Swiss Carbon use emerald, 155.1° (33.7° clear of Antigravity teal). Prism uses laser ultraviolet, 276.1° (42.7° clear of Codex blue and 83.9° clear of fault red); Quartz uses 276.1°. Omarchy uses mint, #3DD6A0, because its original blue sits 20.6° from Codex blue; Clawdius and its twin use green, #5EC97A, because the original orange sits on needs-you amber.

### Daylight
Light panel under the black band (ground #eef2f9, well #dce3f0, ink #121a30). Lime and amber stay bright as fills; each avatar gets a thin dark ink ring for shape contrast, and text uses separate darker inks (alive #5f690a, needs-you #8c5902, fault #c31e25, link teal #0b6572). Controls on the band keep the night inks so they read on black. The knob of a switched-on toggle is the ground colour #eef2f9, so no ink is pure white.

### Minimal Mono
Near-monochrome panel; state reads from avatar shape and weight, with a single restrained accent for alive (lime) and the reserved needs-you colour. Squared corners, calm motion, no glow, dot avatars.

### Fern
Modelled on Paperman and the Zen Garden themes: moss ground (#131C11), cream ink (#F0ECE0), sage for alive (#85B57E, clear of Mono's lime and Lab's blue), New York serif type, orb avatars, soft corners, calm motion, no glow.

### Lab
Modelled on a research-lab brand reference: warm matte carbon ground (#16140F), bone ink (#E5DDD2), pale sky-blue for alive (#9CC4E4: paler than Codex indigo, but 17.8° from Antigravity teal, under the 25° rule and kept by choice), monospaced system type, square corners, calm motion, no glow, monogram avatars.

### Neo Mirai
The dark agenda side of the Neo Mirai world: Ink ground, Ivory text, gold for alive, amber for needs you (the One Amber Rule; persimmon is no longer used). Sun-disc avatars, a thin vertical rail for feed rows, Chakra Petch (Light to SemiBold) for text and Azeret Mono for the times, counts and costs that need tabular figures (`ThemeTypography.dataFamily`), slow ease-out motion. Inspired by the Impeccable Neo Mirai world; no imagery is embedded. The half sun at the foot of its panel is backdrop under content, as Fern's grain is.

### Velvet
Modelled on a reading room at night: plum-black ground (#1C111F, well #2B1D30), lilac-white ink (#F2E8F3), one orchid light (#F5B0EC) for alive, amber for needs you, #FF6B6B for fault. New York serif, glow creatures with bright glow, soft corners, calm motion. Relit is its creature moment, and its wake glow blooms orchid. Linen is its light twin.

### Linen
The same room by day: warm linen ground (#F4EFE6, well #E8E0D3), plum-black ink (#241A28), orchid for alive, with the deeper #8F2480 for alive text on the light ground. Needs-you text uses #784B00 and fault #A7191F, the Increase Contrast fallbacks, so the pack holds 4.5:1 on its lifted well. Orb avatars, New York serif, soft corners, calm motion, no glow. Leaf light and paper grain (off under Increase Contrast) are its moments. Velvet is its dark twin.

### Phosphor
A green-phosphor terminal tube: green-black ground (#04100A, well #0C2116), every ink a tint of the one green (#C4FFDA, #86D6A7), phosphor green for alive (#33FF7E, 142.1°), amber for needs you, #FF6464 for fault. Monospaced system type in headlines too, round corners, calm motion, bright glow. Its creature is the Sprite, a pack creature drawn on a pixel grid: square cells are its exception to the softness rule, as Lab's tiles are. Plan, branch and pull-request labels take the secondary ink so the tube shows one hue. Its raster lines are backdrop under content, not rule lines, as Fern's grain is. No twin.

### Constellation
A star chart in a violet void, after Refero's Dala style: violet-black ground (#07060E, 1.04:1 over the band, so the notch opens into the dark; well #191536), lavender-white ink (#ECE8FA), violet for alive (#C48AFF, 269.7°), amber for needs you, #FF6B6B for fault. Avenir Next in headlines too, square corners, calm motion, bright glow. Its creature is the Triangle, a pack creature drawn in line; the one filled shape in the pack is the agent that needs you, and it points down so it never reads as a hazard sign. The triangle's points and stroke-only body are its exception to the softness rule, with round joins, and the hairlines of its drift field are backdrop under content, not rule lines. No twin.

### Sticker
A sticker sheet on a sky-blue page, after Refero's Slush style: sky ground (#D3E8FF), label-white wells that are lighter than the ground (#F6FAFF), ink #1A1033, hot pink for alive (#FF3DAE, 325.1°) with the deeper #8C107B for alive text, needs-you text #6E4400 and fault #98151A, each 4.5:1 on the Increase Contrast well. The band keeps Night's inks. System rounded in headlines too, round corners, lively motion, no glow. Its creature is the Flower, a pack creature: the hard offset shadow under a lifted sticker is its exception to "the only lift is light", inside the creature's own frame and opted into via `ThemeFraming` (1.5pt primary outline, 2pt flat offset shadow). Under Increase Contrast the well turns darker than the ground. No twin.

### Volt Brutal
An acid-rave industrial chassis on oiled olive-black: ground (#0B0E06), well (#171D0D), tinted bone-chartreuse ink (#EDF5DC, secondary #B3C29B, dim #73805E, dim text #8A9874, asleep slate #586642 at 3.14:1 on ground and 3.39:1 on black), acid chartreuse for alive (#9DFF1A, 85.7°, 39.4° clear of Devin yellow), amber for needs you, #FF6464 for fault (holds 4.54:1 on the Increase Contrast lifted well). Monospaced system type in headlines too, square corners, lively motion, bright glow. Its creature is the Signal block, a notched industrial block whose chamfered edges and 4-step quantized equaliser bars are its exception to the softness rule. Its 28pt hairline grid, crosshair ticks, inset L-brackets and top seam rule are backdrop under content (capped at 12% mix so every ink holds >= 4.79:1 under every Accent, off under Increase Contrast). Uses `ThemeFraming` (1.5pt outline, 2pt flat offset shadow). Volt Paper is its light twin.

### Volt Paper
Light twin of Volt Brutal: warm industrial bone paper (#F0F3E6), recessed olive card wells (#E1E6D4), olive-black ink (#14190A, secondary #3C4527, dim text #4E5835), acid chartreuse fill (#8CE612, 85.5°) with deep olive-green text (#355C00, 6.96:1 on ground), needs-you text #6E4400, fault #A3191F. Shares Volt Brutal's typography, Signal block creature, hairline grid backdrop, square corners, and `ThemeFraming` (with glow off).

### Swiss Signal
An architectural light broadsheet rooted in Swiss International design: cold mineral concrete ground (#E8EAE4), drafting stone wells (#D7DBD0), Prussian ink-navy (#11162B), Signal Emerald for alive (#00E083, 155.1°, 33.7° clear of Antigravity teal) with #00663B for alive text and #1AFFA0 on the black band, needs-you text #6E4400, fault #98151A, and deep slate #747D9C (#586282 on the band, past 3:1). The band keeps Night's tinted inks. Helvetica Neue in headlines too, Menlo-Regular for tabular data figures, square corners, calm motion, no glow. Its creature is the Swiss mark (solid cross badge working, caution diamond needs you, hollow reticle idle, datum bar asleep), and its backdrop is a static 24pt hairline drafting grid with a top seam rule and 72pt registration cross-ticks (off under Increase Contrast). Uses `ThemeFraming` (1pt primary rule, no shadow). Swiss Carbon is its dark twin.

### Swiss Carbon
Dark twin of Swiss Signal: slate-carbon drafting board (#11151E), graphite wells (#1C2230), mineral white-blue ink (#E6EAF2, secondary #AAB3C6, dim text #8691A9), Signal Emerald (#00E083), amber for needs you, #FF6464 for fault. Shares Swiss Signal's typography, Swiss mark creature, drafting grid backdrop, square corners, zero glow, and `ThemeFraming`.

### Prism
An optical indigo-obsidian prism cut by laser ultraviolet, inspired by Liquid Prism: abyssal obsidian ground (#090714, 1.05:1 over the black band), smoked amethyst wells (#16112B), ice-lavender ink (#EBE6FA), laser ultraviolet for alive (#C46BFF, 276.1°), amber for needs you, #FF6B6B for fault. Futura in headlines and UI paired with Menlo (`Menlo-Regular`, since `SFMono-Regular` does not resolve by name on macOS) for tabular data runs, round corners, calm motion, bright glow. Its creature is the Facet, a pack creature drawn as an optical diamond whose mood reads by shape (filled with drifting inner refraction cuts while working, cross-cut crystal when it needs you, hollow girdle outline at rest, low resting shard asleep). Its caustic facets backdrop draws opaque low-level diagonal bands, specular hairlines and quiet corner caustic arcs under content (off under Increase Contrast) so every text ink holds 4.5:1 under every Accent. Prompt bubbles use the well fill so the prism keeps one accent. Uses `ThemeFraming` (1pt hairline rim, no shadow). Quartz is its light twin.

### Quartz
Light twin of Prism: frosted lilac-quartz ground (#F1EEFA), recessed quartz wells (#E2DCF2), obsidian-indigo ink (#18112E, secondary #443967, dim text #574B80), laser ultraviolet fill (#C46BFF, 276.1°) with deeper ultraviolet text (#6A12B0, 7.89:1 on ground), needs-you text #6E4400, fault #9E181E. Shares Prism's typography, Facet creature, caustic facets backdrop, round corners, and `ThemeFraming` (with glow off).

### Omarchy
A near-black desk, inspired by omarchy-agent-notch (MIT, (c) 2026 myzk) and not affiliated with it: ground #0A0A0D, cards #18191E, mint for alive (#3DD6A0). Its mascot is the Orb face. Outlined cards, Focus card layout.

### Clawdius
Warm near-black in SF Mono, inspired by omarchy-clawdius (MIT, (c) 2026 cybercivizen) and not affiliated with it: ground #0E0C0B, cards #1D1A18, green for alive (#5EC97A). Its mascot is our own pixel crab, not Anthropic's Clawd. Outlined cards, Moments layout, Large by default.

### Clawdius Light
Light twin of Clawdius: paper ground #FAF7F2, cards #EFE9E0, the same green as a fill with #105C2A for text.

## Website (home page and docs)

The rules above are for the app. The website (`site/` and `docs-site/`) has its own system, in `site/base.css`, shared by the home page and all docs pages. The panel drawn on the site (`site/notch.css`) follows the app's rules, not these.

**The idea.** A quilt landscape sewn towards evening, with the notch hanging from a black band at the top. The picture is handmade; everything on top of it is exact. The docs are the quiet half: plain pages, the same band, type and creature.

- **Type.** Newsreader for page and section titles on the home page and for page titles in the docs; Hanken Grotesk for everything else; JetBrains Mono for commands. All are in `site/fonts/`. Seven sizes, `--t1` to `--t7`; add no others.
- **Colour.** Tokens only: `--page`, `--page-2`, `--ink`, `--ink-2`, `--line`, `--link` follow day and night; `--night`, `--on`, `--on-2`, `--on-line` are for the sections that are always dark. A section with a fixed ground sets `color-scheme` itself, so links and focus rings suit it.
- **Always dark, always cream.** On the home page evening has fallen below the picture, by day too. The privacy section is cream, at night too (part of the design approved on 2026-12-27).
- **Amber** means an agent needs you, here as well. **Lime** is for the creature and for things that are alive or done.
- **Glow** belongs to the creatures, never to a box or a button.
- **Corners.** `--r1` controls, `--r2` boxes, `--r3` pictures and the Mac.
- **Width.** `--gut` at the sides. Docs text is 720px wide, and past 1440px the docs stay centred under the band.
- **Theme.** One stored choice for both halves, Starlight's `starlight-theme`. Nothing stored follows the system.
- **Without JavaScript** both halves can be read in full, and controls that would do nothing are not shown.
- **Never:** text over stitches, stars or grass; an eyebrow above a heading; a coloured bar on one side of a box; Unicode symbols as icons; a second mascot.
