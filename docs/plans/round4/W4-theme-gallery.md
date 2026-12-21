# W4: Themes gallery in Settings (packs ship with their UI)

Implementer: a Claude Sonnet agent in its own worktree. Read `docs/plans/round4/00-rules.md`, `theme-decisions.md`, and look at `design/themes/index.html`, the approved concept board, especially its "Settings › Appearance › Theme" panel.

## What exists (after W3)
- `lazynotch/lazynotch/Theme/`:
  - `ThemePack` with `.night`, `.daylight`, `.minimalMono`, `.neoMirai`, each with a `displayName`;
  - `ThemeOverrides`;
  - `ThemeStore.shared`, an observable that persists `packId` and `overrides`.
- `NOTCHDECK_THEME` is a DEBUG-only env override.
- Settings navigation: `Models/SettingsScreen.swift`, `Views/PanelSettingsView.swift` (`subScreen(for:)`, `navigationRow`), `Views/SettingsAppearanceView.swift`, and the row components in `Views/SettingsRowViews.swift`.

## Build
1. **Navigation:**
   - `SettingsScreen` gains `.themes`.
   - In `SettingsAppearanceView`, add a **"Theme"** row at the top, showing the current pack's name and a chevron, that pushes `.themes`. The sub-screen needs the `path` binding; pass it the way the plan for C7 describes.
   - Give `SettingsAppearanceView` a `ScrollView` so it can't clip.
2. **`ThemesSettingsView`:**
   - **Gallery:** a 2×2 grid of **pack cards**. Each card is a live mini preview rendered from that pack's value, not the global store:
     - a small black band with one creature in each of busy, needs you and resting (the existing `GlowPet`, coloured from that pack's palette; pass explicit colours or a pack parameter, don't read the global store);
     - two lines of sample text in the pack's ink and font;
     - the pack name.
   - **Selection:** the selected card has a clear selection mark (alive-ink outline, 2pt) plus a checkmark and an accessibility trait. Tapping a card sets `ThemeStore.shared.packId` and **clears overrides** (with a one-line note: "Customizations reset").
   - **Customize row:** below the grid, a "Customize" row that pushes `.themeCustomize`. It's a placeholder screen for W5 that, for now, shows "Coming next" text, or omit the row until W5. Prefer to omit it.
   - **Neo Mirai credit:** under the grid, a line "Neo Mirai is inspired by the Impeccable Neo Mirai world."
3. **About:** add the same credit line in Settings → About, next to "Based on lazyNotch (GPL-3.0)".
4. **Live switching:** changing a pack re-colours the whole panel immediately, with no restart and no `.id()` reset. Settings must stay open on the Themes screen while you tap packs.
5. **Docs:**
   - **PRODUCT.md:** replace the "Night is the only look" / "accent only" lines with the two-layer theming commitment (four packs plus per-element Customize; amber reserved; theme contract).
   - **DESIGN.md:**
     - add a "Theme contract" section (needs-you unique and never an accent; hardware edge black; ink ≥ 4.5:1; mood by shape as well as colour; Reduce Motion and Increase Contrast honoured);
     - add short per-pack sections for Daylight, Minimal Mono and Neo Mirai;
     - mark the existing Night rules as Night-pack rules.
6. **Strings:** "Theme", "Themes", the pack names, "Customizations reset" and the credit line get 5-locale translations (rule 7). Pack names may stay untranslated proper nouns, but still need catalog entries if they're `String(localized:)`. Simplest: keep pack names as plain verbatim `Text(verbatim:)`.

## Tests
- `SettingsScreen` back-action for `.themes`.
- Selecting a pack persists `packId` and clears overrides (inject a test `UserDefaults` suite).
- Previews render from the pack passed in, not the global store: a small unit test on the helper that builds the preview palette.

## Acceptance
- The build succeeds.
- The area tests and `LocalizationCoverageTests` pass.
- No DEBUG-only code is needed to switch packs any more. Keep `NOTCHDECK_THEME` for captures.
