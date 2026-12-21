# Notchfly polish backlog (night theme, build 0.17.2)

Finding IDs match `critique.md`. Every fix is polish only:
- No palette change, except where a fix is marked "colour change, needs owner OK". Claude orange and the provider colours stay untouched.
- Every feature stays.
- Mascot code stays in `Mascots/`, with the one `GlowPet` hook.

**Status:** *Safe* means a worker can ship it. *Owner* means the owner decides first, because it is a colour change, a visible layout change, a removal, or it touches the mascot boundary.

Paths are relative to `lazynotch/lazynotch/`.

## Ranked fixes

### 1. Focus timer overlaps the gear button (F1, `panel-day-focus.png`)

- **Surface:** collapsed notch, seen in the open panel. **Files:** `Views/Ears/CollapsedEarsRow.swift` (150-157). **Size:** S. **Status:** Safe. **Unit:** U1.
- **Problem:** with an ear slot on "Focus & next meeting", the agenda label keeps drawing in the black band while the panel is open. It covers the gear button, or the bell and pin when it is on the left.
- **Fix:**
  1. On the `.agenda` branch, add `.opacity(layout.isExpanded ? 0 : 1)` and `.animation(spriteVisibilityAnimation, value: layout.isExpanded)`. These are the modifiers `ringSlot` uses (201-202).
  2. Check every label state: running, paused, done and meeting.

### 2. Two focus clocks disagree by a second (F2, `panel-day-focus.png`)

- **Surface:** collapsed notch and island. **Files:** `Views/Island/ClosedNotchMode.swift` (57-58), `Views/AgendaEar.swift` (149-151). **Size:** S. **Status:** Safe. **Unit:** U1.
- **Problem:** the ear and the island truncate the remaining time; the Focus page rounds it up.
- **Fix:**
  1. Make `IslandLayout.time` round up with `Int(remaining.rounded(.up))`, as `PlannerFocusView.clockString` does.
  2. Delete `AgendaEar.timeString` and call `IslandLayout.time` instead.
  3. Add a test for this rounding. No existing test pins the truncation.

### 3. The most urgent usage note is the quietest text (F5, `panel-fleet.png`)

- **Surface:** usage footer. **Files:** `Views/UsageBarView.swift` (229-245). **Size:** S. **Unit:** U7.
- **Status:** the order and weight change is Safe. The red variant is an optional colour change that needs the owner's OK; it is not an accessibility fix.
- **Problem:** the "…weekly at 92%" note trails the reset text at medium weight in Dusk Slate Text. The same window is red on the Usage page and in the ring.
- **Fix:**
  1. When the tightest window is at or above `ThemePalette.usageCriticalPercent`, put the note before the reset text and set it semibold.
  2. Optional, owner only: use the fault ink, under the existing usage-red rule.

### 4. Two equal serif headlines on the session view (F4, `panel-session.png`)

- **Surface:** session feed. **Files:** `Views/Fleet/SessionFeedView.swift` (282). **Size:** S. **Status:** Owner (visible type change). **Unit:** U2.
- **Fix:** set the session name in serif semibold at 16pt rather than 20pt. Keep Moon Ink, the kicker and the meta line. The Fleet headline then stays the only 20pt line.

### 5. Three left content edges (F3)

- **Screenshots:** `panel-fleet.png`, `panel-day-today.png`, `panel-clips.png`. **Size:** M. **Status:** Owner (DESIGN.md lists a known gap with no value chosen).
- **5a, unit U8:** add `PanelMetrics.contentInset` in `UI/PanelStyle.swift`, scaled by `panelScale`. Apply it to the shell: Fleet, Music, Usage and the tab labels. The recommended value is 22pt, where the tab labels already sit, so the tab row does not move. Record the value in DESIGN.md.
- **5b, after U8:** each page unit swaps its own leading-inset lines for the constant, in its own files:
  - U3: Day. Its 6pt inset is not scaled today.
  - U4: Screens.
  - U5: Rewrite.
  - U6: Settings.

### 6. Usage stacks two underlined tab rows (F6, `panel-usage.png`)

