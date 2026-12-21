# UI slice review (NotchContentView, Views, UI, Theme, Mascots)

Paths are relative to `lazynotch/lazynotch/`. Read-only review. Nothing was run, so costs below are from code reading, not profiling. I skipped everything in docs/audits/2026-12-11-design-review/.

## 1. Every session event re-runs the whole 1290-line NotchContentView body, and the body repeats the same session work ~15x (risk)
- `NotchContentView.swift:183, 475, 1038, 1256`; `Services/SessionStore.swift:31`; `NotchContentView.swift:126-139`
- `SessionStore.sortedSessions` is a computed property that sorts `sessions.values` on every access. The sort reads `isProcessing` and `lastActivity` from every `@Observable SessionData` (`Models/SessionData.swift:52`). Observation therefore invalidates NotchContentView whenever any session's `lastActivity` bumps (lines 236/246/268 of SessionData). That happens on every hook event, including while the notch is collapsed and idle.
- Each re-run is also expensive. `spriteContent(for:side:)` (126) sorts, then calls `shortLabel` for each session (an O(n) scan each), then `MonogramLabel.numbers` (O(n^2)).
  - It is reached through `earLabelGrowths` (two sides) -> `countSide` -> `earShowsNeedsYou` x2, plus `rollCallSide`, `rollCallShown`, `slotView`, `spriteSlot` and `spriteAccessibilityLabel`.
  - `needsYouCount` (475) re-sorts and filters on each use.
  - `earSnapshots` (183) sorts again for `.task` and `.onChange`.
- Scenario: with 8-10 agents streaming tool calls, each event triggers one full body pass of ~15 sorts and ~15 label-numbering passes. The result is only a few ear values (sprite, count, growth, roll call).
- The same unmemoised pattern is in `Views/ExpandedPanelView.swift:447-448` (the `.task(id:)` argument and body are both a sort + map), `Views/PanelSettingsView.swift:579,626`, and `UI/QuestionPromptView.swift:186`. The last one reads the global `SessionStore.shared` instead of an injected store.
- Fix direction: compute one `EarModel` (sprite per slot, needsYou count, roll-call moods, growths) in a model or in `EarReadoutController`. Cache `sortedSessions` in `SessionStore` and invalidate it on mutation. Keep the collapsed ears in a small child view so expanded-panel state does not depend on it.

## 2. Navigation is seven independent @State vars with 49 hand-written reset sites (risk)
- `NotchContentView.swift:91-96, 626-720, 944-993, 1129`; `NotchContentView+CollapsedRing.swift`
- `showingPanelSettings`, `settingsPath`, `showingUsageDetail`, `usageDetailProvider`, `usageDetailClaudeAccountId`, `usageDetailTab`, `showingSessionActivity` and `auxPage` together encode one "which page" enum. There are 49 assignments across the two files.
- The reset sets differ per route. The `.notchDeckOpenPage` default branch (~line 695-700) clears `auxPage`, `showingUsageDetail` and `showingPanelSettings`. It does not clear `settingsPath` or `showingSessionActivity`. The `isExpanded` handler (~line 721) clears more. `notchDeckMoveSelection` clears `auxPage`, `showingUsageDetail` and `usageDetailProvider`, but not `usageDetailTab`.
- Scenario: a new route or setting that forgets one flag leaves two pages "on" at once. `ExpandedPanelView` receives 6 bindings and must decide precedence itself. The Esc handler at 629 already needs a compound condition to pick the right step back.
- Fix direction: a single `PanelRoute` enum (`fleet | session(id) | settings([SettingsScreen]) | usage(provider, account, tab) | aux(AuxPage)`) with `push/back/reset` on an observable model. It also removes about 100 lines from the view.

