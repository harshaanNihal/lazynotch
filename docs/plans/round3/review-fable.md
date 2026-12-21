# Round 3 plan review (Fable)

Scope: D1 to D5 checked against `lazynotch/lazynotch` on branch `planner`. Read-only: no builds or tests were run. E1 to E3 are reviewed at the end of this file, under "Cleanup plans E1-E3".

How to read this file:

- Each plan has **Findings** (the evidence) and then **Planner corrections** (binding, numbered). An implementer only needs the corrections block.
- `[code]` means the point was checked against the cited code.
- `[platform]` means macOS, SDK or CLI behaviour that could not be run here. These are written as "test X, fall back to Y". Implementers cannot launch the app (rule 1), so every `[platform]` item is a manual check for the planner before commit.
- Line numbers are from the working tree at review time. `HerdrService.swift` and `ProcessDiscoveryService.swift` shifted by 2 to 5 lines while this review was being read, so every reference also names the symbol.

## Verdicts

| Plan | Verdict | The correction that matters most |
|---|---|---|
| D1 Clips | go-with-corrections | Default off (it reads a protected folder), cut dropped files, the 3 x 140 pt grid does not fit |
| D2 Focus and keep-awake | go-with-corrections | Chosen length is ignored by the idle clock; KeepAwake has no trigger and no stale guard |
| D3 Day | go-with-corrections | `addTask` must return a result; the `now:` parameter cannot work; wrap-up must move alarms |
| D4 App Intents | go-with-corrections | `nonisolated` intents; reload before answering; never read out `displayTitle` |
| D5 MCP | go-with-corrections | Entry point before `NSApplication`; half-close the socket; opt-in gate; copy the command instead of running `claude mcp add` |

Nothing is cut outright. Cuts inside plans: D1 dropped files, D3 note-line-to-task if its key path fails the first manual test, D4 `OpenNotchDeckIntent`, D5 the in-app `claude mcp add` runner.

## Rules for all five plans

- **G1 Isolation.** The project default is MainActor (`project.pbxproj:375` `SWIFT_DEFAULT_ACTOR_ISOLATION`). Value types and pure helpers that tests or nonisolated code call are declared `nonisolated`, like `PlannerEvent` (`PlannerStore.swift:9`) and `FocusKind` (`FocusTimer.swift:4`).
- **G2 Deinit.** Every new `@MainActor @Observable` class gets `nonisolated deinit {}` with the existing comment (`FocusTimer.swift:26-27`, `ClipboardHistory.swift:14-15`, `PlannerStore.swift:53-54`). Never put logic in a deinit.
- **G3 Settings are imperative here.** Nothing observes a setting to start a service. The toggle action calls start or stop (`SettingsGeneralView.swift:74-77` and `:93-100`, `PrivacySettingsView.swift:534-541`) and `AppDelegate` starts the service at launch if the key is on (`AppDelegate.swift:66-69`). Follow that pattern; do not add a `UserDefaults` observer.
- **G4 Rule 7 holds.** Recent strings ("Never touch", "Day section", "Show agents without hooks") are not in `Localizable.xcstrings`, and the coverage test only walks catalog keys (`LocalizationCoverageTests.swift:45-69`). Do not add catalog entries or new catalog files.

---

## D1. Clips

### Findings

**(a) Factual errors**

- a1 `[code]` The grid does not fit. Three 140 pt cells are 420 pt before gaps. The panel is 450 pt wide (`PanelStyle.swift:4`), its content width is 402 pt (`PanelStyle.swift:10-12`), and aux pages add 12 pt padding per side (`ExpandedPanelView.swift:710-716` `auxPageContent`).
- a2 `[code]` "Observe the setting the same way Rewrite's clipboard history is gated" describes nothing real (see G3). Rewrite is also not gated on setup completion (`AppDelegate.swift:66-69`).
- a3 `[code]` A registered default of `true` contradicts onboarding. New installs set the optional sections to false until the user picks them (`SetupState.swift:34-38`, `SetupView.swift:9-11`), and neither file is in the owned list.
- a4 `[code]` "One hover away" overstates it. Every collapse resets the page to Fleet (`auxPage = nil`, `NotchContentView.swift:594-609`), so the path is open panel, Clips tab, drag.

**(b) Traps**

- b1 The drag flag. The only collapse that can fire mid-drag is hover-collapse, which exists only when Expand on Hover is on (`NotchPanelManager.swift:546-549`, `:568-576`); a click-outside collapse needs a new mouse-down (`:464-475`). `[platform]` A local event monitor is not guaranteed to see the mouse-up that ends a drag dropped on another app, so `isDraggingClip` can stick and block hover-collapse for good.
- b2 `[platform]` `NSItemProvider(contentsOf:)` registers the file's content (PNG data), not a file URL. A terminal needs `public.file-url` to paste a path.
- b3 Click-to-copy. `writeObjects` needs `clearContents()` first. Writing an `NSImage` of a Retina screenshot converts it to TIFF on the main thread, and a screen recording has no `NSImage` at all. With Rewrite on, the copy also lands in clipboard history as a path string (`ClipboardHistory.swift:49-54`).
- b4 `[platform]` `.onDrag` on a `Button` does not start a drag. The cell must be a plain view.
- b5 `QLThumbnailGenerator` calls back off the main thread. `NSMetadataQuery` must start on main, and result reads need `disableUpdates()` around them. It also needs Spotlight indexing on the folder; without it the page stays empty.
- b6 `[code]` Dropped files only work with a pinned panel. The mouse-down that starts a Finder drag collapses an unpinned panel (`NotchPanelManager.swift:464-468`) and the collapse resets the page (`NotchContentView.swift:605`).
- b7 Tab row width. Five tabs and the summary share one `HStack` (`PanelPageTabs.swift:24-37`) in under 400 pt; my estimate is about 385 pt used.

**(c) Security and privacy**

- c1 The default screenshot folder is `~/Desktop`, which is protected for a non-sandboxed app (`lazynotch.entitlements`: sandbox off). `[platform]` The first file access (thumbnail, existence check, drag) raises the Desktop-folder consent prompt, and an ad-hoc signature re-prompts after each rebuild. `Info.plist:5-8` has no `NSDesktopFolderUsageDescription`. With default `true` and a start at launch, every upgrader would get that prompt without having asked for Clips.
- c2 `[code]` "What NotchDeck touches" lists each data source with its own toggle (`PrivacySettingsView.swift:117-119`). Clips needs a row there, and the file is not in the owned list.
- c3 Good as planned: references only, nothing copied or moved, "Remove" never deletes.

**(e) Cut**

- Dropped files (behaviour 2), because of b6.
- The `NSImage` on copy, the thumbnail cache, the "still exists" pass, and the drag flag with its monitor.

### Planner corrections (D1)

1. **Default off.** `showClipsSectionKey` gets no registered default; use `@AppStorage(AppSettings.showClipsSectionKey) = false`. Do not edit `registerDefaults`, `SetupState` or `SetupView`. Start `ClipStore` at launch only when the key is true, right after the ClipboardHistory block (`AppDelegate.swift:66-69`). Start and stop it from the toggle action (G3). Drop the "setup is completed" condition.
2. **Privacy row and usage string.** Add a toggle row "Reads your screenshot folder (names and thumbnails, memory only)" after `clipboardRow` (`PrivacySettingsView.swift:117`), shaped like `clipboardRow` (`:231-245`) with start/stop like `toggleClipboard` (`:534-541`). Add `NSDesktopFolderUsageDescription` to `lazynotch/Info.plist`. Both files join the owned list. `[platform]` Planner confirms the consent prompt appears only after Clips is switched on.
3. **Cut behaviour 2.** No `add(urls:)`, no drop target. The helper becomes `merged(found:hidden:limit:)` and the "dropped first" test goes.
4. **Grid.** `LazyVGrid` with three `.flexible()` columns (spacing 8) in a `ScrollView`, cell aspect ratio 140:88, sizes multiplied by `panelScale`. No fixed 140 pt width.
5. **Drag payload.** `.onDrag { NSItemProvider(object: url as NSURL) }`. `[platform]` Planner drag-tests Terminal, Ghostty, iTerm, Finder, Slack and a browser; fall back to `.draggable(url)` if a target rejects it.
6. **Drag guard without state.** No `isDraggingClip`, no event monitor. In `collapseFromHoverIfStillEligible` (`NotchPanelManager.swift:568-576`) reschedule while the left button is down, exactly like the `isTextEditingActive()` branch. Inject it beside the other providers (`init`, `:104-149`): `isMouseButtonDown: @escaping @MainActor () -> Bool = { NSEvent.pressedMouseButtons & 1 != 0 }`. One test in `NotchPanelManagerTests`.
7. **Copy.** `pasteboard.clearContents()` then `pasteboard.writeObjects([url as NSURL])`. No `NSImage`. Apps that take images read the file; terminals paste the path.
8. **Cell.** Not a `Button`: `.onTapGesture` plus `.onDrag` plus `.contextMenu`, with `.accessibilityAddTraits(.isButton)`, the planned label, and `.accessibilityAction(named: "Copy")`.
9. **Store.** Start the query on the main thread with `operationQueue = .main`; read results between `disableUpdates()` and `enableUpdates()`; no `fileExists` pass. Thumbnails load per cell in `.task(id: url)` and are assigned on the main actor; no cache type.
10. **Tabs.** Insert Clips after Day (`PanelPageTabs.swift:17`). Give the summary text `.layoutPriority(-1)` so it truncates before a tab does. `[platform]` Planner checks five tabs at the smallest panel scale.
11. `ClipStore` follows G2. `ClipStoreTests` as planned, minus the dropped-file cases.

