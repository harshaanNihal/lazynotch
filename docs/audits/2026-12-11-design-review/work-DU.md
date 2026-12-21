# Approved work: DU (50 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## NF-13 · P1 · Polish
- What: `UsageBarView` nests `recoveryButton` inside `connectedButton` with an 11pt hit target
- Fix: Place `recoveryButton` as a sibling beside `connectedButton` in an `HStack` instead of inside `connectedView`, give it `.frame(minWidth: 24 * panelScale, minHeight: 24 * panelScale)`, and use `PressableButtonStyle()`. - **Suggested command:** `/impeccable harden` 
- Source: `lazynotch/lazynotch/Views/UsageBarView.swift:277-279,294-323`

## NF-14 · P1 · Polish
- What: `DayStripView` event capsules have `< 24pt` hit targets, no focus rings, and no per-event VoiceOver access
- Fix: Expand the capsule hit area to `>= 24pt` (`minWidth: 24`, `minHeight: 24` via `.widenHitArea`), apply `PressableButtonStyle()`, and expose event actions to VoiceOver (either via `.accessibilityActions` on `DayStripView` or individual `.accessibilityLabel(span.event.title)` buttons instead of `.ignore`). - **Suggested command:** `/impeccable harden` 
- Source: `lazynotch/lazynotch/Planner/DayStripView.swift:50-51,138-149`

## DU2 · P2 · Polish
- What: Text starts at three different insets from the panel edge: Today 18pt (12 + 6), Usage 12pt, and Notes about 23pt (the well at 12pt + 6 padding + 5 line-fragment padding).
- Fix: Use Today's 18pt as the edge. Add `.padding(.horizontal, 6 * panelScale)` to the `UsageDetailView` call in `usageDetailContent`. Set the Notes text view's leading inset so its first glyph lands at 18pt: `.padding(.horizontal, 1)` plus the 5pt line-fragment padding, and placeholder and footer `.padding(.horizontal, 6)`. Leave `auxPageContent` alone, because it also sets Music and Screens.
- Source: `Planner/PlannerTodayView.swift:74`; `Planner/PlannerNotesView.swift:33, 41, 52`; `Views/ExpandedPanelView.swift:572`

## DU3 · P2 · Polish
- What: The scroll view fades only at the top. The section under the chart is sliced flat at the panel's bottom edge (visible at y ≈ 413pt) with no scroll indicator, so the session and weekly rows look missing.
- Fix: Make the mask `[clear→black 10pt] · black · [black→clear 16pt]` by adding a bottom `LinearGradient(colors: [.black, .clear])` of `16 * panelScale` to the VStack.
- Source: `Views/UsageDetailView.swift:501-507`

## DU4 · P2 · Polish
- What: The stat subtitle "211M tokens · at API prices" wraps mid-phrase to "…· at / API prices" in both the Today and 30-day columns.
- Fix: Shorten each subtitle to "211M tokens" and set `lineLimit(1)`, then state "at API prices" once (see DU5).
- Source: `Views/Cost/CostStats.swift:62`; `Views/Cost/CostDashboardView.swift:299`

## DU5 · P2 · Polish
- What: Claude's figures ("$81.01", "$3,107.00") are API-price estimates but are shown as plain dollars, while token-based providers get "≈ $… at API prices". On a subscription plan this reads as a bill.
- Fix: Prefix "≈ " to the Claude cost values, and state the basis once in a 10pt `secondaryText` line under the chart's axis labels: "Costs are estimates at API prices."
- Source: `Views/Cost/CostStats.swift:61`

