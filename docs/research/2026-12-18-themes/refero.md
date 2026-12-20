# Refero styles: what they are, and seven theme directions for Notchfly

Author: refero (swarm themes-df47), 2026-12-18. Research only; no app files touched.

## 1. What "Refero Styles" is

- Refero (refero.design) is a UI/UX inspiration library of product screenshots and flows. **Refero Styles** (https://styles.refero.design) is its AI-agent-facing layer: 2,000+ "design systems" extracted from real marketing/product pages and packaged as structured DESIGN.md files (count from third-party listings, not verified: https://uiuxshowcase.com/resources/refero-styles/, https://notes.nicolasdeville.com/ai/refero-styles/). Refero ships a `refero-design` skill with MCP tools (`refero_search_styles`, `refero_get_style`) (https://skills.sh/referodesign/refero_skill/refero-design). Per its own skill text, a style is a semantic reference, not a screenshot and not a component library.
- Public gallery (no login) has a Trending / Popular / Newest sort and filter tags: Health & wellness, Playful consumer app, Fashion lookbook, Coffee & lifestyle, Botanical & organic, Clean developer docs, Music & audio brand, Light minimal SaaS (https://styles.refero.design/). Categories are mood/industry tags, not a strict taxonomy.
- Each style page, read for ~10 styles, has the same shape: a one-line **mood tagline** ("midnight precision instrument", "warm paper notebook", "showroom black with one yellow car"); **Color Palette** (named swatches with hex and a role: canvas, card, hairline, muted text, primary text, one primary action, decorative accent); **Typography** (font, weights, tracking, type scale, a code face); **Spacing & Shape** (base unit, density word, element/card/section gaps, radius ladder, shadows); **Do / Don't** lists; export tabs (DESIGN.md, Tailwind v4, CSS vars, design tokens); "More like this". The full export adds Components, Surfaces, Elevation, Imagery, Layout, Agent Prompt Guide, Similar Brands, Quick Start.
- What recurs across styles, and is the real lesson: every style is **a mood sentence + a tiny named palette with roles + one rule about the accent + a radius ladder + a "what depth is made of" statement**. Names are evocative ("Parchment", "Ember", "Acid Lime", "Void"). Accent discipline is explicit ("single primary action per view", "chromatic colour only in data visuals").
- Caveat: the styles are extractions of real companies. Below I borrow only qualities (surface temperature, accent discipline, radius, type pairing). No palette is copied; no brand name appears in a pack name.

Style pages read (used as inspiration inline below):
Linear https://styles.refero.design/style/90ce5883-bb24-4466-93f7-801cd617b0d1 ; teenage engineering .../aecf9dda-5cba-4dc7-9e73-59b65d895cdf ; Perplexity .../81afaa5c-73ac-4ef4-9a99-296da325ea6c ; Mercury .../3172cd4d-118a-4a16-a259-6b634d32322e ; "Ui" (shadcn) .../0fd67ec5-7e9c-4ca9-b368-5d9c7388477a ; Cursor .../4e3b4717-84c8-4599-baaf-a343c3d619b6 ; Dala .../e5f5f8cf-e68d-4ed1-bbf5-6b67569af648 ; Origin Financial .../c60f05ff-2420-4a24-92db-80c4b6a74683 ; Vercel .../f24daf3a-d43f-4dec-85a9-8ac1d5148a03 ; Seline Analytics .../7967c6d9-e50c-42b5-b4d1-74003ba41781. Listed but not opened: Wise (.../367c0c6e-73a7-441c-a8ff-91d139ac60dc, "deep moss with lime voltage"), Slush (.../8b6b547f-a357-4f1b-9842-4579c62dd42b, "inflatable sticker universe"), Lamborghini (.../c9c5be5a-aaa1-4338-9681-8378d2e24fbd), Brex (.../b58d92f6-68a8-4358-8fc9-6ea58e6d483b), Ramp (.../b38702a0-75ab-474c-9106-00b624535825).

## 2. Where Notchfly is now (so nothing here duplicates)

From DESIGN.md / ThemePacks.swift: Night (navy field #0a0d1a, lime alive #e9f7a1, hue ~68), Daylight (cool blue-white #eef2f9, ink #121a30, alive ink olive #5F690A), Minimal Mono (neutral dark #0f1011, lime), Neo Mirai (ink #1D1F21 / teal-black wells, gold #D4AF37, Chakra Petch + Azeret Mono), Lab (warm carbon #16140F, bone ink, pale sky alive), Fern (moss #131C11, cream ink, sage alive #85B57E). So the occupied space: 5 darks, 1 light (cool); alive hues are lime, sage, sky, gold. **Empty space: a warm light pack; any violet/magenta/orchid alive hue; a Swiss/catalogue sharp-corner pack; a high-contrast showroom black.**

Hue budget (my arithmetic, hue in HSV degrees): forbidden zones are amber 36 (11-61), Claude orange ~15 (0-40), Devin yellow ~46 (21-71), Codex blue ~217 (192-242), Antigravity teal ~190 (165-215), Fault Red ~0 (keep >=25 away, so not 335-25). Usable alive hues: green 75-160 and violet/magenta 245-330. That is why no candidate below is blue, teal, yellow, orange, gold or red, even where the Refero source style is (Mercury's cobalt, Lamborghini's yellow, Brex's ember, Cursor's ember, Seline's cyan were all rejected for that reason).

## 3. Candidates

Contrast numbers are WCAG ratios I computed for the hexes given; "g" is ground, "w" is the well/surface. Pack-specific tuned secondary tones (git, modes, links) still need the existing `tunedSecondaryTones` pass; `ThemeTests` is the final check. In every pack: band = #000000, amber/fault come from the shared reserved values (Daylight-style darkened ink on light packs), no borders/cards, inks tinted.

### 3.1 Vellum (light)
- **Mood:** warm editorial paper; a literary journal in the notch, quiet violet ink for "alive".
- **Palette:** ground #F5F1E8 · surface/well #EAE4D6 · primary ink #1F1B2E (14.9 g) · secondary ink #524C63 (7.2 g, 6.4 w) · alive/accent iris ink #5B3FB5 (hue 254; 6.6 g, 5.9 w) · subtle/dim #625C72 (5.7 g, 5.0 w) · idle/asleep slate #B9B2C4 (decoration only).
- **Type:** headline Newsreader (OFL, Google Fonts) or New York; UI Inter or SF Pro (Inter OFL); machine SF Mono. Light weights, generous leading.
- **Character:** radius 6-8pt, comfortable density, slow 2.8s breath, easing not springy.
- **Creature/glow:** matte "paper lantern": creature fills with iris at 90%, glow is a soft violet bloom at low opacity (glow reads weak on light grounds, so use a coloured shadow plus a 6% tinted pool under the baseline). Resting = pale lilac, eyes closed.
- **Inspired by:** Perplexity "scholar's parchment" (.../81afaa5c-...), Cursor "warm parchment atelier" (.../4e3b4717-...), Seline "quiet analyst's desk on warm paper" (.../7967c6d9-...). Category tag: Light minimal SaaS.
- **Closest existing:** Daylight. Differs by temperature (warm cream vs cool blue-white), serif-led, violet alive vs olive. Clear difference: yes (hue and temperature both change).
- **Why for a dev notch:** the glanceable warm light option for people who keep light editors; paper tone is easy on a bright desk; violet never competes with amber.
- **Flags:** none blocking. Needs-you amber ink on cream must be the darkened #8C5902-style ink (Daylight precedent).

### 3.2 Parts Bin (light)
- **Mood:** Swiss catalogue / product spec sheet; flat, sharp, one hot signal colour.
- **Palette:** ground #EEF1EE (green-tinted, not grey) · surface #DFE5E0 · primary ink #101412 (16.3 g) · secondary ink #444C47 (7.8 g, 6.9 w) · alive/accent signal magenta #B0176A (hue 327; 5.8 g, 5.2 w) · subtle #5E6761 (5.1 g, 4.6 w) · idle #B4BCB6.
- **Type:** Geist + Geist Mono (OFL, Vercel/Google Fonts); thin-to-regular weights, tabular figures everywhere, uppercase tracked kickers (like Vercel's 0.07em eyebrows).
- **Character:** radius 0-2pt (straight cuts; wells square), tight and dense, 4pt grid, near-instant motion (120ms linear), no bob; "!" state changes by scale and position only.
- **Creature/glow:** creature drawn as a flat rounded-corner chip with square-ish 0.12 corner radius instead of the 0.46 squircle (needs a per-pack corner factor, see system ideas); glow off, replaced by a 2pt solid underline in the mood colour.
- **Inspired by:** teenage engineering "industrial catalogue under studio light" (.../aecf9dda-...: 0px radius, hairline type, no shadows, tone-only depth), Vercel "typeset terminal on white paper" (.../f24daf3a-...), "Ui" (.../0fd67ec5-...). Category tag: Clean developer docs.
- **Closest existing:** Minimal Mono (same discipline) and Daylight (light). Differs: light, sharp corners, magenta signal, mono headline; Minimal Mono is dark with rounded forms. Clear difference: yes.
- **Why:** the "I live in a terminal" pack; extremely legible numerals for cost/usage.
- **Flags:** magenta 327 is 33 degrees from Fault Red, passes the 25 degree rule but is the nearest call; keep it blue-leaning (#B0176A, not #D01060). Square corners conflict with the "everything is soft" Shapes rule in DESIGN.md; that rule needs a pack-level exception (fable decision).

### 3.3 Orchid Hours (dark)
- **Mood:** gallery after closing; plum-black ground, one orchid light.
- **Palette:** ground #171019 · surface/well #241A28 · primary ink #F1E9F2 (15.7 g) · secondary ink #BBAEC0 (8.8 g, 7.9 w) · alive/accent orchid #E08FE0 (hue 300; 8.2 g, 7.3 w) · subtle #8E7F94 (5.0 g, 4.5 w) · idle/asleep #4A3B50.
- **Type:** headline Instrument Serif or Fraunces light (both OFL), UI SF Pro Rounded kept; machine SF Mono. Light display weight, small optical size.
- **Character:** radius 8-10pt, spacious, slow 3.2s breath, long 400ms fades; no bobbing beyond needs-you.
- **Creature/glow:** the most "firefly" of the new set: creature glows orchid with a wide soft bloom (glow radius +20%), eyes in ground colour; resting = dusky mauve.
- **Inspired by:** Origin Financial "midnight gallery of quiet wealth" with light serif display (.../c60f05ff-...), Dala "constellation floating on black" with violet accent (.../e5f5f8cf-...), Linear "midnight precision instrument" (.../90ce5883-...). Category tag: Music & audio brand.
- **Closest existing:** Night (dark, glow-led). Differs: aubergine vs navy, orchid vs lime, serif display, softer. Clear difference: yes.
- **Why:** a dark pack that feels premium without the green/lime cast the other darks share; violet is well clear of every provider hue.
- **Flags:** none. Keep orchid below ~65% chroma on hot (needs-you) frames so it never reads as pink-amber.

### 3.4 Sage Linen (light)
- **Mood:** wellness studio; pale sage linen, deep pine ink.
- **Palette:** ground #EDF1E6 · surface #DDE5D3 · primary ink #15241A (14.1 g) · secondary ink #41544A (7.1 g, 6.3 w) · alive/accent pine #236A3F (hue 144; 5.7 g, 5.1 w) · subtle #52665A (5.4 g, 4.8 w) · idle #B7C4B0.
- **Type:** Figtree or DM Sans (both OFL) for UI, Newsreader for headline, SF Mono machine. Rounded, friendly.
- **Character:** radius 12pt (soft, pill selected state), comfortable density, springy 0.5s, gentle bob.
- **Creature/glow:** soft pastel creature with pine body and a faint green pool; reads as a "plant sprite" rather than a firefly. Resting = grey-sage.
- **Inspired by:** Refero tag families Health & wellness and Botanical & organic (https://styles.refero.design/), Wise "deep moss" (.../367c0c6e-...) inverted to light.
- **Closest existing:** Fern (same green family, but dark) and Daylight (light). Differs: light, linen ground, deep pine ink, friendlier radius. Clear difference: moderate. If fable wants maximum spread, rank this last.
- **Why:** a calm daytime pack for people who want green but not neon.
- **Flags:** keep alive green at hue >=140 and dark so it never drifts towards Night lime (68) or Antigravity teal (190, 46 degrees away: fine).

### 3.5 Showroom (dark, high contrast)
- **Mood:** near-black showroom floor; one saturated mint signal, nothing else lit.
- **Palette:** ground #0B0C0D · well #17191B · primary ink #ECEFEA (16.9 g) · secondary ink #A9B0AB (8.8 g, 8.0 w) · alive/accent mint #58E08E (hue 144; 11.6 g, 10.5 w) · subtle #7F8782 (5.3 g, 4.8 w) · idle #3B403D.
- **Type:** Geist or Inter Tight (OFL), huge numeral figures; JetBrains Mono (OFL) machine; uppercase kickers at wide tracking.
- **Character:** radius 14-16pt on wells, spacious, fast 160ms transitions, snappy spring.
- **Creature/glow:** brightest glow in the set (opacity 40-100%), hard-edged eyes; the only pack where the creature is allowed a pure saturated body.
- **Inspired by:** Lamborghini "showroom black with one yellow car" (.../c9c5be5a-...: yellow rejected, mint substituted), Linear (.../90ce5883-...) "single accent works like a flashlight", Apple "midnight hardware gallery" (.../40be36d7-...).
- **Closest existing:** Minimal Mono (neutral near-black, lime). Differs only in contrast level, mint vs lime, and spacing. Clear difference: **marginal**. Recommend only if fable wants a high-contrast pack, else drop.
- **Flags:** neutral ground #0B0C0D is nearly grey; tint it (#0B0C0E is the floor) to honour the tinted-ink rule. Mint is close in lightness to Night lime; keep hue 144.

### 3.6 Dusk Ledger (dark, optional alternate to 3.3)
- **Mood:** finance desk at blue hour, but violet not blue; muted indigo-plum with pale periwinkle-lilac alive.
- **Palette:** ground #14121F · well #1F1B30 · primary ink #E9E6F4 · secondary ink #B2ADCB · alive #A98BFF (hue 255; ~7:1 g) · subtle #8C86AA · idle #3A3556.
- **Type:** SF Pro (Rounded off), New York headline, SF Mono; tight tracking.
- **Inspired by:** Mercury "alpine banking at blue hour" (.../3172cd4d-...: near-black #171721, graphite surfaces, borderless depth by value only; its cobalt is out of bounds).
- **Closest existing:** Night. Differs by hue only (violet vs navy): **too close to Night and to Orchid Hours; do not ship alongside 3.3**. Included so fable can pick one dark violet.
- **Flags:** hue 255 is only 38 degrees from Codex blue 217: allowed but nearest margin in the set; do not go below hue 250.

### 3.7 Terminal Bloom (not recommended; recorded)
Rejected: a Slush-style "inflatable sticker" playful pack (https://styles.refero.design/style/8b6b547f-a357-4f1b-9842-4579c62dd42b). Its saturated multi-colour stickers need 3+ accents, which the one-alive-colour contract does not allow, and bright pink/orange/yellow collide with the reserved hues. Keep only its quality "puffy corners and bounce" as a possible motion preset.

## 4. Recommendation

Strongest, clearly separate set for fable: **Vellum** (warm light), **Parts Bin** (sharp Swiss light), **Orchid Hours** (violet dark). Together they fill the three empty cells (warm light, sharp, violet). Sage Linen and Showroom are fallbacks; Dusk Ledger overlaps Orchid.

## 5. System-level ideas Refero-style systems suggest Notchfly lacks

1. **Light/dark twins:** a pack declares a `twin` (Vellum <-> Orchid Hours, Daylight <-> Night) so "follow system appearance" can switch packs while keeping the user's accent and typography choices.
2. **Corner-character token:** one per-pack `cornerFactor`/radius ladder (Refero always states radius ladders: 0 / 4 / 12 / pill) driving well radius, creature squircle ratio and focus ring, so Parts Bin can be sharp and Sage Linen soft without per-view code.
3. **Type roles as tokens, with a headline face and a data face** (Refero lists display, body, mono separately): promote the existing `headlineFollowsPack` hack to explicit `headlineFace`, `uiFace`, `dataFace` plus tracking/weight, so Newsreader/Instrument Serif/Geist Mono packs are data, not code.
4. **Density and motion character as named presets** ("compact / comfortable / spacious"; "snappy / calm / still"), because Refero tags density and mood per style; a pack sets defaults, the user overrides.
5. **Mood sentence + accent rule stored in the pack** (Refero's tagline and "single primary action" line): shown in the Settings gallery and checked by `ThemeTests` (hue-clash with amber/provider/fault, contrast, tinted-ink); also enables named saved mixes (pack + customize snapshot).
