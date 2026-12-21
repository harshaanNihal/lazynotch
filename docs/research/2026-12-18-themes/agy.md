# Notchfly Theme System Research & Pack Proposals (`agy-scout`)

## 1. Current Baseline (Observed in Repo)

From [DESIGN.md](../lazynotch-shots-island/DESIGN.md), [PRODUCT.md](../lazynotch-shots-island/PRODUCT.md), and [ThemePacks.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemePacks.swift):

- **6 existing packs:** `Night` (default dark, rounded, `.glow`, `.round`, `.lively`, `.soft` glow), `Daylight` (cool-blue light `#EEF2F9`, rounded, `.orb`, `.soft`, `.calm`, `.off` glow), `Minimal Mono` (near-monochrome dark `#0F1011`, `.default`, `.dot`, `.square`, `.calm`, `.off` glow), `Neo Mirai` (charcoal + gold `#D4AF37`, `Chakra Petch` + `Azeret Mono`, `.sunDisc`, `.square`, `.calm`, `.off` glow), `Lab` (warm carbon `#16140F` + sky `#9CC4E4`, `.monospaced`, `.monogram`, `.square`, `.calm`, `.off` glow), and `Fern` (moss `#131C11` + sage `#85B57E`, `.serif`, `.orb`, `.soft`, `.calm`, `.off` glow).
- **Gaps in the current matrix:**
  - **5 dark vs. 1 light:** Only `Daylight` is light (cool slate-blue); there is no warm-paper light pack and no crisp neutral-mineral light pack.
  - **Underused axes in [ThemeTypes.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemeTypes.swift):** `MotionStyle.still` and `GlowStyle.bright` are never used as pack defaults, and the `262°–345°` violet/orchid/rose hue range is untouched by any pack.
  - **Guardrail math in [ThemeColours.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemeColours.swift):** `minimumTextContrast = 4.5` (against both `ground` and `well`), `minimumShapeContrast = 3.0`, `hueClashDegrees = 25.0` around `#FFB454`.

---

## 2. Web Research

### A. Refero (`refero.design`) & Refero Styles