## DU6 · P2 · Polish
- What: The window stat title "30 days" goes through `.panelKicker()` and renders "30 DAYS". That breaks the Lowercase Duration Rule (Don't: uppercase a unit inside a kicker).
- Fix: Render data-bearing stat titles with `PanelKickerLine(head: "Last ", detail: "30d")` (likewise for 7d and 90d), so the duration keeps its lowercase.
- Source: `Views/Cost/CostStats.swift:51-55`; `Views/Cost/CostDashboardView.swift:289`

## DU7 · P2 · Polish
- What: `.chartLegend(.hidden)` and there is no other key, so the three or four orange shades (models, or accounts and providers in combined views) can be learned only by hovering.
- Fix: Under the axis labels, add a one-line legend built like the Focus legend (`PlannerFocusView.swift:343-361`): a 6pt rounded swatch, the model or series name and the share, 10pt `secondaryText`, at most 4 entries, then "+N".
- Source: `Views/Cost/CostDashboardView.swift:546`

## DU8 · P2 · Polish
- What: The four time axes use four styles: an uppercase tracked kicker ("12 NOV"), 9.5pt mono, 10pt medium rounded, and 10pt regular.
- Fix: Add one `panelAxisLabel()` modifier (10pt medium, `monospacedDigit`, `dimmedText`, no case transform) and use it on all four. Drop `.panelKicker()` from the cost chart's start and end labels.
- Source: `Views/Cost/CostDashboardView.swift:65`; `Planner/PlannerFocusView.swift:338`; `Planner/DayStripView.swift:186`; `Views/Cost/AgentHoursView.swift:281`

## DU9 · P2 · Polish
- What: The axis splits the window into thirds, which gives off-hour labels such as "12:20" and "15:40".
- Fix: Label whole hours: pick a step of 1, 2, 3 or 4 hours so there are 3 to 5 labels, place each at `fraction(for: hourDate)`, and position them by x offset instead of the Spacer HStack at `PlannerFocusView.swift:334-341`.
- Source: `Planner/FocusRiverLayout.swift:101-108`

## DU10 · P2 · Polish
- What: Axis times are hard-coded as `String(format: "%02d:%02d")`, so a 12-hour locale still sees 24-hour labels.
- Fix: Format with `date.formatted(.dateTime.hour(.defaultDigits(amPM: .narrow)))` to follow the locale.
- Source: `Planner/FocusRiverLayout.swift:107`

## DU11 · P2 · Polish
- What: The rail's "now · HH:mm" label and scrub caption are hard-coded to 24-hour, while the list rows and the now divider use `.dateTime.hour().minute()`. A 12-hour user sees "14:40" on the rail and "2:40 PM" in the row below.
- Fix: Make `formattedClockTime` return `date.formatted(date: .omitted, time: .shortened)`. Keep the 06/12/18/24 rail ticks as they are.
- Source: `Planner/DayStripLayout.swift:104`; `Planner/PlannerTodayView.swift:430`

## DU12 · P2 · Polish
- What: The legend's "2 waiting" counts agents that finished during Focus. Elsewhere "waiting" means needs-you, and the Quiet Focus line calls them "finished".
- Fix: Change the copy to "\(n) finished" so it matches "Focus · 3 finished".
- Source: `Planner/PlannerFocusView.swift:255`

## CN13 · P2 · Question
- What: **Defaults.** At 80% or more, the ring is a near-full Fault Red circle in every glance, for days at the end of a weekly window. It competes with amber as the band's loudest colour, against "Quiet until it matters".
- Fix: Owner (colour): decide whether the ring stays red from 80%, or holds Mist Ink until 95% and uses red only at 100%. The "95%" label already carries the number.
- Source: Views/Components/UsageRingView.swift:66-69
- Owner decision note (overrides the Fix where they differ): Use one threshold everywhere. I recommend 90% for red, with the number carrying the rest.

## DU14 · P2 · Polish
- What: The "TODAY" kicker carries no data. It repeats the selected tab and sits under the dateline. DESIGN keeps a kicker only when it carries data.
- Fix: Delete the `PlannerSectionHeader(title: "Today")` row and move its Open Reminders arrow to the trailing end of the dateline in `masthead`.
- Source: `Planner/PlannerTodayView.swift:115`

## DU15 · P2 · Polish
- What: "Allow Reminders" appears as a bare action with no reason, while Calendar gets a full headline. A first-timer cannot tell what it unlocks.
- Fix: Above the action, add one line in 11pt `secondaryText`: "Show your reminders as today's tasks." Use the same 4pt top gap as Allow Calendar.
- Source: `Planner/PlannerTodayView.swift:168-171`

## DU38 · P2 · Question
- What: A limits-strip entry at 95% is drawn in the same Mist Ink as one at 10%. The usage rows switch to Fault Red at 80%, but the strip does not.
- Fix: Owner decision: should strip entries at 80% or more take `usageColor(forPercentUsed:)`, as the rows do?
- Source: `Views/UsageDetailView.swift:905`
- Owner decision note (overrides the Fix where they differ): Follow the same threshold as the rows.

## DU13 · P3 · Polish
- What: "2 waiting" is the only legend item without a mark. Focus and break each get a 6pt swatch.
- Fix: Put a 6pt `GlowPet(mood: .idle)` in front of the third item, at `HStack(spacing: 4 * panelScale)` like the others.
- Source: `Planner/PlannerFocusView.swift:358`

## DU17 · P3 · Polish
- What: The two key hints live in two places. ⌘↩ is in the placeholder and disappears on the first keystroke; ⇧⌘↩ is in the footer and stays.
- Fix: Make the placeholder "Jot something down." only. Put both hints in the footer: "⌘↩ makes a task · ⇧⌘↩ sends to an agent", showing each part only when its feature is available.
- Source: `Planner/PlannerNotesView.swift:36-38, 71`

## DU18 · P3 · Polish
- What: "Connect your calendar to see what's next." ends with a period, but every other headline ("Nothing scheduled", "Standup in 5 min") does not.
- Fix: Drop the trailing period.
- Source: `Planner/PlannerTodayView.swift:60, 66`

## DU19 · P3 · Polish
- What: An event row is a 12pt line plus 4pt vertical padding, about 23pt and not scaled, which is under the 24pt target. Task rows reach 24pt through the checkbox frame.
- Fix: Give the row label `.frame(minHeight: 24 * panelScale)`.
- Source: `Planner/PlannerTodayView.swift:455-456`

## DU20 · P3 · Polish
- What: A rail capsule's hit shape is the capsule inset by -6, which is 17.5pt tall and 16pt wide at minimum.
- Fix: Use `.contentShape(Rectangle().inset(by: -9.25 * panelScale))` to reach 24pt, or set `.allowsHitTesting(false)`, since every event is also a list row.
- Source: `Planner/DayStripView.swift:145`

## DU21 · P3 · Polish
- What: When today has no timed events and tomorrow has one more than an hour out, the headline reads "Nothing more today", which implies there were events earlier.
- Fix: Return `.clear` whenever `timedEvents.isEmpty`, and keep `.finished` for days that had events.
- Source: `Planner/DayHeadline.swift:36`

## DU22 · P3 · Polish
- What: A long Today list scrolls with indicators hidden and no fade, so Tomorrow can be cut off flat.
- Fix: Apply the same 10pt top and 16pt bottom gradient mask proposed in DU3.
- Source: `Planner/PlannerTodayView.swift:23`

## DU23 · P3 · Polish
- What: Start, Pause and Resume have no keyboard shortcut. The island player uses Space for play and pause.
- Fix: Add `.keyboardShortcut(.space, modifiers: [])` to the primary control while the Focus page has the keyboard.
- Source: `Planner/PlannerFocusView.swift:417-424`

## DU24 · P3 · Polish
- What: The river axis is 9.5pt, below the 10pt caption floor of the type scale.
- Fix: 9.5 → 10 (folds into DU8).
- Source: `Planner/PlannerFocusView.swift:338`

## DU25 · P3 · Polish
- What: Day-strip event capsules use `.buttonStyle(.plain)`, so they show no hover and no press state. Every other tappable item on the page uses `PressableButtonStyle` with a hover change.
- Fix: Use `.buttonStyle(PressableButtonStyle())`, and on hover swap the stroke from `slate` to `inkPrimary` (an existing token, so no new colour).
- Source: `Planner/DayStripView.swift:147`

## DU26 · P3 · Polish
- What: The 34pt serif hero figure (Usage percentage, Focus clock) is not in the documented type scale, which lists serif only for 20pt headlines. Both sites set it by hand.
- Fix: Add a `figureHero` role (New York 600, 34pt, `monospacedDigit`) to `PanelTypeRole`, use it at both sites, and document it in DESIGN.md Typography.
- Source: `Views/UsageDetailView.swift:599`; `Planner/PlannerFocusView.swift:37`

## DU27 · P3 · Polish
- What: The provider row offers "All" and the range row directly below offers "All time", with different meanings.
- Fix: Rename the provider tab "Combined".
- Source: `Views/UsageDetailView.swift:874`

## DU28 · P3 · Polish
- What: The range tabs read "7D/30D/90D", while the same file's period labels say "7d/30d/90d", and app durations are lowercase everywhere else.
- Fix: Change the tab titles to "7d", "30d" and "90d".
- Source: `Views/Cost/CostDashboardView.swift:178-180`; `Views/Cost/CostStats.swift:15-17`

## DU29 · P3 · Polish
- What: Limits-strip entries are worded two ways: "Claude 64% weekly" (percent before the window) and "Antigravity session 95%" (window before the percent).
- Fix: Use one pattern, "\(name) \(window) \(n)%", giving "Claude weekly 64%" and "Antigravity session 95%".
- Source: `Views/UsageDetailView.swift:902-904`

## DU30 · P3 · Polish
- What: "stale data" says neither when the data is from nor why it is old.
- Fix: Replace with "as of " plus the time of the last good fetch, formatted with `.formatted(date: .omitted, time: .shortened)`, in 10pt `secondaryText`.
- Source: `Views/UsageDetailView.swift:591`; `Views/UsageRows.swift:54`

## DU31 · P3 · Polish
- What: The Antigravity empty state says "Open agy to load your quota. It updates whenever agy refreshes its status line.", using the CLI's binary name.
- Fix: Change to "Open Antigravity to load your quota. It updates each time Antigravity refreshes."
- Source: `Views/UsageDetailView.swift:454`

## DU32 · P3 · Polish
- What: "No turn logs" is internal jargon.
- Fix: Change to "No history yet".
- Source: `Views/Cost/AgentHoursView.swift:149`

## DU33 · P3 · Polish
- What: Keyboard focus on the cost chart draws a 1pt outline at 45% ink. That is an outline border and differs from the 2pt Moon Ink focus underline used elsewhere.
- Fix: Replace the overlay with a 2pt `NightPalette.ink` capsule under the plot (`.overlay(alignment: .bottom)`), matching `PressableButtonStyle` focus.
- Source: `Views/Cost/CostDashboardView.swift:551-553`

## DU34 · P3 · Polish
- What: Window totals show cents at four figures ("$3,107.00").
- Fix: Use whole dollars at $1,000 and above (`fractionLength(0)`), and keep cents below.
- Source: `Views/Cost/CostStatFormatter.swift:11-12`; `Views/Cost/CostStats.swift:66`

## DU35 · P3 · Polish
- What: The last bar's dashed cap (today still filling) has no explanation, and the end label shows the date ("11 DEC").
- Fix: When the last entry is today, label it "Today so far".
- Source: `Views/Cost/CostDashboardView.swift:63`

## DU36 · P3 · Polish
- What: Gutters and row gaps (6, 4, 8) are not multiplied by `panelScale`, so at the 1.125 scale the type grows while the grid stays put.
- Fix: Multiply each by `panelScale`, for example `.padding(.horizontal, 6 * panelScale)`.
- Source: `Planner/PlannerTodayView.swift:52, 74, 109, 143, 171, 177, 417, 419, 455-456`; `Planner/PlannerNotesView.swift:33, 41-42, 49-50`

## DU37 · P3 · Polish
- What: The masthead stacks and the dashboard section spacing (4, 2, 10, 8) are not scaled.
- Fix: Multiply by `panelScale`, as `sectionSpacing * panelScale` already does at line 462.
- Source: `Views/UsageDetailView.swift:589-597`; `Views/Cost/CostDashboardView.swift:44`

## DU39 · P3 · Question
- What: The 34pt hero percentage is always ink, while the same figure in its row below is coloured by threshold.
- Fix: Owner decision: should the hero follow `usageColor` at 80% or more?
- Source: `Views/UsageDetailView.swift:600`

## DU40 · P3 · Question
- What: "Allow Calendar" is the page's only main action but uses the `.normal` role. DESIGN gives the page's main action the `.alive` role.
- Fix: Owner decision: should onboarding actions use `.alive` (lime)?
- Source: `Planner/PlannerTodayView.swift:61`

## DU41 · P3 · Question
- What: There are 6 range options (7D, 30D, 90D, Month, Year, All time) under 4 provider tabs.
- Fix: Owner decision: should 90D and Year be dropped (Month steps back, All time covers the long view), leaving 4 ranges?
- Source: `Views/Cost/CostDashboardView.swift:115`
- Owner decision note (overrides the Fix where they differ): Four ranges: 7D, 30D, Month, All time.

## DU42 · P3 · Question
- What: The jars are a `palette.well` fill on the night field and barely show as shapes. They read as two loose dots, and they repeat the legend's "2 focus".
- Fix: Owner decision: keep the jars and give them a visible form, or drop them, since the legend already counts sessions?
- Source: `Planner/PlannerFocusView.swift:204-206`
- Owner decision note (overrides the Fix where they differ): Drop the jars. The legend already counts the sessions.

## DU43 · P3 · Polish
- What: Stat values use a fitted serif size from 19pt down, a second off-scale serif size.
- Fix: Add a `figureStat` role (New York 600, base 19pt, still fitted down) to `PanelTypeRole`, use it at line 291, and document it.
- Source: `Views/Cost/CostDashboardView.swift:194, 291`

## DU44 · P3 · Polish
- What: Row percentages and breakdown provider names are 14pt serif, a third off-scale serif size.
- Fix: Set the row percentages and the names in the 13pt Title role (rounded 600, `monospacedDigit` on the percentages).
- Source: `Views/UsageRows.swift:66, 127`; `Views/UsageDetailView.swift:823`

## DU45 · P3 · Polish
- What: Keyboard focus on the Agent Hours grid draws the same 1pt 45%-ink outline.
- Fix: Same fix as DU33: a 2pt `NightPalette.ink` capsule under the grid.
- Source: `Views/Cost/AgentHoursView.swift:185-187`

## DU46 · P3 · Polish
- What: The due-date preview and "Added for …" confirmation show a time ("Tomorrow 3:00 PM") without tabular digits, and the preview re-renders on every keystroke.
- Fix: Add `transform: { $0.monospacedDigit() }` to the `.panelFont(size: 10)`.
- Source: `Planner/PlannerTodayView.swift:160-161`

## DU47 · P3 · Polish
- What: `UndoToast` shows a count ("Moved 3 to tomorrow") without tabular digits.
- Fix: Add `transform: { $0.monospacedDigit() }` to its `.panelFont(size: 11, weight:)`.
- Source: `Planner/PlannerView.swift:101-102`

## DU48 · P3 · Polish
- What: The stat title becomes the hovered day ("Dec 4", "Dec 11") as the pointer moves, but `.panelKicker()` has no tabular digits, so the kicker's width jitters while scrubbing.
- Fix: Add `.monospacedDigit()` after `.panelKicker()` here (or inside the kicker role in `PanelTypeRoles.swift:66`, so every data kicker gets it).
- Source: `Views/Cost/CostDashboardView.swift:289`

## DU49 · P3 · Polish
- What: The tooltip's date title changes on every hover step without tabular digits; its rows below do use them.
- Fix: Add `transform: { $0.monospacedDigit() }` to the title's `.panelFont(size: 10, weight: .semibold)`.
- Source: `Views/Cost/CostDashboardView.swift:455-456`