**Verdict: go-with-corrections.**

---

## D2. Focus timer upgrades and keep-awake

### Findings

**(a) Factual errors**

- a1 `[code]` "Use the existing `customDuration` path" is not enough. `customDuration` is private and only set by `start(_:duration:)` (`FocusTimer.swift:34`, `:56-60`). While idle, `currentDuration` and `remaining(at:)` both return `selectedKind.duration` (`:52-54`, `:78-84`), and the chip text hard-codes "Focus · 25m" (`PlannerView.swift:305`). A 45-minute choice would show 25:00 until Start is pressed.
- a2 `[code]` There is no `FocusTimerTests` and no `AgendaEarContentTests`. The `resolve` tests live in `Tests/AttentionEarTests.swift:8-23` and call the current four-argument signature.
- a3 `[code]` A `false` default needs no registered default, so D2 has no reason to touch `registerDefaults`. The plan also puts its key at the same line as D1's (`AppSettings.swift:22`).

**(b) Traps**

- b1 `[code]` `extend(by:)` must grow the run length too, or the progress bar breaks: it draws `1 - remaining / timer.currentDuration` (`PlannerView.swift:280`). A running timer also has to reschedule its completion task through `run(kind:endsAt:)` (`FocusTimer.swift:91-104`).
- b2 `[code]` `.focusDone` needs a completion time. `complete` records none (`FocusTimer.swift:106-118`).
- b3 `[code]` Ear priority. `resolve` returns focus before meetings (`AgendaEar.swift:10-14`). If paused and done copy that, a timer paused by sleep (it never auto-resumes) hides the amber "meeting in 5 minutes" ear, and the usage ring, until someone opens Day. Correction 5 fixes the meeting half. The paused label still replaces the usage ring until the timer is resumed or reset; that is accepted as the cue that a session is paused, and is the planner's call.
- b4 `[code]` The ear's `label` helper takes only a string and uses a fixed system font, not `panelFont` (`AgendaEar.swift:51-59`).
- b5 The sleep test needs an injectable notification centre, as `NotchPanelManager` does (`NotchPanelManager.swift:106`). The observer cannot be removed in deinit (G2).
- b6 `[code]` KeepAwake has no trigger. The only session notification fires when the session count changes (`NotchPanelManager.swift:393-404`), not when a session starts or stops working. The 2-minute tail also needs a later re-check.
- b7 `[code]` Stuck sessions. `isProcessing` is plain state set by hook events (`SessionData.swift:39`, `:275-278`). A session with a known agent pid is ended when that process dies (`monitoredProcessId`, `SessionData.swift:137-139`; `reconcileProcessLiveness`, `LazyNotchStateMachine.swift:320-361`). A session without one (no host pid, or an unmonitored Codex session) can stay "working" forever, and an unbounded assertion then keeps the Mac awake all night.
- b8 The kernel releases power assertions when the process exits. No quit code is needed.

**(c) Security and privacy**

- Nothing beyond b7. The assertion reason is visible in `pmset -g assertions`; the planned string holds no user data.

**(e) Cut**

- Quit handling. Raw IOKit is optional (see correction 9).

### Planner corrections (D2)

1. **Focus length lives in `FocusTimer`.** Add `var focusMinutes: Int` backed by the defaults key `focusLengthMinutes` (15, 25, 45 or 60; default 25) and one helper `duration(for kind:)` used at `FocusTimer.swift:53`, `:59` and `:80`. `customDuration` stays for explicit durations and `extend`. The chip shows the chosen minutes (`PlannerView.swift:305`). The literal key `focusLengthMinutes` is a contract: D4 reads it.
2. **`extend(by:)`.** Running: `customDuration = currentDuration + delta`, then `run(kind:endsAt: endsAt + delta)`. Paused: same duration bump, `phase = .paused(kind:remaining: remaining + delta)`. Idle: no-op.
3. **Sleep.** `init(defaults:workspaceNotificationCenter: = NSWorkspace.shared.notificationCenter)`; observe `willSleepNotification` on `.main` and call `pause()` inside `MainActor.assumeIsolated` with `[weak self]` (pattern: `PlannerStore.swift:70-78`). Leave `nonisolated deinit {}` empty.
4. **Completion time.** `complete(.focus)` sets `private(set) var lastFocusCompletedAt: Date?`; `start` clears it.
5. **`resolve`.** Add `focusCompletedAt: Date? = nil`, defaulted so `AttentionEarTests.swift:8-23` still compile. Order: running focus, meeting within the lookahead, paused, done (under 60 s), nil. Put the new cases in `AttentionEarTests`.
6. **Ear rendering.** A small `HStack` of `Image(systemName:)` at 8 pt and the existing `label`. Keep the ear's fixed font. Add accessibility labels for both new states.
7. **KeepAwake shape.** A `@MainActor final class` with `start()` and `stop()`. `start` runs a 30-second repeating `Timer` (pattern: `ClipboardHistory.swift:23-29`) that evaluates `shouldHold` and takes or releases the assertion; `stop` releases at once. The toggle action calls them (pattern: `SettingsGeneralView.swift:93-100`). `AppDelegate` calls `start()` at launch only if the key is true, after `LocalServiceMonitor.shared.start()` (`AppDelegate.swift:62`). No terminate code.
8. **`anyWorking`.** Any `SessionStore.shared.sortedSessions` entry with `isProcessing || task == .working`. A session with a `monitoredProcessId` counts for as long as it is working, because a long silent build sends no hook events and must still hold the Mac awake. A session without one counts only while its `lastActivity` is within `KeepAwake.staleAfter` (60 minutes, a named constant); the trade-off is that such a session loses keep-awake during a silent tool call longer than that. `.waiting` never holds. Agents without hooks are out of scope; say so in REPORT.
9. **Assertion.** Either the planned IOPM call or `ProcessInfo.processInfo.beginActivity(options: .idleSystemSleepDisabled, reason:)` with `endActivity`, which takes the same assertion without an IOKit import. `[platform]` Planner confirms with `pmset -g assertions`.
10. **Settings.** In `AppSettings` add only the key constant, after `edgeFlashEnabledKey` (`AppSettings.swift:13`). Put the row after "Launch at Login" (`SettingsGeneralView.swift:111-116`) with an accessibility label and value like `:106-107`.
11. **Tests.** New `FocusTimerTests` (extend while running and paused, length sets the next run, sleep through the injected centre), new `KeepAwakeTests` (decision table with the tail), ear cases as in 5.

**Verdict: go-with-corrections.**

---

## D3. Day

### Findings

**(a) Factual errors**