## 3. Upstream mascots tick at 30fps while idle in the closed notch (improvement, CPU)
- `Mascots/MascotView.swift:78`; `Mascots/MascotSheets.swift:52-60`
- `MascotSheets.bob(for: .idle)` is `(1.5s, amplitude 1.5)`, so `bob.amplitude > 0` makes the interval `1/30` for idle, working and waiting. The sprite frames themselves only change at 3-4 fps (`fps(key:task:)`, 38-49).
- At the 15pt ear size the bob is 1.5 * 15/22 = about 1pt, and the working bob is about 0.34pt. A 30fps display-linked timeline in `MascotView` therefore re-renders continuously for movement that is almost sub-pixel. This is the default resting state with mascots on and no pause (the pause fires only on `isAnimationPaused`, `held` or Still).
- Fix direction: cap the bob at 12-15 fps, or quantise `bobOffset` to a few steps and use `nextUpdate`.

## 4. The agenda ear keeps a 1 Hz clock, a font conversion and an EventKit poll alive in the collapsed notch (improvement, CPU)
- `Views/AgendaEar.swift:59-128` (also 22-30)
- `TimelineView(.periodic(from: .now, by: 1))` has no `isAnimationPaused` gate and no hide when expanded (the slots stay in the tree). Every tick calls `AgendaEarContent.resolve` and `PlannerStore.shared.events.map(\.start)`. It also runs `NSFontManager.convert(... .boldFontMask)` plus `NSString.size` in `width(of:)`, with a fresh `Duration.formatted` closure each time.
- The `.task` at the bottom is a 5-minute `reloadInBackground()` poll. It lives in a View, so there is one loop per instance with no shared owner (and a `fallback` ring ear).
- Scenario: the user picks Agenda for the ear. They get 86,400 body evaluations a day that only matter in the last minute of a focus timer or meeting. The tick keeps running during display sleep or panel occlusion.
- Fix direction: tick only while `FocusTimer` is running or a meeting is within an hour (otherwise `.everyMinute`). Cache measured widths per string. Move the planner poll into `PlannerStore`.

## 5. The motion and pause policy is copy-pasted, and one copy forgets the pause flag (bug-ish)
- Missing pause: `UI/WorkingIndicatorView.swift:22-100`, in `ShimmeringText`. Its `isEnabled`, `reduceMotion` and `shimmerActive` do not read `isAnimationPaused`, which no line of the file mentions. Its `runShimmerLoop` re-arms a 2.5s `withAnimation(.linear)` sweep plus 1s forever. The 1 Hz `TimelineView` around it is also unconditional.
- Correct copies: `UI/ProcessingSpinner.swift:15` and `Views/UsageBarView.swift:shouldPulse` each recompute `reduceMotion || ThemeStore.shared.resolved.motion == .still || isAnimationPaused` by hand.
- `NotchContentView.swift:188-250` repeats the same `isStill`/reduceMotion branching across `earAnimation`, `earTextAnimation`, `panelAnimation`, `islandAnimation`, `collapsedHoverAnimation` and both transitions.
- Scenario: while the panel is expanded and the display sleeps or the panel is occluded, the working indicator still ticks and sweeps. `AnimationVisibility` is meant to stop exactly that.
- Related waste: `Views/Fleet/SessionFeedView.swift:341` ticks every second per idle Claude row, but the body renders nothing until the last 60s of cache life (`seconds < 60`). Schedule from `cacheSecondsLeft` instead of ticking constantly.
- Fix direction: one `MotionPolicy` environment value (`animates`, `spring`, `pop`, `select`) built once from theme, Reduce Motion and `isAnimationPaused`.

## 6. UserPromptBubbleView parses markdown and stat()s files twice per render (improvement)
- `UI/UserPromptBubbleView.swift:27, 88, 143-149, 172-179`; `UI/FileChipText.swift:106-112, 177-200, 340-346`
- `promptAttributed` is a computed property. It runs `AttributedString(markdown:)` and `displayAttributed`, which calls `fileSizeLabel` (a `FileManager.attributesOfItem` stat) for every image link. It is evaluated once through `displayedAttributed` (line 27) and again through `isTruncated` (line 88, whenever the bubble is not expanded). `isTruncated` also compares two `AttributedString`s (O(length)).
- Scenario: a prompt with several pasted-image links runs the markdown parse and N stat calls on each body pass. Body passes come from hover and select state, scrolling in the session feed and parent updates.
- `PromptBubbleCache` already exists to hold per-render results but is not used for this. The "read on every display" comment at `FileChipText.swift:339` is deliberate for overwritten images, so cache the parsed markdown separately from the file-size labels.

