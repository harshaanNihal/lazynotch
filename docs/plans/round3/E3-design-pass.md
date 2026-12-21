# E3. Bring the remaining upstream chrome onto the night palette

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-e3`, branch `gem/e3`. Runs after E1 is merged.

Source: `docs/plans/round3/audit-gemini.md` section 2 (rows "Near-amber…" and "Off-system pure white…") and section 4 row "Show Agent When Idle". Read `DESIGN.md` first.

1. **One Amber Rule**: `HookHealthRow` broken state and the broken-hook dot on the closed ear (`NotchContentView` `showBrokenHookDot`) use `TerminalColors.red` (an error), not `NightPalette.needsYou`. `ProcessingSpinner` default is already lime. `QuestionPromptView` permission cards: a permission request IS "needs you", so its accent becomes `NightPalette.needsYou` for every provider (replace `provider.accentColor`/`deepAccentColor` there). Leave provider colours in charts (`UsageDetailView`, `CostDashboardView`), account badge colours (user-chosen) and `FileChipText` language colours alone.
2. **Night ink**: replace `Color.white` / `.white` text and fills with `NightPalette.ink` (text) or `NightPalette.well` (fills); replace the neutral grey tooltip `Color(red: 0.13, …)` in `CostDashboardView` with `NightPalette.well`; replace `TerminalColors.green` "OK" states with `NightPalette.glow`. Keep `TerminalColors.red`.
3. **Borders**: remove 1 pt content borders/strokes listed by the audit (`QuestionPromptView` cards, `SettingsGeneralView`, `ClaudeAccountSettingsView` white ring, `CostDashboardView` tooltip) and `Divider().background(Color.white.opacity(…))` separators, using spacing or `NightPalette.well` backgrounds instead. Keep focus rings and the flock baseline.
4. **Type**: `PanelStyle.swift` default design becomes `.rounded`; plain `.system(size:)` text in panel views goes through `.panelFont`. Keep monospaced fonts in code blocks (`MarkdownRenderer`, `FileChipText`) and `.monospacedDigit()` for numbers.
5. **"Show Agent When Idle"**: its real effect is hiding both ears when no agent runs. Rename the row to "Show ears when no agent is running" (same key, same behaviour, update the help text if any).

## Owned files
The files the audit lists for these rows, nothing in `Planner/`, `Clips/`, `Intents/`, `MCP/`.

## Acceptance
- `rg -n "Color\.white|\.foregroundColor\(\.white\)|Color\(red: 0\.13" lazynotch/lazynotch` returns only intentional exceptions you list in the report.
- `TerminalColorsTests` and any colour tests updated; build passes; full suite passes. Attach no screenshots (you can't run the app); list every visual change in the report so the planner can check it.

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: "Rules for all five plans" (G1 to G4) and the block "Planner corrections (E3)". Every numbered correction there is binding and overrides this plan.