- a1 `[code]` `addTask(title:)` returns nothing and silently gives up on an empty title, missing access, no default list or a save error (`PlannerStore.swift:109-126`). D5 must return the parsed due date and cannot.
- a2 `[platform]` `TaskPhrase.parse(_:now:calendar:)` promises something `NSDataDetector` cannot do. It has no reference-date or calendar input and resolves "tomorrow" against the real clock and system time zone. An injected `now` would be ignored, and tests built on it would fail.
- a3 `[code]` There is no `PlannerStoreTests` to extend. Only `PlannerEventDedupeTests` exists, and it builds `PlannerEvent` with the memberwise initializer (`Tests/PlannerEventDedupeTests.swift:23`).
- a4 `[code]` The notes editor is `TextEditor(text:)` (`PlannerView.swift:380`). It exposes no caret, so "the line under the caret" is not available as written.
- a5 `[code]` The Cmd-Return claim checks out. The panel approves a permission on Cmd-Return only when `canHandlePanelShortcut` is true, and that is false while a text view or text field is first responder (`NotchPanel.swift:95-105`, `:125-131`).

**(b) Traps**

- b1 `[code]` A task dated after today disappears. `todayTasks` keeps only undated tasks and those due before tomorrow (`PlannerStore.swift:259-263`). "call mom tomorrow at 5pm" is saved and never shown, which reads as a failed add.
- b2 Wrap-up and alarms. Feature 1 adds an absolute alarm at the due time. Changing `dueDateComponents` does not move it, so a rolled task alerts at the old time or not at all.
- b3 `[code]` Undo state. `PlannerTask` holds a `Date`, not components (`PlannerStore.swift:19-26`), so the snapshot must come from the `EKReminder`. The fetch spans every list (`:234`), recurring and shared ones included. `[platform]` Moving a recurring reminder's due date shifts its series.
- b4 `[code]` The event row is already one `Button` (`PlannerView.swift:175-212`). A Join pill inside it nests buttons, which is unreliable for clicks and for VoiceOver.
- b5 `[code]` `mergingDuplicates` keeps the first copy (`PlannerStore.swift:218-226`). The join link may sit on the copy it drops.
- b6 `[code]` The store's date-only convention is "no hour component" (`dueHasTime: components?.hour != nil`, `PlannerStore.swift:243`). The parser must produce components that match.
- b7 The hint parses on every keystroke. Building an `NSDataDetector` is slow; build it once.
- b8 `[platform]` `.onKeyPress` with Command inside a `TextEditor` in a non-activating panel cannot be tested by the implementer. Replacing the text in code can also move the caret.
- b9 Every `addTask` caller gets date parsing with no opt-out ("review PR 12/3"). The hint only covers the typed path. Accepted without a correction; the planner's call.
- b10 `[code]` EventKit threading. The reminders fetch calls back on a background queue and deliberately lets only `Sendable` values leave it (`PlannerStore.swift:228-249`). Wrap-up must not pass an `EKReminder` out of that callback. Reading `notes` for the join link adds work to the synchronous main-thread event fetch (`fetchTodayEvents`, `:191-215`); that is fine for one day of events but must not grow into a wider date range.

**(c) Security and privacy**

- c1 Join URLs come from invites that anyone can send. HTTPS plus an allow-list is right, but the host match must be exact or a dot-suffix: `host == "zoom.us" || host.hasSuffix(".zoom.us")`. A bare `hasSuffix("zoom.us")` accepts `notzoom.us`.
- c2 The "→ " prefix is written into the user's notes file (`PlannerNotes.swift:51-54`). It is content, not an icon, so rule 4 does not forbid it; correction 10 says so.

**(e) Cut**

- The `now:` parameter.
- Note line to task, if its key path fails the first manual test (b8).

### Planner corrections (D3)

1. **`addTask` contract.** `@discardableResult func addTask(title: String) -> TaskPhrase?` returns the parsed phrase when the reminder was saved and nil otherwise. The existing call (`PlannerView.swift:161-164`) compiles unchanged. D5 depends on this exact signature.
2. **`TaskPhrase`.** `nonisolated struct TaskPhrase: Equatable, Sendable` with `title`, `due: DateComponents?`, `hasTime`, and `static func parse(_ text: String, calendar: Calendar = .current) -> TaskPhrase`. No `now:`. One static `NSDataDetector`. Timed components are year, month, day, hour, minute; date-only components are year, month, day. If removing the match leaves an empty title, keep the full text as the title.
3. **Parser tests.** Derive expectations from the real clock (tomorrow is `startOfDay(Date())` plus one day). No fixed dates. `[platform]` Record whatever the detector returns for "meet at 3" in a test, as the plan says.
4. **Confirm a future task.** After an add whose due date is not today, show "Added for <due>" in the hint line for about 3 seconds.
5. **Alarm.** `EKAlarm(absoluteDate:)` at the due time, for timed tasks only.
6. **Wrap-up in the store.** `func rollUnfinishedToTomorrow() -> Int` and `func undoRoll()`, both on the main actor. Candidates are `tasks` with a due date and not completed. Fetch each `EKReminder` by id with `calendarItem(withIdentifier:)` (pattern: `toggleTask`, `PlannerStore.swift:128-131`), never from the `fetchReminders` callback; skip those with recurrence rules; snapshot `dueDateComponents` and absolute alarm dates; set the new components from `rolledToTomorrow`; shift absolute alarms by the same number of days; `save(_:commit: false)` each, then one `commit()`; on a throw call `eventStore.reset()` and return 0. Undo restores the snapshot. The view owns the 5-second timer.
7. **`joinURL`.** `var joinURL: URL? = nil` on `PlannerEvent`, so `PlannerEventDedupeTests.swift:23` still compiles. In `mergingDuplicates`, when a duplicate is dropped and the kept copy has no `joinURL`, take the duplicate's. Extract with one static link detector over `url`, `location`, `notes`, in that order.
8. **Host tests.** Reject `notzoom.us`, `zoom.us.evil.com` and `http://zoom.us/j/1`; accept `us02web.zoom.us`.
9. **Join pill.** A sibling of the row button (an `HStack` or a trailing overlay), not inside it. Accessibility label "Join <title>". Open with `NSWorkspace.shared.open`. Do not add a timer for its visibility; evaluating at render is enough.
10. **Notes.** Use `TextEditor(text:selection:)` (macOS 15; the deployment target is 15.0, `project.pbxproj:273`). Add a pure, tested helper in `PlannerNotes`: given the text and a caret index it returns the new text and the task title, or nil for an empty line or a line that already starts with "→ ". The arrow is allowed as note content. Restore the caret after the edit. `[platform]` Planner tests Cmd-Return in the running panel. If `.onKeyPress` does not fire, use a hidden `Button` with `.keyboardShortcut(.return, modifiers: .command)` in the Notes view. If that also fails, cut the feature and say so in REPORT.
11. `PlannerStoreTests` is a new class.

**Verdict: go-with-corrections.**

---

## D4. App Intents

### Findings

**(a) Factual errors**

- a1 `[code]` "Sessions from those profiles are never created, so just use `SessionStore`" is not something the code relies on. Approve-all filters sessions by excluded account key (`SessionStore.swift:755-761`), which only makes sense if such sessions can be in `sortedSessions`. `LazyNotchStateMachine` has no exclusion check.
- a2 `[code]` `addTask` reports nothing (`PlannerStore.swift:109-126`). The intent has to check `remindersAccess` itself (`PlannerStore.swift:57`, set in `init` at `:69`).
- a3 "The user's focus length" does not exist yet; D2 adds it.
- a4 `[code]` The other APIs exist: `NotchPanelManager.expand()` (`NotchPanelManager.swift:283`), `FocusTimer.start(_:duration:)` and `reset()` (`FocusTimer.swift:56`, `:73`).

**(b) Traps**

- b1 `[platform]` Isolation. With the MainActor default (`project.pbxproj:375`) a plain `struct X: AppIntent` is main-actor isolated, but `AppIntent` is `Sendable` with a nonisolated `init()` and the system creates intents off the main thread. "All `@MainActor`" on the type is the wrong shape.
- b2 `[code]` Stale data. `events` and `tasks` are filled only by a reload, and reloads are triggered by the Day page and the agenda ear (`PlannerView.swift:26`, `AgendaEar.swift:42-48`). An intent that launches the app would answer "nothing today".
- b3 `[code]` `tasks` includes undated reminders, overdue ones and ones just ticked off (`PlannerStore.swift:259-264`). "Open tasks due today" needs a filter.
- b4 `[code]` `displayTitle` appends the user's last prompt (`SessionStore.swift:353-359`).
- b5 `[platform]` Extraction and registration cannot be verified here. NotchDeck shares its bundle ID with upstream lazyNotch (`PrivacySettingsView.swift:360`) and with every DerivedData copy, so Shortcuts may bind to another copy. `\(.applicationName)` resolves to "NotchDeck" (`project.pbxproj:361`). An intent launches the app if it is not running (`LSUIElement`, `:363`), which runs the normal launch.

