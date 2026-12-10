# Audit: Fleet Variant C (`review/v-fleet-c`)

Scope: `notchi/notchi/Views/PanelPageTabs.swift`, `notchi/notchi/Views/ExpandedPanelView.swift`, `notchi/notchi/Views/Components/ApproveAllSafeButton.swift`, `notchi/Tests/FleetHeadlineTests.swift`.

## Audit Health Score

| # | Dimension | Score | Key Finding |
|---|-----------|-------|-------------|
| 1 | Accessibility | 4 | Headline carries `.isHeader`, `ApproveAllSafeButton` exposes single label + shortcut hint (`Shift Command Return`), `⇧⌘↩` chip is `.accessibilityHidden(true)`, `QuietTabs` keeps selection trait + reading order, Reduce Motion honored via `Motion.select` |
| 2 | Performance | 4 | `safeCount` computed once per `PanelPageTabs.body` evaluation over active `sortedSessions`; no views allocated when `safeCount == 0` |
| 3 | Appearance & Theming | 4 | Uses `PanelTypeRole.headline`, `NightPalette.glowInk`, `ThemeStore.shared.resolved.palette.needsYouInk`, and `TerminalColors.secondaryText` with zero hardcoded colors; amber remains strictly gated on `headlineNeedsYou` / `needsYouCount > 0` |
| 4 | Platform Conformance | 4 | Native SwiftUI `QuietTabs`, `PanelTextAction`, `PressableButtonStyle`, and `Motion.select`; no web-shaped controls or header tooltips |
| 5 | Adaptivity | 4 | Scales with `panelScale` (`1.0` and `1.125`); `headline` uses `.lineLimit(1)` + `.minimumScaleFactor(0.7)` + `.layoutPriority(-1)` with `Spacer(minLength: 10 * panelScale)` when `ApproveAllSafeButton` is visible, and reclaims full width when absent |
| **Total** | | **20/20** | **Excellent** |

## Platform Conformance Verdict

Pass. Reads and behaves as native macOS SwiftUI adhering to Notchfly's "The Firefly Jar" design system (`DESIGN.md` and `PanelTypeRoles.swift`).

## Localization Check

- No new user-facing string keys were introduced.
- Existing keys (`"%lld agents need you"`, `"%lld agents at work"`, `"All quiet"`, `"Approve %lld read-only"`, `"Shortcut: Shift Command Return"`, `"Fleet"`, `"Day"`, `"Screens"`, `"Rewrite"`, `"Dispatch"`) already include `en`, `ja`, `ko`, `vi`, `zh-Hans`, and `zh-Hant` entries in `notchi/notchi/Localizable.xcstrings`.

## Detailed Findings

- **P3 (Acceptable):** Switching between `Fleet` (`QuietTabsSize.compact`) and `Day`/`Screens`/`Rewrite` (`QuietTabsSize.top`) swaps two `QuietTabs` instances because the tab bar changes row position and horizontal inset (`0` vs `10 * panelScale`). Transitions respect `Motion.select` and snap immediately under Reduce Motion and `.still`.
- **P3 (Acceptable):** When `members.isEmpty`, `ExpandedPanelView.pageTabsHeader` passes `headline: nil` so `PanelPageTabs.showsFleetMasthead` returns `false` and `FleetEmptyState` owns the lone centered headline without repeating `"All quiet"`.