## 7. Giant single-struct views mix layout, data shaping and IO (improvement)
- `Views/UsageDetailView.swift` (one struct from line 3 to 888, with report-building, tab logic and cost series), `Views/PanelSettingsView.swift:52-678` (also owns hook install status and `FileManager` probes at 643-668), `UI/QuestionPromptView.swift:4-760`, `NotchContentView.swift` (111 members), `Views/ExpandedPanelView.swift` (697 lines, one struct).
- Verified duplication:
  - The Antigravity quota to `UsageMetrics.periodDisplay(... isStale: $0 <= Date())` mapping is written twice, at `UsageDetailView.swift:447-451` and `574-578`. Neither copy is shared with the other periods path, so the staleness rule is in three places.
  - `Date()` is read inside computed properties at 142, 343, 450, 577 and 726.
  - The hook status and available-account probes in `PanelSettingsView.refreshHookStatuses` (655-668) are IO inside a view.
- Scenario: a change to "stale window" semantics must be made in several places. The only cache for report building is the hand-rolled `CostReportMemo` (924), with no tests mentioned for it.
- Fix direction: move the report assembly and hook-status probing into small models (`UsageDetailModel`, `HookStatusModel`). Split `UsageDetailView` by tab, as `CostDashboardView` already does.

## 8. Resting creatures redraw at 4 fps in the closed notch even when nothing moves (improvement, low)
- `Views/GlowPetView.swift:93-99, 120-127`
- For idle, `defaultInterval` is 1/4. `animates(...)` returns true whenever `glow != .off`, so a resting creature with a glow runs `KeyframeAnimator` + `TimelineView` at 4 fps all day. This is lower cost than #3, but it is the continuous baseline for every ear creature, and the `pet(...)` build includes theme resolution each tick.
- Not verified: how much of the per-tick body is cheap versus allocated. This one needs profiling before any change.

## 9. Island timers use display-link schedules for 1 Hz clocks (improvement, low)
- `Views/Island/IslandEars.swift:60`, `Views/Island/IslandProgressLine.swift:39`, `Views/Music/MusicView.swift:134`, `Views/Island/IslandPlayerView.swift:104`
- `.animation(minimumInterval: 1 / 0.5, paused:)` still rides the display-link scheduler, while `.periodic(from:by:)` as used elsewhere (e.g. SessionFeedView) does not. They are paused correctly when idle, so this is a minor cost. Worth switching if #4 is addressed.

## 10. Dead code and unused views (no finding)
- I looked for types in Views, UI, Theme, Mascots and NotchContentView* that are named only at their definition. None turned up. I did not check unused methods or properties.

## Relevant files I did NOT read in full (skimmed with grep only)
- `Views/Cost/CostDashboardView.swift`, `Views/Cost/AgentHoursView.swift`, `Views/Cost/CostStats.swift`
- `Views/SetupView.swift`, `Views/PrivacySettingsView.swift`, `Views/DispatchView.swift`, `Views/DispatchStore.swift`
- `Views/EdgeGlow/EdgeGlowController.swift` (only timers were checked) and the other EdgeGlow files
- `Views/Signatures/*` (NeoRail etc.), `Views/Components/SynthVisualizer.swift`, `Views/Components/SoundPickerView.swift`
- `Views/Music/MusicView.swift` (only the timeline), `Views/Fleet/FlockStrip.swift` and `FlockRoster.swift` beyond the timelines
- `Theme/*` (only `ThemeStore.resolved` was inspected), `Mascots/MascotArt.swift`, `Mascots/MascotCatalog.swift`
- `UI/MarkdownRenderer.swift`, `UI/FileChipText.swift` beyond the cited ranges, `NotchContentView.swift` lines 260-440 and 840-940 (layout, wake glow and back-button logic)
- `Services/SessionStore.swift` was read only around the cited properties (outside my slice)