**(c) Security and privacy**

- c1 Prompt text would be spoken or handed to Shortcuts (b4).
- c2 The plan's own Never-touch rule needs the filter from a1.
- Intents are user-invoked, so there is no new always-on surface.

**(e) Cut**

- `OpenNotchDeckIntent`: the global shortcut already toggles the panel (`AppSettings.swift:259-270`).
- Every `openAppWhenRun = false` line; false is the default.

### Planner corrections (D4)

1. **Shape.** Each intent and the provider is a `nonisolated struct` with `@MainActor func perform()`. `IntentText` is a `nonisolated enum`. `[platform]` If the build still reports isolation diagnostics, record them in REPORT; do not change build settings.
2. Do not write `openAppWhenRun`.
3. **AddTask.** `guard PlannerStore.shared.remindersAccess == .granted` else throw an error that conforms to `CustomLocalizedStringResourceConvertible`. Then call `addTask(title:)` and ignore its result, so D4 does not depend on D3's merge.
4. **TodaySummary.** `await PlannerStore.shared.reloadInBackground()` first (`PlannerStore.swift:105-107`). Events are `!isAllDay && end > now`, sorted by start, first three. The task count is `!isCompleted && due != nil`, worded "due today or overdue". Both filters live in `IntentText` and are tested.
5. **AgentsNeedingYou.** Sessions with `state.task == .waiting` (the same test as `NotchPanelManager.swift:127-129`), minus Claude sessions whose `claudeConfigDirectory` key is in `ClaudeAccountStore.excludedKeys()` (the same check as `SessionStore.swift:757-761`). Names come from `displaySessionLabel(for:)` (`SessionStore.swift:344-351`), never `displayTitle`.
6. **StartFocus default.** `UserDefaults.standard.integer(forKey: "focusLengthMinutes")`, with 0 meaning 25; clamp to 1...180.
7. Cut `OpenNotchDeckIntent`.
8. No string catalog files (G4). One phrase per intent, each with `\(.applicationName)`.
9. REPORT lists the planner's manual checks: the actions appear in Shortcuts for the installed copy, and each runs with the app closed and with it open.

**Verdict: go-with-corrections.**

---

## D5. MCP server

### Findings

**(a) Factual errors**

- a1 `[code]` A `--mcp` check in `AppDelegate` is too late. The delegate's stored properties already create `IntegrationCoordinator.shared` and `GlobalShortcutService.shared` (`AppDelegate.swift:12-16`), and the first lines of `applicationDidFinishLaunching` write defaults and run `LegacyCleanup` (`:48-52`; `registerDefaults` writes `isCodexUsageEnabled`, `AppSettings.swift:193-195`).
- a2 `[code]` "Rate-limit per connection" never triggers. A connection carries one request: the server reads to EOF, replies and closes (`SocketServer.swift:315-332`).
- a3 `[code]` The reply pattern is synchronous. The hook handler blocks the client thread until the main actor posts a response (`IntegrationCoordinator.swift:94-116`; `HookInteractionResponseBroker.waitForResponse`, `SessionStore.swift:1343-1360`), then `handleClient` writes and its `defer` closes the socket (`SocketServer.swift:316`, `:330-331`). An `async` handoff as written returns first, and the socket is closed before the reply exists.
- a4 `[code]` "Same validation as `Signal.decode`" disagrees with the planned tests. `decode` truncates the title to 80 characters and silently drops a non-http(s) URL (`SignalStore.swift:33-35`). It rejects neither.
- a5 `[code]` Names. The built product is `lazynotch.app` (`PRODUCT_NAME`, `project.pbxproj:371`; `TEST_HOST`, `:444`), not `NotchDeck.app`. "Settings → Agents" is Settings → Providers → an account (`PanelSettingsView.swift:173`, `:265-282`). The "Privacy page" is titled "What NotchDeck touches" (`:143`).
- a6 `[code]` `runProcessWithTimeout` cannot "show the command's result": it discards stderr and returns no exit status (`ProcessRunner.swift:17`, `:40-45`). `ClaudeAskRunner.run(_:input:timeout:)` returns stdout or throws with stderr and status (`ClaudeAskRunner.swift:96-110`, `:184-194`).
- a7 `[code]` D5 does not need D2. `focus_status` uses the existing `phase` and `remaining(at:)` (`FocusTimer.swift:29`, `:78-84`). It does need D3's `addTask` result.

**(b) Traps**

- b1 `[code]` The bridge must half-close. `readClientPayload` returns only at EOF and gives up after 0.5 s idle (`SocketServer.swift:18`, `:334-360`). A client that writes and then waits for a reply is dropped.
- b2 Stdout carries the protocol. One JSON object per line, written unbuffered; anything else printed to stdout corrupts the stream.
- b3 JSON-RPC details. No response to a message without `id`, including unknown notifications. `id` can be a string or a number and must come back unchanged. A missing `arguments` means `{}`. A tool failure is a result with `isError: true`, not a JSON-RPC error. `[platform]` Version negotiation with real clients is untested.
- b4 `[code]` `configDirEnvironment` returns nil for `~/.claude` (`HerdrService.swift:162-165`). If the install then runs with an inherited environment (`process.environment = nil`, `ProcessRunner.swift:13`), a NotchDeck that was itself started with `CLAUDE_CONFIG_DIR` writes the entry into that profile, which may be a Never-touch one.
- b5 `[code]` `ClaudeCLIResolver.resolveExecutablePath()` can spawn login shells with 2-second timeouts (`ClaudeCLIResolver.swift:3-5`, `:74-78`), and `claude` itself takes seconds. Neither belongs on the main actor.
- b6 `[platform]` `claude mcp add` is expected to fail when the name already exists. A translocated app has a path that changes per launch. A moved app leaves a stale path in the config.
- b7 `[code]` `today` needs `reloadInBackground()` first, for the reason in D4 b2.

**(c) Security and privacy**

- c1 **The socket becomes a way around Calendar and Reminders consent.** The socket is same-user only (directory 0700, socket 0600: `SocketServer.swift:19`, `:128`, `:174-200`), which is right against other users. But Calendar and Reminders are consent-protected, NotchDeck holds the grant, and `today` and `add_task` hand it to any process running as the user: any script, and any agent in any profile, Never-touch included, because the app cannot tell callers apart. The plan's risk note compares this to signals, which expose nothing. Peer checks do not help, since anyone can run `lazynotch --mcp`. What is left is opt-in and plain disclosure.
- c2 `[code]` Never touch. `setExcluded` removes hooks before excluding (`ClaudeAccountStore.swift:277-284`) but would leave an MCP entry in a profile the app may no longer write to.
- c3 `[code]` Uninstall. `Uninstaller` has no MCP step (`Uninstaller.swift:121-129`). "Uninstall everything" (`PrivacySettingsView.swift:351`) would leave a dead `notchdeck` server in each profile's config.
- c4 `add_task` writes to synced Reminders with alarms, so the rate limit has to be real (a2).
- c5 `--scope user` edits the profile's own config through the CLI on a button press. Consent is fine; the risks are b4, c2 and c3.

**(e) Cut**

- The in-app `claude mcp add` runner. Show the command to copy instead. That removes b5 and the resolver and process code, and the app no longer writes any profile's config itself. It does not remove b4 or the translocated path in b6: the copied command still runs in the user's shell and still embeds the app's path, so correction 10 handles both. The audience lives in a terminal.

### Planner corrections (D5)

1. **Entry point, `lazyNotchApp.swift` only.** Remove `@main` from `lazyNotchApp` and add:
   ```swift
   @main
   enum NotchDeckMain {
       static func main() {
           if CommandLine.arguments.contains("--mcp") { MCPBridge.run(); exit(0) }
           lazyNotchApp.main()
       }
   }
   ```
   `AppDelegate` is not touched. `[platform]` This snippet was not compiled here; if the `App` type cannot lose `@main` this way, keep the same check as the first statement of a `main.swift`-style entry and record what was needed in REPORT.