- **Surface:** Usage. **Files:** `Views/Cost/CostDashboardView.swift` (121). **Size:** M. **Status:** Owner (layout). **Unit:** U7.
- **Fix:** draw the range choice as a compact `SegmentedChoice` instead of `QuietTabs`. Keep the same order and labels.

### 7. An empty Day says "nothing" twice (F8, `panel-day-today.png`)

- **Surface:** Day › Today. **Files:** `Planner/PlannerTodayView.swift` (166-168). **Size:** S. **Status:** Owner (removes a label). **Unit:** U3.
- **Fix:** drop "Nothing due" when the headline is `.clear` or `.finished`. Keep it when events exist, and keep "Add a task".

### 8. Providers sits below the fold (F12, `panel-settings.png`)

- **Surface:** Settings index. **Files:** `Views/PanelSettingsView.swift` (238-244 and the section order). **Size:** S. **Status:** Owner (reorder). **Unit:** U6.
- **Problem:** Setup sends people to "Settings › Providers", but that row sits in the Connections group at the bottom of the list.
- **Fix:** move the Connections group directly under App.

### 9. The notch-mascot hint describes Off while the switch is On (F11, `panel-settings-appearance.png`)

- **Files:** `Mascots/MascotSettingsView.swift` (19). **Size:** S. **Status:** Safe. This is a copy change inside `Mascots/`. **Unit:** U6.
- **Fix:** "Shows mascots in the closed notch too. Off keeps the theme's creature there, whose mood reads at a glance."

### 10. The Edge glow child switches are not nested (F9, `panel-settings-alerts.png`)

- **Files:** `Views/EdgeGlow/EdgeGlowSettingsView.swift` (27 onward, the rows under `if enabled`). **Size:** S. **Status:** Safe. **Unit:** U6.
- **Fix:** add `.padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))` to those rows. This matches how `MascotSettingsView` nests its children.

### 11. Screens: date kicker, indent and clipped last row (F10, `panel-clips.png`)

- **Files:** `Clips/ClipsView.swift` (111-117 and the scroll content). **Size:** S. **Status:** Safe. **Unit:** U4.
- **Fix:**
  1. Set the whole date with `.panelKicker()`. The Lowercase Duration Rule covers durations, not dates.
  2. In grid mode, remove the header's extra `10 * panelScale` horizontal padding.
  3. Add bottom content padding equal to the fade height.

### 12. The cost disclaimer is hidden under the fade (F15, `panel-usage.png`)

- **Files:** `Views/Cost/CostDashboardView.swift` (71). **Size:** S. **Status:** Safe. **Unit:** U7.
- **Fix:** add bottom scroll padding equal to the fade.

### 13. Footer copy reads like an error (F16, `panel-session.png`)

- **Files:** `Views/UsageBarView.swift` (256). **Size:** S. **Status:** Safe. **Unit:** U7.
- **Fix:** change it to "Claude usage appears after the first reply".

### 14. Roll-call dots touch the mascot art (F7, `collapsed-idle-3.png`, `collapsed-working-5.png`)

- **Surface:** collapsed notch, only with "Use in the notch" on (off by default). **Size:** M. **Unit:** U1.
- **Files:**
  - `Views/Signatures/RollCallDots.swift` (16, `reach`)
  - `Views/Ears/CollapsedEarsRow.swift` (250-257)
  - `NotchContentView.swift` (335)
  - `Mascots/MascotView.swift`
- **Status:** Owner. It needs a width query from `Mascots/`, and the mascot width is not yet verified.
- **Fix:**
  1. Confirm the art's width first.
  2. Add a horizontal sibling of `MascotView.overhang` inside `Mascots/`.
  3. Pass it as an `extraOffset` to `RollCallDots`, and into `reach()` at `NotchContentView.swift:335`.
  4. `CollapsedEarsRow` already calls `overhang`, so `GlowPet` gains no hook.

### 15. The Notes masthead has an empty kicker slot (F13, `panel-day-notes.png`)

- **Files:** `Planner/PlannerView.swift` (44-45). **Size:** S. **Status:** Owner. **Unit:** U3.
- **Problem:** the section switch floats on its own row.
- **Decision needed:** DESIGN's kicker waiver names three data kickers, and the notes store keeps no saved time. Choose one:
  - a fourth data kicker, such as a word count;
  - moving the switch onto the Notes headline row.

