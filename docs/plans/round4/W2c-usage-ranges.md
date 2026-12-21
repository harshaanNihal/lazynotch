# W2c: usage ranges (week, month stepping, rolling 30 days, year, all time)

Worktree `.claude/worktrees/gem-w2c`, branch `gem/w2c`. Read `docs/plans/round4/00-rules.md` first. Runs in parallel with W2a and W2b; touch only the files listed.

## Problem
The usage dashboard only shows a fixed rolling 30 days:
- `CostHistoryStore(windowDays: 30)` in `lazynotch/lazynotch/Services/Cost/CostHistoryStore.swift`;
- the scanners `ClaudeCostScanner` and `CodexCostScanner` use `windowDays`;
- `DailyCostReport.make(provider:buckets:windowStart:today:calendar:)` is in `lazynotch/lazynotch/Models/CostUsageModels.swift`.

Users want yearly and all-time totals and to step through months. Agent CLIs delete old transcripts (Claude Code cleans up after a configurable number of days), so "all time" also needs NotchDeck to keep the daily totals it has already seen.

## Owned files
- `lazynotch/lazynotch/Services/Cost/CostHistoryStore.swift`
- `lazynotch/lazynotch/Services/Cost/` scanners, only if the window parameter needs widening
- `lazynotch/lazynotch/Models/CostUsageModels.swift`
- new `lazynotch/lazynotch/Services/Cost/CostLedger.swift`
- `lazynotch/lazynotch/Views/Cost/CostDashboardView.swift`
- `lazynotch/lazynotch/Views/UsageDetailView.swift`
- `lazynotch/lazynotch/Core/AppSettings.swift`, for one key
- `lazynotch/lazynotch/Localizable.xcstrings`, for new strings with 5-locale translations (rule 7)
- new tests `lazynotch/Tests/CostRangeTests.swift` and `lazynotch/Tests/CostLedgerTests.swift`

## 1. Ledger (keep history after transcripts are deleted)
- **`CostLedger`:** a Codable `DayModelBuckets` per provider, stored beside the existing cost cache (same cache directory helper `cacheURL` in `CostHistoryStore`, file `<provider>-ledger.json`; Claude accounts use their own cache-file stem).
- **On every publish:**
  - merge `ledger` and `scanned`: for each day key the scanned buckets win; days missing from the scan come from the ledger;
  - then write back every **completed** day (any day before today) into the ledger.
- The ledger is never pruned: it's one small entry per day per model.
- Load it at store init. A missing or corrupt file means an empty ledger and never crashes.

## 2. Scan window
Widen the scan to **366 days** so a year is available from transcripts still on disk. The per-file offset cache keeps rescans incremental. Check that the first scan of a large history doesn't block the main thread; it already runs detached, so keep it that way.

## 3. Ranges
- **`CostRange` enum** (`Codable`, `Equatable`):
  - `.last7`
  - `.last30` (the default, today's behaviour)
  - `.month(offset: Int)`: a calendar month, where 0 is the current month and -1 the previous
  - `.year(offset: Int)`: a calendar year
  - `.allTime`
- **Reports:**
  - `.last7`, `.last30` and `.month` give a **daily** report through the existing `DailyCostReport.make` with the right `windowStart` and end. For past months the end is the last day of that month, so add an end-date parameter that defaults to today.
  - `.year` and `.allTime` give a **monthly** report: one entry per calendar month, keeping the same `DayEntry`/segment shape so the chart and stats reuse it. Add a granularity parameter, or a sibling `make(…granularity: .month)`.
  - All time starts at the earliest day in the merged buckets.
- **Persistence:** store the selected range kind in `AppSettings` (`costRangeKey`). Offsets reset to 0 on launch.

## 4. UI (`CostDashboardView` / `UsageDetailView`)
- **Range control:** a compact segmented control above the chart, following the existing pill style (`PanelPageTabs` / the provider tabs in `UsageDetailView`): **7D · 30D · Month · Year · All**.
- **Steppers:** for Month and Year, a stepper row `‹  November 2026  ›` with chevron buttons (SF Symbols, accessibility labels "Previous month" / "Next month" etc.). "Next" is disabled at the current period.
- **Chart:** daily bars for 7D, 30D and Month; monthly bars for Year and All. The hover tooltip shows the day or the month.
- **Stats row:** follows the range:
  - Today shows only for 7D and 30D; for the others, the first stat is the range total ("November 2026", "2026", "All time");
  - then tokens and top model for the range.
  - All time shows "since 9 Oct 2026", the earliest day.
- **Footer** (if the chart footer has date labels): start and end of the range.
- **Empty range:** a quiet "No usage in November 2026" line instead of an empty chart.
- Keep all colours and fonts on the existing tokens (`TerminalColors`, `.panelFont`, tabular digits). No new colours.

## 5. Tests
- **Ledger:** a day present only in the ledger (transcript gone) survives the merge; scanned data wins over the ledger for the same day; today isn't written to the ledger; a corrupt file gives an empty ledger.
- **Ranges:** month stepping across a year boundary (Jan ← Dec), leap February, a month's last day as the end, year offsets, all-time start = earliest bucket, `.last30` unchanged from today's report.
- **Monthly aggregation:** sums days into the right months, with segments ranked across the range.

## Acceptance
- The build succeeds and the full suite has no new failures.
- 30D looks and behaves exactly as today by default.