2. **Bridge I/O.** A `readLine()` loop. Write with `FileHandle.standardOutput` plus a newline. Diagnostics go to stderr. Exit 0 on stdin EOF. `initialize`, `tools/list` and `ping` never open the socket.
3. **JSON-RPC with `JSONSerialization`.** Echo `id` as received. No reply to a message without `id`. Unknown request method: -32601. Unparseable input: -32700 with `id: null`. Unknown tool: -32602. A tool failure (app not running, validation, rate limit) is a result `{"content":[{"type":"text","text":…}],"isError":true}`. `initialize` returns the client's `protocolVersion` when it is one of `2024-11-05`, `2025-03-26`, `2025-06-18`, otherwise `2025-06-18`, with `capabilities: {"tools": {}}` and `serverInfo`. `[platform]` Planner verifies with a real Claude Code session.
4. **Socket client.** Path from `SocketServer.socketPath`. Set `SO_NOSIGPIPE`. Write the request, `shutdown(fd, SHUT_WR)`, read to EOF with a 5-second limit. A failed connect returns "NotchDeck isn't running".
5. **Server branch.** In `handleClient`, after the `Signal.decode` branch (`SocketServer.swift:320-323`) and before envelope decoding (`:325`). Block the client thread on a semaphore for at most 5 seconds while a `Task { @MainActor in … }` runs the handler, then call `writeResponse`. Do not make `handleClient` async.
6. **Opt-in gate.** A new default-off setting, key `agentToolsEnabled`. While it is off, the `mcp` branch replies with an error and does nothing else. Add a toggle row after `processDiscoveryRow` (`PrivacySettingsView.swift:119`): "Lets agents add reminders and read today's agenda (any program running as you can use this)". This replaces the plan's one-line privacy note.
7. **Rate limit.** Global per tool, 10 per minute for `notify` and for `add_task`, kept in the main-actor handler, with the clock injected for the test.
8. **`notify`.** Wrap the arguments as `{"signal": …}` and call `Signal.decode` (`SignalStore.swift:28-41`). Tests assert its real behaviour: title cut to 80, non-http(s) URL dropped, empty title refused.
9. **Other tools.** `add_task` refuses a title over 200 characters and replies with the due date from the `TaskPhrase` that D3's `addTask` returns; nil becomes an error text. `today` awaits `reloadInBackground()` and reuses D4's `IntentText.todaySummary`. `focus_status` reports `inFocus` only for a running focus kind.
10. **Connect UI, replacing behaviour 4.** In `ClaudeAccountSettingsView`, after the Never touch row (`:48-55`), shown only when `agentToolsEnabled` is on and the account is NotchDeck-enabled and not excluded (`HerdrService.dispatchAccounts`, `HerdrService.swift:155-157`): the add command as selectable monospaced text with a Copy button, and the remove command below it. The command is `claude mcp add --scope user notchdeck -- '<Bundle.main.executablePath>' --mcp`. When `configDirEnvironment(for:home:)` is non-nil, prefix it with `CLAUDE_CONFIG_DIR='<dir>' `. When it is nil (the `~/.claude` account), prefix it with `env -u CLAUDE_CONFIG_DIR ` so a shell that exports the variable cannot send the entry to another profile. The remove command gets the same prefix. If the executable path contains `/AppTranslocation/`, show "Move NotchDeck to Applications first" instead of a command. A pure builder with `MCPInstallTests` (exact strings for both prefixes; an excluded account yields nothing; a translocated path yields nothing). The app runs nothing and writes no Claude config.
11. **If the planner keeps a run button instead of 10**, all of these apply: run off the main actor through `ClaudeAskRunner.run(_:input:timeout:)`; build the environment like `ClaudeAskRunner.environment` (`ClaudeAskRunner.swift:67-77`) and leave `CLAUDE_CONFIG_DIR` out when it is nil, never inherited; remove then add; the same `/AppTranslocation/` refusal; remove the entry before `setExcluded(true)` (`ClaudeAccountSettingsView.swift:49`); add removal for non-excluded accounts to `Uninstaller` (`Uninstaller.swift:121-129`).
12. **Uninstall.** With 10, add one line to the uninstall list (`PrivacySettingsView.swift:350-355`) telling the user to run the remove command.
13. **Owned files.** `MCP/*`, `Services/SocketServer.swift`, `lazyNotchApp.swift`, `Views/ClaudeAccountSettingsView.swift`, `Views/PrivacySettingsView.swift`, `Core/AppSettings.swift` (one key). Not `AppDelegate.swift`.

**Verdict: go-with-corrections.** It ships only with the gate in 6.

---

## Cross-plan conflicts and merge order

| File | Touched by | Resolution |
|---|---|---|
| `Core/AppSettings.swift` | D1, D2, D5 | D1 adds its key after `showDispatchSectionKey` (`:22`) and in `priorInstallMarkerKeys` (`:57`). D2 adds its key after `edgeFlashEnabledKey` (`:13`). Neither edits `registerDefaults`. D5 adds its key on the merged tree. |
| `Views/SettingsGeneralView.swift` | D1, D2 | D1's row goes in the section-toggle block (`:67-91`). D2's row goes after "Launch at Login" (`:111-116`). |
| `AppDelegate.swift` | D1, D2 | D1 after the ClipboardHistory block (`:66-69`). D2 after `LocalServiceMonitor.shared.start()` (`:62`). D5 no longer touches this file. |
| `Planner/PlannerView.swift` | D2, D3 | Different structs: D2 owns `PlannerFocusView` (`:265-372`); D3 owns `PlannerTodayView`, `PlannerEventRow` and `PlannerNotesView` (`:56-213`, `:376-398`). |
| `Views/PrivacySettingsView.swift` | D1, D5 | Adjacent rows (`:117`, `:119`). D5 is built after D1 is merged. |
| `Planner/PlannerStore.swift` | D3 writes; D4, D5 read | D3's `addTask` contract (D3 correction 1). D4 ignores the result; D5 uses it. |
| `Planner/FocusTimer.swift` | D2 writes; D4, D5 read | D4 reads the literal key `focusLengthMinutes`. D5 uses only API that exists today. |
| `Intents/IntentText.swift` | D4 writes; D5 reads | D5 reuses `todaySummary`, so D4 merges before D5 starts. |
| `Services/NotchPanelManager.swift`, `Info.plist`, `Tests/AttentionEarTests.swift` | one plan each | No conflict. |

**Merge order: D3, D2, D1, D4, D5.**

The last table in this file extends this order to E1, E2 and E3 and records what is already merged.

- D1, D2, D3 and D4 can be built in parallel from the current base.
- D3 goes first because it owns the `addTask` contract.
- D2 goes before D1 so D1 rebases onto the shared settings files once.
- D4 is new files only; it merges after D2 and D3 so its final build runs against their real APIs.
- D5 starts only after D3 and D4 are merged, and is built on the fully merged tree.
- Run the full suite after each merge.

---

# Cleanup plans E1-E3

Scope: `E1-remove-upstream-visuals.md`, `E2-dedupe.md` and `E3-design-pass.md`, checked against `lazynotch/lazynotch` on `planner` and against `audit-gemini.md`. Same method and tags as above. G1 to G4 apply to these plans too. No builds or tests were run.

**The tree moved during this review.** `.git/logs/HEAD` shows four merges into `planner` after the D corrections were bound, in this order: `gem/d3`, `gem/d2`, `gem/d4`, `gem/e1`. D1, D5, E2 and E3 are not in the tree yet. That changes three things:

- E1 is reviewed as merged code. Its corrections are follow-ups, not instructions for a build.
- Line numbers in this section are from the tree after the `gem/e1` merge (`376937e`).
- Line numbers in the D sections above predate those merges. Symbol names govern.

## Verdicts (E1 to E3)

| Plan | Verdict | What matters most |
|---|---|---|
| E1 Remove upstream visuals | go-with-corrections (already merged; five small follow-ups) | The Keychain test now asserts on a counter that nothing increments |
| E2 Merge duplicated helpers | go-with-corrections | Three of the six items are not duplicates. One would put the home path back into copied diagnostics, and one sits on the Never-touch key |
| E3 Design pass | go-with-corrections, and it runs last | The colour rules as written make the toggle knob invisible, two "borders" are the only selected-state cue, and the acceptance grep misses 7 of 35 sites |

---

## E1. Remove the upstream mascot, island and launch visuals

### What the merge got right

Checked in the merged tree, so none of these needs a correction:

- `[code]` The two upgrade markers survive as literals (`AppSettings.swift:43-44`). The plan called them "literal strings", but they were constants, and deleting the constants alone would have broken the build.
- `[code]` `.waving` is gone everywhere, `PetMood` included, and `LazyNotchState` is `task` plus `.idle` (`LazyNotchState.swift:3-11`).
- `[code]` The settle timer kept its generation guard and its 220 ms delay (`updateHeaderSpriteSettledState`, `NotchContentView.swift:668-679`), and the live fade timings moved to `HeaderSpriteFadeTiming` (`:8-14`).
- `[code]` `HeaderSpriteContent` no longer depends on the deleted `SpriteAnimationPhase` (`NotchContentView.swift:21-29`).
- `[code]` `GitBranch` and `GitPullRequest` image sets survived. Both are live (`GitBranchLabel.swift:27`, `GitPullRequestLabel.swift:14`) and both were missing from the plan's KEEP list.
- `[code]` The acceptance grep returns only the `"showGrassIsland"` literal.
- `[code]` The names D1 builds against are intact: `visibleAuxPage` and `showsPageTabs` (`ExpandedPanelView.swift:155-161`), and the routing chain D1 extends (`:363-369`).

### Findings

**(a) Factual errors in the plan**

- a1 `[code]` Item 10 contradicts itself: delete `saveString`, but keep `keychainWritesForTesting` and its test. `saveString` was the only code that incremented the counter. As merged, the counter is declared (`KeychainManager.swift:232`), reset (`:235`) and asserted (`KeychainManagerTests.swift:221-228`), and never incremented. `testCachingTheOAuthTokenLeavesTheKeychainAlone` now passes whatever `cacheOAuthToken` does.
- a2 `[code]` Item 12 named only "grass island" and "sprite family". `README.md:40` and `:43` still describe "Animated Sprites" and "sprite animations".

**(b) Traps left in the merged tree**

- b1 `[code]` `LocalizationCoverageTests.sampleKeys` still samples "Neutral", "Happy", "Elated", "Sad", "Sob", "Show activity" and "Hide activity" (`LocalizationCoverageTests.swift:19`, `:22`). No Swift file uses those strings any more. The test passes only because the unused catalog entries are still there, so pruning the catalog later would fail it for no real reason.
- b2 `[code]` `SessionStore.swift:146` has a comment about "the next launch wave", which no longer exists.
- b3 `[code]` `headerClearanceSpacer` is a zero-height spacer with four call sites (`ExpandedPanelView.swift:45`, `:439-441`).
- b4 The test baseline in `00-rules.md` (1412) is stale. E1 deleted ten test files; D2, D3 and D4 added at least five.
- b5 `[platform]` Launch looks different: no glow and no wave. With "Show Agent When Idle" off, the ears are hidden from the first frame (`headerRow`, `NotchContentView.swift:560-574`). This is intended; the planner looks at one launch to confirm.

**(c) Security and privacy**

- c1 `[code]` The app now has no Keychain write path at all. Only reads and one `SecItemDelete` remain (`KeychainManager.swift:314`). That is why the counter in a1 is no longer needed.
- c2 `[code]` Upgrade detection is intact (`hasPriorDefaults`, `AppSettings.swift:106`).

**(e) Cut**

- Nothing further. The Keychain item should not have been in a visuals plan, but it is merged and correct apart from a1.

### Planner corrections (E1)

Follow-ups on the merged code. All are small enough for the planner or the E2 worker.

1. **Keychain.** Delete `keychainWritesForTesting` (`KeychainManager.swift:232`), its reset (`:235`) and `testCachingTheOAuthTokenLeavesTheKeychainAlone` (`KeychainManagerTests.swift:221-228`). The invariant is now structural: there is no write call left to count.
2. **Localization sample.** Remove the seven keys in b1 from `sampleKeys`. Leave the catalog alone; pruning it is the planner's call.
3. **Words.** `README.md:40` and `:43` say creatures, not sprites. Fix the comment at `SessionStore.swift:146`.
4. **Optional, and only after D1 is merged.** Remove `headerClearanceSpacer` and `compactHeaderClearance`. D1 edits the same file.
5. **Baseline.** Record the new test count in `00-rules.md`.

**Verdict: go-with-corrections.** It is merged; nothing blocks the other plans.

---

## E2. Merge duplicated helpers

### Findings

**(a) Factual errors**

- a1 `[code]` Item 4 points the wrong way. `diagnosticsReport` formats dates (`formatter.string(from:)`, `HookHealthService.swift:262`, `:294`). `ISO8601Timestamps.date(from:)` is a parser (`ISO8601Timestamps.swift:12-14`). The shared formatter with the same default options is `ISO8601Timestamps.plain` (`:10`).
- a2 `[code]` Item 2, `HookHealthService`. The replace at `:299-301` is a redaction of the home path anywhere in a multi-line report, not an abbreviation of one path. A test pins it: the reason text carries `/Users/alice/.claude/settings.json` mid-line and the report must not contain `/Users/alice` (`HookHealthTests.swift:108-131`). The planned helper only replaces a leading home path, so here it would do nothing.
- a3 `[code]` Item 2, `Uninstaller` (`:97-99`) and `ClaudeAccountSettingsView` (`:5-7`). Both already call Foundation's `abbreviatingWithTildeInPath`. A test pins the mid-path case (`ClaudeAccountSettingsViewTests.swift:12-17`). `[platform]` Its behaviour on a sibling prefix such as `/Users/alice2` is not pinned by any test here.
- a4 `[code]` Item 2. The only raw string replace on a displayed path is `DispatchView.swift:41`.
- a5 `[code]` Item 2, the signature. The existing helper is `SetupState.abbreviatingHome(_ url: URL, home: URL)` (`SetupState.swift:54-67`). It is already boundary-safe and has ten callers, one of them in `SetupView.swift:125`, which is not in the owned list. Moving it to a `String` extension rewrites all ten for no change in behaviour.
- a6 `[code]` Item 3. `GitBranchReader` has no expression that is "literally the same". Line 23 standardizes only, line 32 resolves only, and lines 37-38 resolve first and standardize second. That order gives a different answer when a symlink is followed by `..`.
- a7 `[code]` Item 3. The identical expressions are `HookInstaller.swift:139` and `:149` and `ClaudeAccountStore.key(for:)` (`:335-337`), all on URLs. `ProcessDiscoveryService.normalizePath` (`:446-448`) is the `String` form with an empty-string guard. A `String.canonicalPath` has one natural caller.
- a8 `[code]` Item 1. "Status only when `terminationReason == .exit`" is `GitPullRequestResolver`'s rule (`:284-285`), there so that signal 4 cannot pass for `gh`'s exit status 4. `TerminalBackends.runProcess` returns `terminationStatus` whatever the reason (`:400`), and its callers only test `status == 0` (`:258`, `:306`, `:317`, `:493`, `:503`, `:569`, `:577`, `:597`).
- a9 `[code]` Item 1. `currentDirectoryURL` would have no caller. Only `GitPullRequestResolver` sets a working directory, and the plan leaves it alone.
- a10 `[code]` There are two types named `ProcessResult`: a top-level one with `status` and `output` (`GitPullRequestResolver.swift:26-29`) and a nested one with `status` and `stdout` (`TerminalBackends.swift:23`).

**(b) Traps**

- b1 `[code]` `runProcessWithTimeout` returns stdout whatever the exit status, and its callers include the Keychain CLI read (`KeychainManager.swift:110`), MergeGuard (`:285`, `:421`), process discovery (`ProcessDiscoveryService.swift:292`), hook health (`HookHealthService.swift:237`), Herdr (`HerdrService.swift:89`) and the CLI resolvers (`ProcessRunner.swift:84-90`). A "sibling" with a second copy of the body only moves the duplicate. A shared body must not change what those callers get.
- b2 `[code]` `TerminalBackendsTests.swift:472-477` call `TerminalBackends.runProcess` by name.
- b3 `[code]` G1. All three shared helpers are called from nonisolated code: `ClaudeUsageServiceDependencies.swift:174-189`, `ClaudeCostScanner.swift:119`, `CodexCostScanner.swift:173`.
- b4 `[code]` The two JSON helper pairs are safe to merge. Both use a bare `JSONDecoder()` and `JSONEncoder()`, and both remove the key when the value is nil or cannot be encoded (`AppSettings.swift:455-467`, `ClaudeUsageServiceDependencies.swift:174-189`), so the stored bytes are the same.