Refero ([https://refero.design](https://refero.design), [https://refero.design/styles](https://refero.design/styles)) catalogues production websites, iOS/web app screens, and AI-readable design systems (`DESIGN.md` / JSON / CSS tokens) rather than synthetic templates. Its style taxonomy groups visual systems into concrete aesthetic families, each capturing color systems (ground, surface, semantic ink hierarchy), font pairings/scales, corner radii, border/hairline usage, and component "Do's and Don'ts":

1. **Editorial & Print (`Editorial magazine`, `Swiss grid editorial`, `Cream & serif`):** Warm ivory/paper grounds, high-contrast serif headlines paired with restrained grotesks, hairline dividers, generous pacing, and low-chroma ink scales.
2. **Dark & Luminous (`Cinematic dark`, `Premium dark`, `Dark with neon glow`):** Near-black or deep chromatic canvases (`#0A0D1A`-like surfaces) where depth comes from tonal step-ups and controlled neon/phosphor accents rather than drop shadows.
3. **Brutalist & Retro (`Brutalist`, `Retro web`, `Bauhaus geometry`, `Pixel fonts`, `Sharp corners`):** 0–2pt corners, exposed structural alignment, monospace data/labels, stark high-contrast ink pairs, and deliberate geometric iconography.
4. **Minimal & Monochrome (`Minimal & clean`, `Quiet luxury`, `Black & white only`):** Single-accent discipline, stripped-back chrome, typography-first hierarchy, and silent surfaces.
5. **Organic & Tactile (`Earthy terracotta`, `Film grain & photos`, `Warm indie SaaS`, `Everything rounded`, `Frosted glass`):** Botanical/earth pigments, paper/grain surface warmth, and soft continuous radii.

### B. 2025–2026 Mac Developer Tool & Terminal Theming Trends

1. **Cross-Stack Unified Aesthetics & Light/Dark Twins:** Developers expect their terminal, editor, and launcher (`Ghostty`, `Zed`, `Warp`, `Raycast`) to share one cohesive palette and auto-switch cleanly between matched **light/dark twins** (e.g., **Flexoki** warm paper/ink twins at [https://github.com/kepano/flexoki](https://github.com/kepano/flexoki), **Rosé Pine / Dawn** at [https://rosepinetheme.com](https://rosepinetheme.com), **Everforest** at [https://github.com/neuromaancer/everforest_collection](https://github.com/neuromaancer/everforest_collection), **Kanagawa Wave/Lotus**, and **Catppuccin Mocha/Latte** at [https://github.com/catppuccin/warp](https://github.com/catppuccin/warp)).
2. **Native Appearance Hooks (`light:...,dark:...`):** `Ghostty` ([https://ghostty.org](https://ghostty.org)) and `Zed` ([https://zed.dev/extensions](https://zed.dev/extensions)) popularized declaring paired light and dark themes bound to macOS system appearance, replacing manual theme toggles.
3. **Tinted Grounds Over Neutral Charcoal:** Tools like `Tokyo Night` ([https://github.com/archcorsair/tokyo-night-warp-theme](https://github.com/archcorsair/tokyo-night-warp-theme)), `Oxocarbon` ([https://github.com/nyoom-engineering/oxocarbon](https://github.com/nyoom-engineering/oxocarbon)), and `Vesper` avoid `#000000`/`#808080` flat grey panels in favor of subtle warm-obsidian, pine, or deep-plum substrates with tinted off-whites.
4. **Wallpaper-Derived & Shareable Theme Studios:** `Raycast` Theme Studio ([https://ray.so](https://ray.so)) and `Zed` Theme Builder normalized shareable theme URLs/JSONs and wallpaper-sampled color tokens (matching macOS 26 Tahoe's heightened emphasis on adaptive system tinting).
5. **OFL Typographic Pairings:** Modern dev tools increasingly pair technical/editorial **OFL** typefaces—such as `JetBrains Mono`, `Geist` / `Geist Mono`, `Space Grotesk`, `Instrument Serif`, and `Newsreader`—to differentiate workspace modes without sacrificing tabular-numeral precision.

---

## 3. Forbidden Hue Clearance Reference

All five candidate accents below stay **≥ 26°–49°** clear of all reserved/brand hues (and Fault Red `#FF4D4D` at `0°`):

- **Needs-you Amber (`#FFB454`):** `33.7°`
- **Claude Orange (`#D97757`):** `14.8°`
- **Codex Blue (`#666FF1`, from [ThemePacks.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemePacks.swift#L98)):** `236.1°`
- **Devin Yellow (`#F5CC42`):** `46.3°`
- **Antigravity Teal (`#4FC3D7`, from [DESIGN.md](../lazynotch-shots-island/DESIGN.md#L164)):** `188.8°`

---

## 4. Five Original Theme Pack Candidates

> **Band rule:** In every pack below, `bandBlack` remains `#000000`. Light packs use high-contrast band inks (`#EAE4DA` / `#E4E9EF`) and keep `aliveFill` bright on the `#000000` band while darkening `aliveInk` on the light panel ground/surface (matching `Daylight`'s contract). No `#FFFFFF` or neutral `R==G==B` greys are used anywhere.

### 1. Vellum *(Light)*
- **Mood:** Warm cotton rag paper and botanical ink—an editorial daylight counterpart to `Fern` and `Lab` for sunny desks without blue glare.
- **Palette Hex by Role:**
  - `ground`: `#F6F1E7`
  - `surface` (`well`): `#E8E0D1`
  - `primary ink`: `#1F1A17` *(contrast 15.31:1 on ground, 13.14:1 on surface)*
  - `secondary ink`: `#594E45` *(7.17:1 on ground, 6.16:1 on surface)*
  - `accent / alive`: `#52C978` fill on `#000000` band (`9.98:1` on black; `H = 139.2°`, min `49.7°` from Antigravity teal) / `#1B6B36` darkened ink on light panel (`5.82:1` on ground, `5.00:1` on surface; `H = 140.2°`)
  - `subtle`: `#6E6257` for dim text (`5.26:1` on ground, `4.51:1` on surface); `#9E9285` for decorative baseline/idle shapes
- **Font Direction:** macOS `New York` (`.serif`) for headlines & figures + `SF Pro` (`.default`) for UI + `SF Mono` for machine text (or OFL `Newsreader` + `IBM Plex Mono`).
- **Corners / Motion / Glow:** `soft` corners · `calm` motion · `off` glow (thin `#1F1A17` avatar ring for shape contrast on paper).
- **Inspiration Sources:** Refero *Cream & serif* / *Editorial magazine* ([https://refero.design/styles](https://refero.design/styles)), Flexoki Light paper-and-ink system ([https://github.com/kepano/flexoki](https://github.com/kepano/flexoki)), Rosé Pine Dawn ([https://rosepinetheme.com](https://rosepinetheme.com)).

### 2. Dusk Violet *(Dark)*
- **Mood:** Velvet twilight plum with soft bioluminescent wisteria—extends `Night`'s "Firefly Jar" softness into the nocturnal violet spectrum.
- **Palette Hex by Role:**
  - `ground`: `#110E1A`
  - `surface` (`well`): `#1D182C`
  - `primary ink`: `#EAE4F5` *(15.35:1 on ground, 13.87:1 on surface, 16.91:1 on `#000000`)*
  - `secondary ink`: `#ACA2C4` *(7.92:1 on ground, 7.15:1 on surface, 8.72:1 on `#000000`)*
  - `accent / alive`: `#D29EFF` *(9.15:1 on ground, 8.26:1 on surface, 10.08:1 on `#000000`; `H = 272.2°`, min `36.0°` from Codex blue)*
  - `subtle`: `#8E82AB` for dim text (`5.38:1` on ground, `4.86:1` on surface); `#63597D` for decorative idle shapes
- **Font Direction:** macOS `SF Pro Rounded` (`.rounded`) + `New York` headlines + `SF Mono` machine text (or OFL `Plus Jakarta Sans` + `JetBrains Mono`).
- **Corners / Motion / Glow:** `round` corners · `lively` motion · `soft` glow (soft violet phosphor under working creatures).
- **Inspiration Sources:** Refero *Cinematic dark* / *Dark with neon glow* ([https://refero.design/styles](https://refero.design/styles)), Catppuccin Mocha / Rosé Pine Moon ([https://github.com/catppuccin/warp](https://github.com/catppuccin/warp), [https://rosepinetheme.com](https://rosepinetheme.com)), Tokyo Night Storm ([https://github.com/archcorsair/tokyo-night-warp-theme](https://github.com/archcorsair/tokyo-night-warp-theme)).

### 3. E-Ink Slate *(Light)*
- **Mood:** Swiss technical manual printed on cool mineral e-paper—zero bounce, crisp typography, high legibility in bright light.
- **Palette Hex by Role:**
  - `ground`: `#ECEFF2`
  - `surface` (`well`): `#DCE2E8`
  - `primary ink`: `#141A21` *(15.17:1 on ground, 13.41:1 on surface)*
  - `secondary ink`: `#45515E` *(7.02:1 on ground, 6.21:1 on surface)*
  - `accent / alive`: `#E885CC` fill on `#000000` band (`8.66:1` on black; `H = 317.0°`, min `43.0°` from Fault Red and `57.8°` from Claude orange) / `#8C236E` darkened plum ink on light panel (`7.05:1` on ground, `6.23:1` on surface; `H = 317.1°`)
  - `subtle`: `#55616E` for dim text (`5.48:1` on ground, `4.84:1` on surface); `#8C97A4` for decorative shapes
- **Font Direction:** OFL `Space Grotesk` (with `headlineFollowsPack: true`) + `SF Mono` (or OFL `JetBrains Mono`) for tabular data and machine text.
- **Corners / Motion / Glow:** `square` corners · `still` motion (instant, zero-distraction state shifts) · `off` glow.
- **Inspiration Sources:** Refero *Swiss grid editorial* / *Minimal & clean* ([https://refero.design/styles](https://refero.design/styles)), Zed Light / Ghostty minimal themes ([https://zed.dev/extensions](https://zed.dev/extensions), [https://ghostty.org](https://ghostty.org)).

### 4. Phosphor Harbor *(Dark)*
- **Mood:** Deep abyssal pine-slate and bright seafoam phosphor—a crisp late-night terminal aesthetic inspired by marine night charts.
- **Palette Hex by Role:**
  - `ground`: `#0A1314`
  - `surface` (`well`): `#132224`
  - `primary ink`: `#E1ECEB` *(15.59:1 on ground, 13.57:1 on surface, 17.40:1 on `#000000`)*
  - `secondary ink`: `#97B2B0` *(8.34:1 on ground, 7.26:1 on surface, 9.31:1 on `#000000`)*
  - `accent / alive`: `#6EE8BC` *(12.48:1 on ground, 10.87:1 on surface, 13.93:1 on `#000000`; `H = 158.4°`, min `30.5°` from Antigravity teal)*
  - `subtle`: `#7C9896` for dim text (`6.08:1` on ground, `5.30:1` on surface); `#4D6664` for decorative shapes
- **Font Direction:** OFL `Geist` for UI + OFL `JetBrains Mono` (or macOS `SF Mono`) for machine & tabular numerals.
- **Corners / Motion / Glow:** `soft` corners · `calm` motion · `bright` glow (first pack to showcase `GlowStyle.bright` out of the box).
- **Inspiration Sources:** Refero *Developer tool* / *Retro web* ([https://refero.design/styles](https://refero.design/styles)), Warp & Ghostty terminal collections ([https://github.com/warpdotdev/themes](https://github.com/warpdotdev/themes), [https://ghostty.org](https://ghostty.org)), Everforest dark ([https://github.com/neuromaancer/everforest_collection](https://github.com/neuromaancer/everforest_collection)).

### 5. Nocturne Rose *(Dark)*
- **Mood:** Smoked obsidian-plum and warm pearl-blush ink with sakura-rose highlights—high-craft "quiet luxury" studio aesthetic.
- **Palette Hex by Role:**
  - `ground`: `#161215`
  - `surface` (`well`): `#261F24`
  - `primary ink`: `#F2E7EC` *(15.39:1 on ground, 13.36:1 on surface, 17.42:1 on `#000000`)*
  - `secondary ink`: `#B8A3AE` *(7.86:1 on ground, 6.82:1 on surface, 8.89:1 on `#000000`)*
  - `accent / alive`: `#F28BB9` *(8.10:1 on ground, 7.03:1 on surface, 9.17:1 on `#000000`; `H = 333.2°`, `26.8°` from Fault Red, `41.6°` from Claude orange)*
  - `subtle`: `#9A848F` for dim text (`5.37:1` on ground, `4.66:1` on surface); `#66555E` for decorative shapes
- **Font Direction:** OFL `Instrument Serif` (or macOS `New York`) for mastheads + `SF Pro` for UI + bundled OFL `Azeret Mono` for tabular data.
- **Corners / Motion / Glow:** `square` corners · `calm` motion · `soft` glow.
- **Inspiration Sources:** Refero *Quiet luxury* / *Brutalist* ([https://refero.design/styles](https://refero.design/styles)), Rosé Pine ([https://rosepinetheme.com](https://rosepinetheme.com)), Oxocarbon ([https://github.com/nyoom-engineering/oxocarbon](https://github.com/nyoom-engineering/oxocarbon)).

---

## 5. Recommended Theme-System Features

1. **System-Synced Light / Dark Pack Twins:** Extend [ThemeStore.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemeStore.swift) from a single `packId` to an optional `(lightPackId, darkPackId)` pair tied to macOS `effectiveAppearance` (matching Ghostty's `theme = light:...,dark:...` and Zed's `"mode": "system"`), e.g., `Phosphor Harbor ↔ Vellum` or `Night ↔ Daylight`.
2. **Shareable Theme JSON Import / Export:** `ThemeOverrides` in [ThemeTypes.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemeTypes.swift) is already `Codable` (and `ThemeStore` already parses `NOTCHDECK_THEME_OVERRIDES` JSON in `DEBUG`). Exposing Copy/Import JSON (or a `notchfly://theme` URL, like Raycast's `themes.ray.so`) with automatic [ThemeColours.swift](../lazynotch-shots-island/lazynotch/lazynotch/Theme/ThemeColours.swift) contrast and `hueClashDegrees` validation makes themes shareable in dotfiles.
3. **Terminal / Editor Palette Importer (Ghostty & Zed):** Allow importing colors from `~/.config/ghostty/config` or Zed theme JSONs, automatically filtering out accents within `25°` of `#FFB454` or provider brand hues and tinting neutrals toward the imported ground so pure grey/white never leaks into the panel.
4. **Independent Font Family & Data-Face Picker in Customize:** Currently `ThemeOverrides.fontDesign` only swaps `Font.Design` (`rounded`, `system`, `serif`, `monospaced`) and clears `customFamily`. Exposing bundled OFL pairings (e.g., `Chakra Petch` + `Azeret Mono`, plus any new pack fonts) and `headlineFollowsPack` as independent overrides lets users mix e.g. `Vellum`'s paper palette with `Lab`'s monospaced mastheads.
5. **Focus-Bound Calm Pack Auto-Switch:** Let users optionally bind a low-stimulation pack (such as `E-Ink Slate` or `Minimal Mono` with `.still` motion and `.off` glow) to activate automatically while a **Day > Focus** timer is running, restoring their normal pack when the session ends.
