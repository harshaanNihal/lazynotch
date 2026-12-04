# Theme decisions (owner, 2026-12-04)

- **Concept board** (`design/themes/index.html`): approved; build the two-layer system as shown.
- **Daylight:** keep lime and amber bright as *fills* and give every avatar a thin dark ink ring for its 3:1 shape contrast on light. Text uses separate ink values at ≥ 4.5:1.
- **Fonts:** Rounded, System, Serif and Mono are available in every pack through Customize.
- **Neo Mirai:** the owner is logging in to impeccable. Read the world with `impeccable world neo-mirai --print`, check its licence for GPL-3.0 embedding, then build it with the other packs.
- **Badge avatar:** project initials; when two projects share an initial, use the first two letters.

## Neo Mirai (from the owner's references, 2026-12-04)
**Sources:**
- https://impeccable.style/neo-mirai/ and its stylesheet, saved as `design/themes/neo-mirai-ref/neo-mirai-styles.css`;
- the brand toolkit: https://impeccable.style/assets/openai_image_2_brand.jpg;
- the hi-fi page: https://impeccable.style/assets/openai_image_2_hifi.jpg.

Impeccable login is unavailable, so this replaces `impeccable world`.

**Brand swatches:** Ink #1D1F21 · Copper #B87533 · Persimmon #E25A2A · Gold #D4AF37 · Sand #F2E6C9 · Ivory #FFF6E6.

**CSS tokens (OKLCH):**
- paper 94% .035 78 · paper-deep 84% .06 73 · rice 97% .02 82;
- ink 18% .035 82 · ink-soft 32% .045 80 · ash 54% .04 80 · line 73% .055 77;
- gold 68% .145 74 · gold-bright 76% .165 80;
- sun 64% .19 43 · sun-deep 52% .17 38;
- night 17% .035 185 · night-soft 24% .04 170;
- ease cubic-bezier(0.16, 1, 0.3, 1).

**Fonts:** display "Chakra Petch", serif "Zen Old Mincho", mono "Azeret Mono" (all SIL OFL); the toolkit also shows Sora for body.

**Mapping to the notch** (the dark "agenda" side of the world, because the panel hangs from the black hardware band):
- **Panel:** ground Ink #1D1F21 (night teal-black allowed for raised surfaces); ink Ivory/Sand, secondary ash, rules in line/gold at low opacity.
- **Alive:** Gold. **Needs you:** Persimmon, the sun; unique in this pack and never offered as an accent.
- **Copper:** decorative only; never a state.
- **Avatar "Sun disc",** where shape carries mood:
  - working: a filled gold disc with a rising horizon line;
  - needs you: a persimmon sun inside a ring;
  - idle: a hollow ring;
  - asleep: an eclipse (a dark disc with a thin ring).
- **Signature:** feed rows hang on a thin vertical rail with ringed markers (the agenda timeline). The usage ring is a thin gold ring gauge (the "72%" component).
- **Type and shape:**
  - display: Chakra Petch, light, uppercase only for short titles;
  - data: Azeret Mono;
  - body: system;
  - pill buttons; square cards with thin rules.
- **Motion:** slow ease-out (`0.16, 1, 0.3, 1`); no bounce.

**Exception to "no bundled fonts in v1":** Chakra Petch and Azeret Mono are bundled (OFL) for this pack only, because they are its identity. CJK falls back to system fonts.

**Licence:**
- No imagery or illustrations are embedded, only colour values, font choices (OFL) and layout motifs.
- The Impeccable skill is Apache-2.0.
- Credit: "Neo Mirai pack inspired by the Impeccable Neo Mirai world" in About.
