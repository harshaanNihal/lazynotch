# W3: theme foundation (no visual change in Night)

Worktree `.claude/worktrees/gem-w3`, branch `gem/w3`. Read `docs/plans/round4/00-rules.md`, `docs/plans/round4/theme-decisions.md` and the "Track C" section of the round-4 plan below first. Starts after W2a and W2b are merged.

This wave builds the plumbing only. **Night must look pixel-identical afterwards.** The other packs exist as data behind a DEBUG flag so the plumbing can be proven; their UI comes in W4.

## 1. Model: new folder `lazynotch/lazynotch/Theme/`
- **`ThemePalette`:** a struct of `Color` roles. Fill these exactly from today's values for Night:
  - `bandBlack` (always #000; the hardware band);
  - `ground`, `groundLift`, `well`;
  - `inkPrimary` (#e6e8f2), `inkSecondary` (0.62, 0.65, 0.78), `inkDim` (#6d7499), `slateDeep`;
  - `aliveFill` (#e9f7a1) and `aliveInk` (the same in Night);
  - `needsYouFill` (#ffb454) and `needsYouInk` (the same in Night);
  - `fault` (TerminalColors.red);
  - `onAccent`: the creature's eyes, "!" glyph and send arrow, which use `ground` today;
  - `onBubble`: text on the blue prompt bubble, `primaryText` today;
  - `panelTop`, `panelMid`, `panelBottom`: today's `panelBackground` gradient stops;
  - provider and chart tones: claudeTone, claudeToneDeep, the chart shades, codex and devin tones (today's `TerminalColors` values);
  - mode colours: planMode, acceptEdits, autoMode, bypassPermissions, gitBranch, pullRequest, iMessageBlue, bubbleLink, green, claudeOrange (the account-badge option only).
- **`ThemeTypography`:** `design: Font.Design` (Night: `.rounded`) and an optional `customFamily: String?` (nil in Night).
- **`AvatarStyle` enum:** glow, orb, monogram, dot, sunDisc. Night uses glow.
- **`CornerStyle` enum:** round, soft, square, with a function `radius(_ base: CGFloat) -> CGFloat` (Night `round` returns base, i.e. today's values).
- **`MotionStyle` enum:** lively, calm, still. Night: lively.
- **`VoiceStyle` enum:** friendly, plain. Night: friendly.
- **`GlowStyle` enum:** off, soft, bright. Night: soft (today's).
- **`ThemePack`:** id, display name, palette, typography, avatar, corners, motion, voice, glow, `colorScheme` (Night `.dark`).
  - Static packs: `.night` (exactly today), and `.daylight`, `.minimalMono`, `.neoMirai` with values from `theme-decisions.md` and `design/themes/index.html` (read its CSS custom properties for Daylight and Mono, and the Neo Mirai section for that pack).
  - Daylight uses bright fills plus a thin ink ring on avatars: add `avatarRing: Color?` to the palette, nil in Night.
- **`ThemeOverrides`:** Codable, all optional: avatar, accent (an `AccentChoice` enum: lime, mint, glacier, lilac, orchid, each with fill and ink colours; take values from the concept page), font design, corners, motion, voice, glow.
  - Ground and ink are **not** overridable.
  - The accent replaces `aliveFill`/`aliveInk` only.
- **`ResolvedTheme`:** pack plus overrides; a pure function `resolve(pack:overrides:)`.
- **`@Observable @MainActor final class ThemeStore`:**
  - `static let shared`;
  - `packId` and `overrides`, persisted via `AppSettings` keys `themePackIdKey` and `themeOverridesKey` (Codable through the existing `UserDefaults.setEncoded` / `decoded` helpers);
  - `resolved: ResolvedTheme`, recomputed on change.
  - DEBUG only: the launch env var `NOTCHDECK_THEME=<packId>` overrides `packId` without persisting.

## 2. Plumbing (all call sites keep compiling unchanged)
- **`NightPalette`:** every member becomes a `static var` reading `ThemeStore.shared.resolved.palette`. `panelBackground` becomes a computed `LinearGradient` built from `panelTop/Mid/Bottom`.
- **`TerminalColors`:** all colour members become `static var` reading the palette, including the derived ones (`primaryText`, `secondaryText`, `dimmedText`, `subtleBackground` (`well.opacity(0.5)`), `hoverBackground`, the chart shade arrays) and `usageColor`. `AgentProvider.accentColor` and `deepAccentColor` read the palette too.
- **MainActor:** the target defaults to MainActor isolation. If any non-isolated code reads these, fix it minimally, for example by passing the colour in. Making the build compile is step one.
- **Code that captures colours once** must be changed to read live:
  - `CostSeries.providers` (`Views/Cost/CostDashboardView.swift`): a static computed var;
  - `Planner/PlannerStore.swift` ~L296: store a role, not a `Color`, or resolve when drawing;
  - `Views/EdgeFlash.swift`: set the layer colour inside `flash()`, not only in `ensurePanel`;
  - `UI/QuestionPromptView.swift` `makeNSView`: also apply `textColor` and font in `updateNSView`;
  - `UI/FileChipText.swift` L28–32: its private palette (orange and yellow, near-amber) moves to palette roles. Use non-amber tones in Night, e.g. the Claude/Devin tones, and keep distinct hues for file types.
- **Role split:**
  - creature eyes and "!" glyph (`GlowPetView.swift` ~L117 and ~L133) and the send arrow (`HerdrService.swift` ~L117) use `onAccent`;
  - user prompt bubble text uses `onBubble`;
  - ear creature, usage ring, `AgendaEar` and header buttons, which always sit on the black band, use **fixed band-safe values**: a new `palette.band*` role set that every pack defines as legible on #000. In Night these equal today's values.
- **No root `.id()`.** Theme changes must re-render by observation only.
- **Colour scheme:** apply `.preferredColorScheme(ThemeStore.shared.resolved.colorScheme)` at the root in `NotchContentView`.
- **Fonts:** `panelFont(size:weight:design:transform:)` changes its `design` parameter to `Font.Design? = nil`. `PanelFontModifier` resolves nil from `ThemeStore.shared.resolved.typography`, using `.custom(family, size:)` when `customFamily` is set (Neo Mirai only). The explicit `.monospaced` calls stay.
  - Replace the 16 raw `.system(size:)` fonts in `AgendaEar`, `UsageRingView`, `PanelHeaderButton`, `SetupView`, `FileChipText` and the badge in `GlowPetView` with `panelFont`/`panelIcon`. Keep the exact sizes and weights, and keep `.monospacedDigit()` where present.
- **Corners:** add `@MainActor func themedRadius(_ base: CGFloat) -> CGFloat` via the store, and apply it in the shared components only: `SettingsRowViews`, tab pills (`PanelPageTabs`), `PanelPillButton`, the session row and flock selection wells, and the `QuestionPromptView` cards. Night returns base values unchanged.
- **`PanelPageTabs` ~L38:** colour amber from a `needsYouCount > 0` input, not by matching the summary text. Pass the count from `ExpandedPanelView.flockSummary`'s source data.

## 3. Bundled fonts (Neo Mirai only)
The planner has already added `lazynotch/lazynotch/Resources/Fonts/ChakraPetch-{Light,Regular,Medium}.ttf` and `AzeretMono.ttf` (variable font), with their OFL texts. Families: "Chakra Petch" and "Azeret Mono".

Register them at launch with `CTFontManagerRegisterFontsForURL(url, .process, nil)` for every bundled `.ttf` (Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil)), called first thing in `AppDelegate.applicationDidFinishLaunching`.

## 4. Tests (new `lazynotch/Tests/ThemeTests.swift`)
- **Night pinned:** Night's palette values exactly equal the literal RGB values above, comparing components with a 0.002 tolerance via `NSColor(color).usingColorSpace(.sRGB)`.
- **Resolution:** overrides replace only their slots; ground and ink are never changed by overrides; the accent changes only the alive fill and ink.
- **Contrast:** a per-pack test. `inkPrimary` and `inkSecondary` on `ground` and `well` ≥ 4.5:1; needs-you ink on ground ≥ 4.5:1; WCAG relative-luminance helper inside the test file.
- **Amber check:** no `AccentChoice` fill is within ΔHue < 25° of needs-you while saturated.
- **Copy:** `PanelPageTabs` amber logic uses the count (test the pure helper).
- **Store:** `ThemeStore` persists and reloads pack and overrides (inject a `UserDefaults(suiteName:)`).

## Acceptance
- The full suite passes.
- Night is visually unchanged: the planner compares live captures before and after.
- With `NOTCHDECK_THEME=daylight`, the panel and closed notch are legible: the planner checks with screenshots.
- Switching packs at runtime (DEBUG menu or env) re-colours everything with no stale colours.