**(c) Security and privacy**

- c1 Item 2 as written is a privacy regression (a2): copied diagnostics would carry the user's home path, and with it the account name.
- c2 `[code]` `ClaudeAccountStore.key(for:)` produces the keys that Never touch is stored and compared by (`excludedKeys`, `ClaudeAccountStore.swift:269-275`; `isAccountExcluded`, `ClaudeUsageServiceDependencies.swift:152-168`). If its output changes for any path, a stored exclusion stops matching and NotchDeck touches a profile it was told not to. Item 3 saves two lines against that risk.

**(e) Cut**

- `String.abbreviatingHome` and the move out of `SetupState`.
- `String.canonicalPath`, `Core/PathHelpers.swift` and `PathHelpersTests`.
- The `.exit` rule and the `currentDirectoryURL` parameter.

### Planner corrections (E2)

1. **One runner body.** In `ProcessRunner.swift`, a new `nonisolated func runProcessWithStatus(executablePath:arguments:environment:commandTimeout:) -> (status: Int32, stdout: Data)?` takes over the existing body and returns `process.terminationStatus` as it is. `runProcessWithTimeout` keeps its signature and becomes `runProcessWithStatus(…)?.stdout`. No `.exit` rule and no `currentDirectoryURL`. `[platform]` Foundation reports the signal number as the status of a signalled child, so every `status == 0` caller already treats it as a failure.
2. **TerminalBackends.** `runProcess` keeps its name, parameters and 3-second default and forwards to `runProcessWithStatus`. Delete its body, `ProcessOutputBuffer` (`:409-411`) and the nested `ProcessResult` (`:23`); return the tuple. Call sites and `TerminalBackendsTests.swift:472-477` stay as they are. Do not touch `GitPullRequestResolver.runProcess`, its `ProcessResult`, `ClaudeAskRunner` or `CodexHookStatusService`.
3. **Home path: one edit.** `DispatchView.swift:41` uses `SetupState.abbreviatingHome(url)`. Leave `SetupState`, `Uninstaller`, `ClaudeAccountSettingsView` and `HookHealthService` alone. Add one case to `SetupStateTests`: `/Users/alice2` stays unchanged under home `/Users/alice`.
4. **Canonical path: cut.** No helper, and no edits to `HookInstaller`, `ClaudeAccountStore`, `ProcessDiscoveryService` or `GitBranchReader`.
5. **ISO 8601.** `HookHealthService.swift:262` becomes `let formatter = ISO8601Timestamps.plain`. The output does not change.
6. **`intval`.** One file-level `nonisolated func intval(_ v: Any?) -> Int` in `Services/Cost/CostLogFiles.swift`. Delete both private copies. Call sites do not change.
7. **UserDefaults JSON.** At the bottom of `AppSettings.swift`:
   ```swift
   extension UserDefaults {
       nonisolated func decoded<Value: Decodable>(_ type: Value.Type, forKey key: String) -> Value? { … }
       /// Removes the stored value when there is none to store or it can't be encoded.
       nonisolated func setEncoded<Value: Encodable>(_ value: Value?, forKey key: String) { … }
   }
   ```
   It replaces the four private helpers and their 14 call sites. `[platform]` This was not compiled here; if isolation diagnostics appear, record them in REPORT and do not change build settings. This item has the lowest priority: if it conflicts with D1's edits to `AppSettings.swift`, skip it and say so.
8. **Tests.** `ProcessRunnerTests` gains the status variant: exit 0, exit 3 (`/bin/sh -c "exit 3"`), and timeout returning nil. No `PathHelpersTests`.
9. **Owned files.** `Services/ProcessRunner.swift`, `Services/TerminalBackends.swift` (runner only), `Views/DispatchView.swift` (one line), `Services/HookHealthService.swift` (one line), `Services/Cost/ClaudeCostScanner.swift`, `Services/Cost/CodexCostScanner.swift`, `Services/Cost/CostLogFiles.swift`, `Core/AppSettings.swift` (JSON helpers only), `Services/ClaudeUsageServiceDependencies.swift`, `Tests/ProcessRunnerTests.swift`, `Tests/SetupStateTests.swift`. E2 may also take the E1 follow-ups 1 to 3.

**Verdict: go-with-corrections.** After the cuts it is six small edits.

---

## E3. Bring the remaining upstream chrome onto the night palette

### Findings

**(a) Factual errors**

- a1 `[code]` Half of item 4 is already true. `panelFont` defaults to `.rounded` (`PanelStyle.swift:54-61`). The audit's `PanelStyle.swift:70` is `PanelIconModifier`, which sizes SF Symbols. `[platform]` A rounded design there changes the shape of every icon.
- a2 `[code]` "Owned files: the files the audit lists" does not match the acceptance grep, which runs over all of `lazynotch/lazynotch`. The audit rows omit `PrivacySettingsView.swift` (dividers at `:97`, `:121`, `:144`), `PanelSettingsView.swift` (`:143`, `:145`) and `LocalServicesSettingsView.swift`. They also list `PlannerView.swift`, which the plan then excludes.
- a3 `[code]` The acceptance pattern misses the shorthand forms: `.white.opacity(…)` (`NotchContentView.swift:504`, `PanelHeaderButton.swift:18`, `MarkdownRenderer.swift:67`), a `.white` default argument (`MarkdownRenderer.swift:12`) and AppKit's `textColor = .white` (`QuestionPromptView.swift:34`). The pattern `\.white\b` finds 35 hits in 19 files; the plan's pattern finds 28 in 16.
- a4 `[code]` The focus bar is already off `claudeOrange`; the D2 merge did it. One upstream green is left in `Planner/`: the `PlannerTaskRow` check colour (`PlannerView.swift:361`). The plan's "nothing in `Planner/`" would leave it behind.
- a5 `[code]` `DESIGN.md` backs both colour moves. Amber is "reserved for an agent blocked on the owner" (`:109`, `:123`); red is "Errors only" (`:120`).
- a6 `[code]` Item 5 costs no translation: "Show Agent When Idle" is not in the string catalog. The behaviour is what the plan says (`refreshIdleMode`, `NotchPanelManager.swift:350-352`). The row has no accessibility label or value, unlike its sibling (`SettingsAppearanceView.swift:46-47`).
- a7 `[code]` One audit row has no owner in any plan: the "Mascot" labels (`NotchSlotContent.swift:16-21`, `CodexHookSetupView.swift:91`). "Devin Mascot" is in the catalog and sampled by `LocalizationCoverageTests.swift:12`, so renaming it needs catalog work, which G4 forbids for implementers.

**(b) Traps**

- b1 `[code]` The toggle. `ToggleSwitch` has an upstream-green on-track, a `Color.white.opacity(0.15)` off-track and a `Color.white` knob (`SettingsRowViews.swift:94-110`). The plan's rules ("fills become well", "green becomes glow") give a well knob on a well track. An ink knob is no better when on: ink is `#e6e8f2` and glow is `#e9f7a1` (`GlowPetView.swift:9`, `:13`), both close to white. Every settings toggle uses this view.
- b2 `[code]` "Fills become `NightPalette.well`" is wrong for translucent white. `Color.white.opacity(0.06)` is a light tint over the panel; `well` is opaque `#161c36` (`GlowPetView.swift:8`). The rule would darken field backgrounds (`ClaudeAccountSettingsView.swift:77`), pill and recorder fills (`PanelPillButton.swift:21`, `ShortcutRecorderView.swift:77`), the code background (`MarkdownRenderer.swift:71`) and the shimmer stops (`WorkingIndicatorView.swift:131-133`).
- b3 `[code]` Two of the "borders" are the only selected-state cue. The sleep chip has the same fill selected or not and differs only by its stroke (`SettingsGeneralView.swift:227-230`). The account colour swatch differs only by its ring (`ClaudeAccountSettingsView.swift:88-93`).
- b4 `[code]` Question option rows change stroke and fill together by state (`QuestionPromptView.swift:528-570`). Without the stroke, a selected row differs from a resting one by 0.06 of fill opacity (0.28 against 0.22).
- b5 `[code]` Amber cards. `deepAccentColor` has no amber counterpart, and the badge fill becomes amber at 0.92 to 1.0 opacity (`QuestionPromptView.swift:564`). The existing pattern for a label on a bright fill is `NightPalette.ground` (`HookHealthRow.swift:30-33`).
- b6 `[code]` `TerminalColors.green` is also the user's "Green" account badge (`ClaudeAccount.swift:10`). Deleting the constant or changing its value changes badge colours, which the plan says to leave alone.
- b7 `[code]` Closed-notch text has a fixed size on purpose: the `AgendaEar` label (already rounded), `UsageRingView` and `GlowPetView`. `panelFont` multiplies by the panel's font scale (`PanelStyle.swift:74-85`).
- b8 `[code]` No test sees this plan. `TerminalColorsTests` covers only `usageColor` (`TerminalColorsTests.swift:7-20`). "Colour tests updated" will be a no-op, and a green build says nothing about the result.
- b9 `[code]` Dividers group the long settings lists (`SettingsGeneralView.swift:57`, `:66`, `:110`; `SettingsAppearanceView.swift:17`, `:49`; the Privacy and Panel lines in a2). "Use spacing instead" needs a number, or the groups run together into one list.

