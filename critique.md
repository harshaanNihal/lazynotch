Method: design review only (detector not applicable, native macOS SwiftUI)

# Critique: Fleet Variant C (`review/v-fleet-c`)

Target: Fleet header and tab row (`PanelPageTabs.swift`, `ExpandedPanelView.swift`, `ApproveAllSafeButton.swift`) inspected on Debug captures `after-fleet-permissions.png`, `after-fleet.png`, and `after-day-today.png`.

## Design Health Score

| # | Heuristic | Score | Key Issue |
|---|-----------|-------|-----------|
| 1 | Visibility of System Status | 4 | Headline (`4 agents need you` / `3 agents at work`) and read-only batch count read immediately on open |
| 2 | Match System / Real World | 4 | Natural language counts, lowercase durations, and standard macOS key glyph `⇧⌘↩` |
| 3 | User Control and Freedom | 3 | `F3`: switching from Fleet to Day swaps two distinct `QuietTabs` layouts (`size: .compact` vs `.top`) instead of keeping one continuous underline slide |
| 4 | Consistency and Standards | 4 | Reuses `PanelHeadline` role, `QuietTabs`, and `PanelTextAction` with zero new colors or chrome |
| 5 | Error Prevention | 4 | Only read-only requests are eligible for batch approval; destructive `DROP TABLE` stays isolated |
| 6 | Recognition Rather Than Recall | 4 | Visible key chip `⇧⌘↩` beside the batch action; active tab underlined |
| 7 | Flexibility and Efficiency | 3 | `F1`: when `ApproveAllSafeButton` is absent, `HStack(spacing: 8)` + `Spacer(minLength: 4)` still reserves ~20pt of trailing spacing against the headline |
| 8 | Aesthetic and Minimalist Design | 3 | `F2`: `ApproveAllSafeButton` text baseline sits slightly low relative to the 20pt New York headline cap height on `.firstTextBaseline` |
| 9 | Error Recovery | 3 | `F4`: redundant `.accessibilityLabel` applied twice on `ApproveAllSafeButton` and no `PanelPageTabs` layout tests covering the two-row vs one-row branch |
| 10 | Help and Documentation | 3 | Accessibility hint documents `Shift Command Return`; no cluttering inline prose |
| **Total** | | **35/40** | **Good** |

## Design Specificity Verdict

Authored specifically for Notchfly ("The Firefly Jar"): pure `#000000` top band giving way to `#0a0d1a` night field, New York semibold headline taking Needs-You Amber only when agents wait, Firefly Lime reserved for the batch read-only approval action, and quiet text tabs anchoring the flock strip directly below. Aux tabs (`Day`, `Screens`, `Rewrite`) retain the single-row tabs + amber guide-word layout untouched.

## Overall Impression

Moving the Fleet headline and `Approve N read-only` action onto the top row gives the urgent triage moment first claim on attention while keeping `"Fleet"` flush-left with the headline and `SessionListView` unobstructed below the flock strip. The layout holds cleanly in both the 4-needs-you state and the 3-at-work state (`ApproveAllSafeButton` absent, Moon Ink headline alone).

## What's Working

1. **Immediate triage pairing:** Putting `4 agents need you` (Needs-You Amber) and `Approve 2 read-only ⇧⌘↩` (Firefly Lime) on row 1 removes the old action row from between the flock strip and the session list, freeing vertical space for the 4-agent list.
2. **Clean fallback when nothing needs you:** In `after-fleet.png` (`3 agents at work`), the top row drops the action cleanly and shows the Moon Ink headline alone above the quiet tabs.
3. **Aux tab stability:** `after-day-today.png` shows `Day` unchanged with tabs on top and `4 needs you · 3 busy` guide words right-aligned.

## Findings

- **[F1 · P2 · H7] Dead trailing spacing when `ApproveAllSafeButton` is hidden:** `PanelPageTabs.swift` wraps `ApproveAllSafeButton` inside `HStack(spacing: 8 * panelScale)` with an unconditional `Spacer(minLength: 4)`. When `count == 0`, SwiftUI still reserves `16 * panelScale + 4` of trailing spacing, shrinking the headline's available width in verbose locales. **Fix:** Use `spacing: 0` on the top-row `HStack` and render the `Spacer(minLength: 10 * panelScale)` + `ApproveAllSafeButton` only when `safeApprovalCount > 0`.
- **[F2 · P2 · H8] Optical vertical alignment on row 1:** On `.firstTextBaseline`, the 11pt `PanelTextAction` well (`minHeight: 24 * panelScale`) hangs slightly low beside the 20pt serif headline. **Fix:** Test `.center` alignment on the top-row `HStack` so the 24pt hover well and 24pt headline box center optically, while keeping baseline-clean padding.
- **[F3 · P3 · H3] Tab underline transition across Fleet ↔ Day:** Switching from Fleet (`size: .compact`) to Day (`size: .top`) swaps two separate `QuietTabs` views. **Fix:** Keep explicit `.animation(selectAnimation, value: selection)` and `.transition(.opacity)` so transitions stay crisp and still under Reduce Motion / `.still`.
- **[F4 · P2 · H9] Redundant accessibility label and missing pure logic coverage:** `ApproveAllSafeButton.swift` sets `.accessibilityLabel` both in `PanelTextAction` init and via an outer `.accessibilityLabel` modifier; `PanelPageTabs` lacks unit tests for `showsFleetMasthead` / `safeApprovalCount` gating. **Fix:** Remove the duplicate modifier and add unit tests for the new pure helpers.

## Persona Red Flags

- **Alex (Power User):** Batch shortcut `⇧⌘↩` is immediately visible on row 1 beside the urgent headline even when inspecting a single session's feed, so Alex no longer has to navigate back to the multi-session picker to trigger read-only approval.
- **Sam (VoiceOver / Keyboard):** Reading order puts the headline (`isHeader`) first, followed by the batch action (`Approve N read-only`, hint `Shortcut: Shift Command Return`), then the tab bar. Duplicate `.accessibilityLabel` on `ApproveAllSafeButton` should be cleaned up.
