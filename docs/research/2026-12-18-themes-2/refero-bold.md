# Refero bold: five overdriven theme directions for Notchfly

Author: refero-bold (swarm themes2-d696), 2026-12-18. Research only; no app files touched.

## 1. Source honesty (read this first)

- Access method as before: the public gallery https://styles.refero.design/ and each `/style/<uuid>` page fetch fine without login. Style pages carry mood tagline, named palette with roles, type, radius, shadows, depth technique, do/don't.
- **The Refero gallery is mostly restrained.** The 20 styles on the front page (Apple iPhone Duo, teenage engineering, Slush, Ramp, Ui, Intercom, Dala, Figma, Wise, ElevenLabs, Linear, Brex, Origin Financial, OpenAI, Apple iPhone 18 Pro, Cursor, Seline, Superhuman, Mercury, Notion) are overwhelmingly calm. Its filter chips are Trustworthy fintech, Podcast site, Cinematic hardware, Dense marketplace, Like Stripe, Creative studio site, Warm indie SaaS, Photo portfolio. There is no brutalist, CRT, neon or maximalist tag on that page.
- So "bold" below means **Refero's single-minded rules pushed past where Refero stops**: Slush's flat sticker + 1px black outline + zero shadow, Dala's flat-black void with outlined particles, teenage engineering's catalogue tone-only depth, Wise's one-lime-voltage rule, Apple "Midnight hardware gallery". Where a direction also leans on non-Refero reference (CRT, LED matrix, neo-brutalism) I say so. Search surfaced a few dark Refero entries (HLE "vintage computer terminal", Nathan Smith "minimal display terminal", Philipp Antoni, Virtual) but their style pages returned "Style not found" on fetch, so I cite them only as unverified search snippets.
- Pages actually read this round (all https://styles.refero.design/style/...): Slush `8b6b547f-a357-4f1b-9842-4579c62dd42b` (#000 carbon, #dceeff sky wash, pill 1600px, "no shadows, no gradients, 1px black outlines, all six sticker colours together", Lateral 800 display at 0.75-0.80 line height); Dala `e5f5f8cf-e68d-4ed1-bbf5-6b67569af648` ("constellation floating on black velvet": #000 void, one iris accent for actions only, weight-200 body, no cards/borders/fills, hero = animated field of 1-2px outlined triangles); Wise `367c0c6e-73a7-441c-a8ff-91d139ac60dc` (display weight 900 at 0.85 line height, one lime element per section, forest not black); Apple iPhone Duo `a73148b9-449b-42cd-9f38-86ef694f500e` (tonal layering, 28px radius, no shadows, one blue only on pills); Intercom `12255b63-e506-4bc1-a4cd-d05487de32f3` (warm cream, 4px radius everywhere, mono 12px labels at 1.2px tracking). Earlier round (refero.md) also read teenage engineering `aecf9dda-5cba-4dc7-9e73-59b65d895cdf`, Linear `90ce5883-...`, Vercel `f24daf3a-...`.

## 2. Walls (recomputed)

Open alive hues at >=25 degrees from every reserved hue, using the code values in decision.md: **71-164** (green) and **261-335** (violet to magenta). Occupied: Night/Mono lime ~68 (pale), Fern sage ~110, Velvet/Linen orchid 307.8. Everything below is inside the open range; hues computed from the hexes, contrasts are WCAG ratios I computed. Band stays #000000 in every pack; no pure white or neutral grey text (every ink is tinted); amber and fault come from the shared reserved values; chart/provider colours untouched. Secondary tones (git, modes, links) still need the `tunedSecondaryTones` pass and `ThemeTests`, noted per pack where it bites.

## 3. Directions

### 3.1 Phosphor (dark, CRT instrument)
- **Inspired by:** HLE "vintage computer terminal" and Nathan Smith "minimal display terminal" (search snippets only, URLs `.../5abe1239-79b9-4ebc-b4d1-9b2a85dc29a4`, `.../969b879e-166b-4c1f-9c33-e44fa643188c`); teenage engineering (aecf9dda) for the labelled-instrument tone; Wise (367c0c6e) for the one-voltage-colour rule. CRT itself is not a Refero style; it is the overdrive.
- **Core move:** a monochrome world. Every glyph, ring and label is one phosphor, in three luminance steps; hierarchy is brightness, not hue. Everything set in mono, tracked uppercase kickers, `>` and block-cursor motifs.
- **Palette:** ground #030B07 · well #0A1912 · ink #C9F7DC (16.9 g, 15.4 w) · secondary #86C4A2 (9.9 g, 9.0 w) · alive #3DF5A0 (hue 152; 14.0 g, 12.7 w) · subtle #5E9C79 (6.2 g, 5.6 w) · idle #1F3A2C (decoration).
- **Type:** SF Mono / Menlo for all roles (system); optional bundled VT323 or JetBrains Mono (OFL). Uppercase 0.12em kickers.
- **Closed notch effect:** a static 1-in-3-row scanline mask at 6-8% opacity over the notch wings, prerendered as a tiled image (cost: negligible, no per-frame work). State change plays an "afterglow": the old brightness decays over 350 ms (one opacity animation). Reduced motion: scanlines stay (static), afterglow becomes an instant swap.
- **Panel effect:** screen-edge vignette (radial gradient, static), a blinking block cursor on the active row (1 Hz opacity, the only perpetual animation; cost trivial), and one **bloom** behind the usage ring numerals (blurred copy, cached). Reduced motion: cursor solid, bloom static.
- **Twin:** none natural. A light "Paper tape" twin is possible but is another pack; recommend none.
- **Risks:** nearest to Fern (dark green) but Fern is moss ground + sage + cream ink with rounded creature; Phosphor is black-green, saturated, all-mono. Monochrome fights the "secondary tones must stay distinguishable" rule (git/mode hues): modes would need luminance + glyph differentiators, or a tuned off-green set; flag for the architect (can a pack declare `tunedSecondaryTones` as shades?). Amber on green-black is fine; Fault Red must sit well against 152 (it does, 150+ degrees away).

### 3.2 Sticker Sheet (light, neo-brutal)
- **Inspired by:** Slush `8b6b547f-...` (flat fills, 1px black outline, no shadow, pill shapes, display type at 0.8 line height, sky-wash ground); neo-brutalism in general (hard offset shadow) is outside Refero. Wise (367c0c6e) for heavy 900-weight numerals.
- **Core move:** the accent is a **fill with an ink outline**, not a glow. Creature, rings and badges are die-cut stickers: saturated fill, 2pt dark outline, hard 3pt offset shadow in ink, slightly rotated (-2 to +2 degrees). Giant black-weight numerals for usage. This breaks the glow-led contract every other pack shares, which is the point.
- **Palette:** ground #D9ECFF · well #F3F9FF · ink #1A1033 (14.9 g, 17.0 w) · secondary #4A3F6B (7.9 g, 8.9 w) · alive fill #FF3DA8 (hue 327; only 2.7 g, so never used as text) · alive ink for text/number #A80F60 (6.0 g, 6.8 w) · subtle #5B5280 (5.9 g, 6.7 w) · idle #B9C8DD. Outline always #1A1033.
- **Type:** SF Pro Rounded Heavy / Black (system) for numerals and headings, tight tracking; SF Pro body. Bundled-free option: Bowlby One or Archivo Black (OFL) for display.
- **Closed notch effect:** the creature chip gets a 1pt ink outline and 1.5pt hard offset shadow (two stacked flat shapes, zero blur; cheapest effect in this set). "Needs you" = sticker peels: 6-degree rotation snap plus amber fill (amber stays amber). Reduced motion: no rotation, fixed offset.
- **Panel effect:** every well is a flat card with 1pt ink outline and 4pt hard shadow; selected row = fill sweep. Pressing a row shrinks the shadow to 1pt (tactile press). Cost: static shapes only. Reduced motion: no press animation, instant state.
- **Twin:** Sticker After Dark (#1A1033 ground, same pink fill, cream-lilac outline) is the natural twin, costs a second pack; optional.
- **Risks:** hue 327 is 30 degrees from Fault Red 357 (passes; this is the closest margin of the set; keep it blue-leaning, do not warm it) and 19 degrees from Velvet/Linen orchid 307.8: same family, very different world (loud, outlined, sky-blue ground vs quiet plum/serif); the director may decide that is too close and swap to violet 268 (#9747FF, 30 degrees from Codex). Blue-ish ground (#D9ECFF) next to Codex-blue dots: the dots need their outline so they stay distinct. Conflicts with DESIGN.md "no borders/cards" and the Black Band rule's spirit (the black band remains black, but the panel gets outlines); needs an explicit pack-level exception. Slush's own multi-colour sticker rule (six colours together) is NOT followed: one fill colour only.

### 3.3 Matrix (dark, LED dot-matrix)
- **Inspired by:** teenage engineering (aecf9dda: small tracked caps, product-label tone, "industrial catalogue under studio light"); Dala's "outlined, thin, discrete particles on black" (e5f5f8cf) for the quantised feel. Dot-matrix display is not a Refero style.
- **Core move:** **quantise everything**. Rings become segmented bars of discrete lit cells, the creature is a 7x7 pixel sprite, text is a dot font, motion steps in frames (4-6 fps ticks, not tweens). No blur anywhere; lit vs unlit cells are the only depth.
- **Palette:** ground #090A07 · well #14160F · ink #E6F0D4 (16.8 g, 15.4 w) · secondary #A5B08E (8.7 g, 8.0 w) · alive LED #9CFF4A (hue 93; 15.9 g, 14.6 w) · subtle #7C8663 (5.1 g, 4.7 w) · unlit cell #1F2418 (decoration).
- **Type:** bundled-free pixel/dot face: DotGothic16 or Silkscreen (both OFL) for kickers and numerals; SF Mono for body. System-only fallback: SF Mono with heavy tracking.
- **Closed notch effect:** the creature is a pixel sprite drawn from a 7x7 boolean grid (a single Canvas of ~49 rects, drawn once and redrawn only on state change); breathing = a 2-frame swap every 800 ms. Cost very low. Reduced motion: single frame, no swap.
- **Panel effect:** a "scan sweep": on open, rows light up top to bottom in 30 ms steps (one-shot, 8 steps), usage ring is an N-cell segmented bar with a flickering last cell. Cost: one-shot; perpetual only the last-cell flicker at 2 Hz. Reduced motion: all rows appear lit, last cell steady.
- **Twin:** none (a light "e-ink" twin would be a different world).
- **Risks:** hue 93 is 25 degrees from Night's lime (68) on hue alone, so the director must judge it against Night: Night is pastel #E9F7A1 on navy, Matrix is saturated acid on olive-black with a pixel world; the contrast of materials differs more than the colours. 47 degrees from Devin yellow 46: fine. A pixel creature needs new art for every avatar mode and every state (largest implementation cost of the set). Dot fonts are unreadable below ~11pt; keep them to numerals and kickers. Existing avatar modes (.glow, .orb, .dot) need a quantised equivalent.

### 3.4 Constellation (dark, outline-only void)
- **Inspired by:** Dala `e5f5f8cf-...` ("constellation floating on black velvet": void ground, 1-2px outlined particle field, weight-200 body, no cards or fills, scale not weight for hierarchy); Apple iPhone 18 Pro "Midnight hardware gallery" `40be36d7-7fe6-4451-9f2d-7ceccfd43be8` for the flat dark stage.
- **Core move:** **strokes only, no fills**. The panel has no wells; sessions are nodes (outlined shapes) joined by 1pt hairlines, laid out as a small star map that follows session count; the notch wings show a tiny outlined glyph per session. A very large, very thin (weight 100-200) headline numeral for the main usage figure. Iridescent hairlines: the stroke colour drifts slowly inside the violet-to-magenta band (270 to 300) so the accent feels alive without leaving the safe hue range.
- **Palette:** ground #06050D · well (rare, only for focus) #110E22 · ink #ECE8FA (16.9 g) · secondary #B1AACB (9.2 g, 8.5 w) · alive #C58CFF (hue 270; 8.3 g) · subtle #8A83A8 (5.7 g, 5.3 w) · idle stroke #38335A (decoration). Do not use the #B58CFF I first tried: hue 261, only 25 degrees from Codex 236.
- **Type:** SF Pro Display UltraLight/Thin for the headline numeral, SF Pro Text Light body, SF Mono labels; all system. Tracking -0.04em above 40pt, per Dala.
- **Closed notch effect:** the notch wing glyph is a 1pt outlined shape (a stroke path, no fill, no blur); "alive" = stroke trace animating once around the outline (trim path, 600 ms, one-shot on state change). Cost: one animated stroke, cheap. Reduced motion: outline is simply drawn, no trace.
- **Panel effect:** the node-and-line star map; lines are 1pt strokes whose colour drifts via a slow gradient phase (a 20 s TimelineView at 15 fps maximum, only while panel is open and visible; cost: low, limited to a few strokes). Reduced motion: lines static at hue 280.
- **Twin:** none. A white-on-black inversion would be a different world.
- **Risks:** outline-only glyphs are less legible than filled ones at 14-18pt; keep strokes at 1.25pt minimum in the closed notch. Violet family is already held by Velvet (orchid 308): this one is cooler (270), pure black not plum, thin sans not serif, strokes not fills; closer than I'd like but a different material. 270 sits near the `acceptEdits` purple (260) and Lilac accent (267); the mode-tone tuning must move acceptEdits. "No cards" matches DESIGN.md. Needs a layout option (star map) the existing panel does not have: if the architect cannot give a pack a custom row layout, ship a reduced version: thin type + stroke glyphs + vertical hairline connectors only.

### 3.5 Machined (light, anodised hardware)
- **Inspired by:** Apple iPhone Duo `a73148b9-...` ("white gallery, device is the focal point", 28px radius, tonal layering) and iPhone 18 Pro `40be36d7-...`; Refero chip "Cinematic hardware". The brushed-metal rendering is the overdrive and is not in the source.
- **Core move:** material, not colour. The panel is a titanium plate; usage rings are **machined dials** with a conic specular sweep (angular gradient highlight), engraved numerals (inner shadow plus 1px highlight), bevelled rims. The closed notch gets a thin machined rim that catches a highlight.
- **Palette:** ground #DEDBD4 (titanium, warm) · well #EDEAE4 · ink #1B1A22 (12.5 g, 14.4 w) · secondary #4B4955 (6.4 g, 7.3 w) · alive anodised violet #7A2CB8 (hue 273; 5.3 g) · subtle #5E5C69 (4.7 g, 5.4 w) · idle #B3B0A9. The accent is both text ink and ring fill here; it does not need a separate alive ink.
- **Type:** SF Pro Display Medium and SF Pro Text (system); SF Mono labels; engraved numerals use a 1px white highlight below the glyph.
- **Closed notch effect:** a static 1pt rim with a fixed conic highlight (one gradient, no animation; cost negligible). "Needs you" nudges the highlight phase by ~40 degrees once. Reduced motion: highlight fixed.
- **Panel effect:** rings with an angular specular sweep that follows pointer hover (not time), so there is no perpetual animation; engraved numerals. Cost: an AngularGradient per ring, low. Reduced motion: highlight at fixed angle.
- **Twin:** it is itself a light pack; the dark twin would be Constellation's neighbour (anodised graphite) but not required.
- **Risks:** skeuomorphic material contradicts "no cards/borders" and DESIGN.md "Shapes" restraint; high chance of looking dated if overdone. Hue 273 again violet (third violet in the gallery with Velvet and Constellation); its light-titanium material is the difference. Contrast of alive on ground is 5.3: fine, but the specular highlight must never sit under text. Light packs have weak glow: this one has none by design.

## 4. Considered and dropped

- **Moss Voltage** (Wise 367c0c6e: forest ground + lime voltage): collides with Fern and Night.
- **Acid Slush multi-colour stickers** (Slush's own six-colour rule): breaks the one-alive-colour contract.
- **Blueprint/cyan wireframe**, **cobalt Mercury/Linear**, **ember Brex/Cursor**, **yellow Lamborghini**, **Superhuman golden hour** (418b374a-be64-44f0-b17e-1d45308c7e62): all land on Codex blue, Antigravity teal, Claude orange or amber.
- **Oxblood/crimson salon**: reads as Fault Red.

## 5. Ranking and recommendation

Ranked on "distinct world" first, then on safety and cost:

1. **Sticker Sheet**: the biggest break from every existing pack (outlined fills, hard shadows, loud numerals, light, no glow) and the cheapest effects (static flat shapes). Most Refero-grounded (Slush). Main risk is the outline/shadow exception to the rules and hue 327 near Fault Red; fallback accent #9747FF (hue 266).
2. **Phosphor**: unmistakable at a glance, closed-notch effect is a prerendered scanline mask, strong dev-tool fit. Needs a decision about monochrome secondary tones.
3. **Constellation**: most beautiful and most distinct in structure (strokes only, star map), but the layout option and low-fill legibility cost real work, and violet is a crowded family.
4. **Matrix**: very bold, but highest art cost (pixel sprites for each state and avatar) and hue 93 leans on Night.
5. **Machined**: weakest: skeuomorphic, third violet, risks looking dated.

**Recommend three: Sticker Sheet, Phosphor, Constellation.** They cover light/dark, three different alive hues (327, 152, 270), three different materials (flat die-cut, glowing mono phosphor, hairline strokes), and three different closed-notch effects (hard offset, scanline mask, stroke trace), none of which relies on a blur on the closed notch. If Constellation's layout is too costly, swap in Matrix as the third.

## 6. System asks (for the architect)

1. Per-pack **stroke/outline style** token (outline width, outline colour, hard offset shadow): Sticker Sheet and Constellation both need it.
2. Per-pack **avatar renderer** selection (pixel grid, outline path, die-cut chip) beyond the three avatar modes: Matrix, Constellation, Sticker.
3. Per-pack **overlay layer** (scanline tile, vignette, none) rendered above ground and below content, with a cheap prerendered path and a reduced-motion flag.
4. Pack declares whether **alive is fill-only** (Sticker: alive fill #FF3DA8 never as text; text uses `aliveInk`) so the contrast test checks the right pair.
5. Allow a pack to declare **monochrome tones** for git/mode secondary tones with glyph-based differentiation (Phosphor).