**(c) Security and privacy**

- Nothing for security or privacy. b1, b3 and b4 are accessibility: state must stay visible.

**(e) Cut**

- The `PanelStyle.swift` change, and any rounded design on icons.
- `panelFont` on closed-notch text.
- Removing the two selection strokes in b3.
- The folder exclusion: once E3 runs last, it has no purpose and leaves new code unswept.

### Planner corrections (E3)

Colour values below are `[platform]`: they follow the palette and the existing patterns, but nobody has looked at them on screen.

1. **Run last.** Start only after D1, D5 and E2 are merged. No folder is excluded. Owned files are every file the greps in 11 hit, plus the files named below.
2. **Amber to red.** In `HookHealthRow.swift` the broken text (`:20`), the pill fill (`:33`) and the light (`:47`) use `TerminalColors.red`; the pill label stays `NightPalette.ground`. The ear dot uses `TerminalColors.red` (`spriteSlot`, `NotchContentView.swift:650-656`).
3. **Permission and question cards.** `accentColor` and `deepAccentColor` in `QuestionPromptView.swift:748-754` both return `NightPalette.needsYou`. Any label drawn on `badgeFill` uses `NightPalette.ground`. The risk chip stays red (`:252`).
4. **White.** Apply this table, nothing looser:

   | Found | Becomes |
   |---|---|
   | Opaque white text (`.white`, `Color.white`) | `TerminalColors.primaryText` |
   | Translucent white, any use (`….white.opacity(a)`) | `NightPalette.ink.opacity(a)`, same `a` |
   | AppKit `textColor = .white` (`QuestionPromptView.swift:34`) | `NSColor(NightPalette.ink)` |
   | Tooltip fill `Color(red: 0.13, …)` (`CostDashboardView.swift:305`) | `NightPalette.well` |
   | Opaque white fill | Only the toggle knob; see 5 |

5. **Toggle.** Track: `isOn ? NightPalette.glow : NightPalette.slateDeep`. Knob: `isOn ? NightPalette.ground : NightPalette.ink`.
6. **Green.** Every `TerminalColors.green` use site becomes `NightPalette.glow`, `PlannerView.swift:361` included. The exception is `ClaudeAccount.swift:10`. The constant stays, unchanged. A label or icon on a glow fill uses `NightPalette.ground`.
7. **Borders.**
   - Remove the card border (`QuestionPromptView.swift:190-193`) and the tooltip stroke (`CostDashboardView.swift:306`).
   - Option rows keep their stroke when hovered, selected or pressed, and lose it at rest (resting `strokeOpacity` 0).
   - Keep the chip stroke, recoloured to glow, and the swatch ring, recoloured to `NightPalette.ink`.
   - Replace each `Divider().background(…)` with `Color.clear.frame(height: SettingsLayout.sectionSpacing)`.
8. **Type.** Do not change `PanelStyle.swift`. Plain `.font(.system(size:…))` text inside the expanded panel becomes `.panelFont(size:weight:)`. Do not touch `AgendaEar.swift`, `UsageRingView`, `GlowPetView`, icons, or monospaced text (`MarkdownRenderer`, `FileChipText`, the folder path at `ClaudeAccountSettingsView.swift:42`).
9. **Rename.** The row title becomes "Show ears when no agent is running" (`SettingsAppearanceView.swift:19-24`), with an accessibility label and value like `:46-47`. Same key, same behaviour, no catalog entry (G4). `NotchPanelManagerTests` are not touched.
10. **Mascot labels.** Not in E3. Renaming them is the planner's job, with the catalog (a7).
11. **Acceptance.**
    - `rg -n "\.white\b|Color\(red: 0\.13" lazynotch/lazynotch` returns only the exceptions listed in REPORT.
    - `rg -n "TerminalColors\.green" lazynotch/lazynotch` returns only `ClaudeAccount.swift`.
    - `rg -n "needsYou" lazynotch/lazynotch/Views/HookHealthRow.swift` returns nothing.
12. **REPORT.** List every changed view with the old and new token; that list is the only verification this plan has (b8). The planner then checks on screen: a toggle on and off, a permission card, question options at rest, hovered and selected, the sleep chips, the account swatches, the cost tooltip, the three settings pages, a broken-hook row and the ear dot.

**Verdict: go-with-corrections.** It is last in the merge order.

---

## Conflicts and merge order for all eight plans

State when this was written: D3, D2, D4 and E1 are merged. D1 is being built. D5, E2 and E3 have not started.

Files that more than one remaining plan touches:

| File | Still to touch it | Resolution |
|---|---|---|
| `Core/AppSettings.swift` | D1 (key after `showDispatchSectionKey`, `:21`, and the list entry, `:56`), D5 (one key), E2 (JSON helpers, `:455-467`, and their call sites) | Separate regions. E2 skips its item 7 if it conflicts. |
| `Views/ExpandedPanelView.swift` | D1 (one branch in the `visibleAuxPage` chain, `:363-369`), E1 follow-up 4, E3 | D1 first. The E1 follow-up and E3 come after. |
| `Views/SettingsGeneralView.swift` | D1 (one row), E3 (dividers `:57`, `:66`, `:110`; chip `:227-230`) | D1, then E3. |
| `Views/PrivacySettingsView.swift` | D1 (one row), D5 (one row), E3 (dividers) | D1, D5, then E3. |
| `Views/ClaudeAccountSettingsView.swift` | D5 (rows after Never touch, `:48-55`), E3 (`:77`, `:91`) | D5, then E3. E2 no longer touches it. |
| `Views/PanelPageTabs.swift`, `Clips/*` | D1, then E3's sweep | D1, then E3. |
| `Services/ProcessRunner.swift` | E2 only | D5 does not use it under D5 correction 10. Under correction 11 it uses `ClaudeAskRunner`, which E2 leaves alone. |
| `Services/Uninstaller.swift` | D5, and only under correction 11 | E2 no longer touches it. |
| `NotchContentView.swift` | E3 (ear dot at `:650-656`, white shorthand at `:504`) | E1 is merged; no conflict left. |
| `Tests/KeychainManagerTests.swift`, `Tests/LocalizationCoverageTests.swift`, `README.md` | E1 follow-ups | No other plan touches them. |
| `Info.plist` | D1 (one usage string) | No conflict; the file now holds two keys. |

| Order | Plan | State | Why here |
|---|---|---|---|
| 1 | D3 | merged | Owned the `addTask` contract. |
| 2 | D2 | merged | Shared settings files before D1. |
| 3 | D4 | merged | New files only. It went in ahead of D1, which is harmless. |
| 4 | E1 | merged | Follow-ups 1 to 3 can go in at any time; 4 waits for D1. |
| 5 | D1 | in flight | Rebases onto the merged tree; its hunks do not overlap E1's. |
| 6 | E2 | not started | Can be built now, in parallel with D1. Merge when ready; it overlaps nothing in D1 or D5 except `AppSettings.swift`. |
| 7 | D5 | not started | Starts after D1 is merged (adjacent Privacy rows, `AppSettings.swift`). D3 and D4, which it depends on, are in. |
| 8 | E3 | not started | A sweep across about 25 files. It starts only when everything else is merged. |

- The relative order D3, D2, D1, D5 from the D section still holds.
- Run the full suite after each merge.