### 16. "⌘1" shown twice (F14, `panel-rewrite.png`)

- **Files:** `Ask/AskView.swift` (378). **Size:** S. **Status:** Owner (removes a hint). **Unit:** U5.
- **Fix:** with a single entry, drop the ` · ⌘1` detail from the kicker. The row's key chip already shows it.

### 17. Command hints crowd the rounded bottom edge (`panel-rewrite.png`)

- **Files:** `Ask/AskView.swift` (83 and its container). **Size:** S. **Status:** Safe. **Unit:** U5.
- **Fix:** add `8 * panelScale` of bottom padding under `CommandHint`.

### 18. The "Open Reminders" arrow has no label (`panel-day-today.png`)

- **Files:** `Planner/PlannerTodayView.swift` (98-110). **Size:** S. **Status:** Safe. **Unit:** U3.
- **Fix:** add `.help(String(localized: "Open Reminders"))`. The accessibility label already exists.

## Work units

Each unit has one worker, one pass and one commit. No file appears in two units.
- No unit hand-edits `Localizable.xcstrings`; rebuild once after the merges.
- Recapture with `scripts/shots.sh night` after each unit.

| Unit | Surface | Fixes | Files (exclusive) | Ready now |
|---|---|---|---|---|
| **U1** | Collapsed notch | 1, 2, 14 | `Views/Ears/CollapsedEarsRow.swift`, `Views/AgendaEar.swift`, `Views/Island/ClosedNotchMode.swift`, `Views/Signatures/RollCallDots.swift`, `NotchContentView.swift`, `Mascots/MascotView.swift` | 1 and 2; 14 after owner |
| **U2** | Session feed | 4 | `Views/Fleet/SessionFeedView.swift` | after owner |
| **U3** | Day | 5b, 7, 15, 18 | `Planner/PlannerView.swift`, `Planner/PlannerTodayView.swift`, `Planner/PlannerFocusView.swift`, `Planner/PlannerNotesView.swift` | 18; the rest after owner / U8 |
| **U4** | Screens | 5b, 11 | `Clips/ClipsView.swift` | 11; 5b after U8 |
| **U5** | Rewrite and Dispatch | 5b, 16, 17 | `Ask/AskView.swift`, `Views/DispatchView.swift` | 17; the rest after owner / U8 |
| **U6** | Settings | 5b, 8, 9, 10 | `Views/PanelSettingsView.swift`, `Views/SettingsLayout.swift`, `Mascots/MascotSettingsView.swift`, `Views/EdgeGlow/EdgeGlowSettingsView.swift` | 9 and 10; the rest after owner / U8 |
| **U7** | Usage | 3, 6, 12, 13 | `Views/UsageBarView.swift`, `Views/Cost/CostDashboardView.swift` | 3 (order and weight), 12, 13; 6 after owner |
| **U8** | Panel shell | 5a | `UI/PanelStyle.swift`, `Views/ExpandedPanelView.swift`, `Views/Components/QuietTabs.swift`, `Views/PanelPageTabs.swift`, `Views/Music/MusicView.swift`, `Views/UsageDetailView.swift` | after owner picks the inset |

**How the inset work is ordered:**
- Do 5b only after U8 lands, because it uses U8's constant.
- If a page's inset turns out to live in a file not listed above, add that file to that page's unit only.

**Owner decisions:**
- 3 (optional red)
- 4
- 5 (the inset value)
- 6
- 7
- 8
- 14
- 15
- 16

## Not a polish fix: evidence gap

The `collapsed-error-*` shots show "done". This is because hook `PostToolUse` is always read as success (`Models/AgentObservation.swift:167-168`). As a result, `scripts/fire_state.sh error` cannot capture the red "failed" readout.

Fixing that is a behaviour change and is out of scope here. It needs either a `PostToolUseFailure` path or a fixture that produces a real failure.

## Music: no fixes proposed

Music scores 33/40. Leave it alone, apart from the shell inset in U8.
