# Round 3 plan review (Fable)

Scope: D1 to D5 checked against `notchi/notchi` on branch `planner`. Read-only: no builds or tests were run.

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

- c1 The default screenshot folder is `~/Desktop`, which is protected for a non-sandboxed app (`notchi.entitlements`: sandbox off). `[platform]` The first file access (thumbnail, existence check, drag) raises the Desktop-folder consent prompt, and an ad-hoc signature re-prompts after each rebuild. `Info.plist:5-8` has no `NSDesktopFolderUsageDescription`. With default `true` and a start at launch, every upgrader would get that prompt without having asked for Clips.
- c2 `[code]` "What NotchDeck touches" lists each data source with its own toggle (`PrivacySettingsView.swift:117-119`). Clips needs a row there, and the file is not in the owned list.
- c3 Good as planned: references only, nothing copied or moved, "Remove" never deletes.

**(e) Cut**

- Dropped files (behaviour 2), because of b6.
- The `NSImage` on copy, the thumbnail cache, the "still exists" pass, and the drag flag with its monitor.

### Planner corrections (D1)

1. **Default off.** `showClipsSectionKey` gets no registered default; use `@AppStorage(AppSettings.showClipsSectionKey) = false`. Do not edit `registerDefaults`, `SetupState` or `SetupView`. Start `ClipStore` at launch only when the key is true, right after the ClipboardHistory block (`AppDelegate.swift:66-69`). Start and stop it from the toggle action (G3). Drop the "setup is completed" condition.
2. **Privacy row and usage string.** Add a toggle row "Reads your screenshot folder (names and thumbnails, memory only)" after `clipboardRow` (`PrivacySettingsView.swift:117`), shaped like `clipboardRow` (`:231-245`) with start/stop like `toggleClipboard` (`:534-541`). Add `NSDesktopFolderUsageDescription` to `notchi/Info.plist`. Both files join the owned list. `[platform]` Planner confirms the consent prompt appears only after Clips is switched on.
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
- b3 `[code]` Ear priority. `resolve` returns focus before meetings (`AgendaEar.swift:10-14`). If paused and done copy that, a timer paused by sleep (it never auto-resumes) hides the amber "meeting in 5 minutes" ear, and the usage ring, until someone opens Day.
- b4 `[code]` The ear's `label` helper takes only a string and uses a fixed system font, not `panelFont` (`AgendaEar.swift:51-59`).
- b5 The sleep test needs an injectable notification centre, as `NotchPanelManager` does (`NotchPanelManager.swift:106`). The observer cannot be removed in deinit (G2).
- b6 `[code]` KeepAwake has no trigger. The only session notification fires when the session count changes (`NotchPanelManager.swift:393-404`), not when a session starts or stops working. The 2-minute tail also needs a later re-check.
- b7 `[code]` Stuck sessions. `isProcessing` is plain state set by hook events (`SessionData.swift:39`, `:275-278`). Dead processes are reaped (`reconcileProcessLiveness`, `NotchiStateMachine.swift:320`), but a session without a monitored pid can stay "working", and an unbounded assertion then keeps the Mac awake all night.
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
8. **`anyWorking`.** Any `SessionStore.shared.sortedSessions` entry with `isProcessing || task == .working` whose `lastActivity` is within `KeepAwake.staleAfter` (60 minutes, a named constant). `.waiting` never holds. Agents without hooks are out of scope; say so in REPORT.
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
- b9 Every `addTask` caller gets date parsing with no opt-out ("review PR 12/3"). The hint only covers the typed path.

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
6. **Wrap-up in the store.** `func rollUnfinishedToTomorrow() -> Int` and `func undoRoll()`. Candidates are `tasks` with a due date and not completed. Fetch each `EKReminder` by id (pattern: `toggleTask`, `PlannerStore.swift:128-131`); skip those with recurrence rules; snapshot `dueDateComponents` and absolute alarm dates; set the new components from `rolledToTomorrow`; shift absolute alarms by the same number of days; `save(_:commit: false)` each, then one `commit()`; on a throw call `eventStore.reset()` and return 0. Undo restores the snapshot. The view owns the 5-second timer.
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

- a1 `[code]` "Sessions from those profiles are never created, so just use `SessionStore`" is not something the code relies on. Approve-all filters sessions by excluded account key (`SessionStore.swift:755-761`), which only makes sense if such sessions can be in `sortedSessions`. `NotchiStateMachine` has no exclusion check.
- a2 `[code]` `addTask` reports nothing (`PlannerStore.swift:109-126`). The intent has to check `remindersAccess` itself (`PlannerStore.swift:57`, set in `init` at `:69`).
- a3 "The user's focus length" does not exist yet; D2 adds it.
- a4 `[code]` The other APIs exist: `NotchPanelManager.expand()` (`NotchPanelManager.swift:283`), `FocusTimer.start(_:duration:)` and `reset()` (`FocusTimer.swift:56`, `:73`).

**(b) Traps**

- b1 `[platform]` Isolation. With the MainActor default (`project.pbxproj:375`) a plain `struct X: AppIntent` is main-actor isolated, but `AppIntent` is `Sendable` with a nonisolated `init()` and the system creates intents off the main thread. "All `@MainActor`" on the type is the wrong shape.
- b2 `[code]` Stale data. `events` and `tasks` are filled only by a reload, and reloads are triggered by the Day page and the agenda ear (`PlannerView.swift:26`, `AgendaEar.swift:42-48`). An intent that launches the app would answer "nothing today".
- b3 `[code]` `tasks` includes undated reminders, overdue ones and ones just ticked off (`PlannerStore.swift:259-264`). "Open tasks due today" needs a filter.
- b4 `[code]` `displayTitle` appends the user's last prompt (`SessionStore.swift:353-359`).
- b5 `[platform]` Extraction and registration cannot be verified here. NotchDeck shares its bundle ID with upstream Notchi (`PrivacySettingsView.swift:360`) and with every DerivedData copy, so Shortcuts may bind to another copy. `\(.applicationName)` resolves to "NotchDeck" (`project.pbxproj:361`). An intent launches the app if it is not running (`LSUIElement`, `:363`), which runs the normal launch.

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
- a5 `[code]` Names. The built product is `notchi.app` (`PRODUCT_NAME`, `project.pbxproj:371`; `TEST_HOST`, `:444`), not `NotchDeck.app`. "Settings → Agents" is Settings → Providers → an account (`PanelSettingsView.swift:173`, `:265-282`). The "Privacy page" is titled "What NotchDeck touches" (`:143`).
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

- c1 **The socket becomes a way around Calendar and Reminders consent.** The socket is same-user only (directory 0700, socket 0600: `SocketServer.swift:19`, `:128`, `:174-200`), which is right against other users. But Calendar and Reminders are consent-protected, NotchDeck holds the grant, and `today` and `add_task` hand it to any process running as the user: any script, and any agent in any profile, Never-touch included, because the app cannot tell callers apart. The plan's risk note compares this to signals, which expose nothing. Peer checks do not help, since anyone can run `notchi --mcp`. What is left is opt-in and plain disclosure.
- c2 `[code]` Never touch. `setExcluded` removes hooks before excluding (`ClaudeAccountStore.swift:277-284`) but would leave an MCP entry in a profile the app may no longer write to.
- c3 `[code]` Uninstall. `Uninstaller` has no MCP step (`Uninstaller.swift:121-129`). "Uninstall everything" (`PrivacySettingsView.swift:351`) would leave a dead `notchdeck` server in each profile's config.
- c4 `add_task` writes to synced Reminders with alarms, so the rate limit has to be real (a2).
- c5 `--scope user` edits the profile's own config through the CLI on a button press. Consent is fine; the risks are b4, c2 and c3.

**(e) Cut**

- The in-app `claude mcp add` runner. Show the command to copy instead. That removes b4, b5, b6 and the write half of c2, plus the resolver and process code. The audience lives in a terminal.

### Planner corrections (D5)

1. **Entry point, `notchiApp.swift` only.** Remove `@main` from `notchiApp` and add:
   ```swift
   @main
   enum NotchDeckMain {
       static func main() {
           if CommandLine.arguments.contains("--mcp") { MCPBridge.run(); exit(0) }
           notchiApp.main()
       }
   }
   ```
   `AppDelegate` is not touched.
2. **Bridge I/O.** A `readLine()` loop. Write with `FileHandle.standardOutput` plus a newline. Diagnostics go to stderr. Exit 0 on stdin EOF. `initialize`, `tools/list` and `ping` never open the socket.
3. **JSON-RPC with `JSONSerialization`.** Echo `id` as received. No reply to a message without `id`. Unknown request method: -32601. Unparseable input: -32700 with `id: null`. Unknown tool: -32602. A tool failure (app not running, validation, rate limit) is a result `{"content":[{"type":"text","text":…}],"isError":true}`. `initialize` returns the client's `protocolVersion` when it is one of `2024-11-05`, `2025-03-26`, `2025-06-18`, otherwise `2025-06-18`, with `capabilities: {"tools": {}}` and `serverInfo`. `[platform]` Planner verifies with a real Claude Code session.
4. **Socket client.** Path from `SocketServer.socketPath`. Set `SO_NOSIGPIPE`. Write the request, `shutdown(fd, SHUT_WR)`, read to EOF with a 5-second limit. A failed connect returns "NotchDeck isn't running".
5. **Server branch.** In `handleClient`, after the `Signal.decode` branch (`SocketServer.swift:320-323`) and before envelope decoding (`:325`). Block the client thread on a semaphore for at most 5 seconds while a `Task { @MainActor in … }` runs the handler, then call `writeResponse`. Do not make `handleClient` async.
6. **Opt-in gate.** A new default-off setting, key `agentToolsEnabled`. While it is off, the `mcp` branch replies with an error and does nothing else. Add a toggle row after `processDiscoveryRow` (`PrivacySettingsView.swift:119`): "Lets agents add reminders and read today's agenda (any program running as you can use this)". This replaces the plan's one-line privacy note.
7. **Rate limit.** Global per tool, 10 per minute for `notify` and for `add_task`, kept in the main-actor handler, with the clock injected for the test.
8. **`notify`.** Wrap the arguments as `{"signal": …}` and call `Signal.decode` (`SignalStore.swift:28-41`). Tests assert its real behaviour: title cut to 80, non-http(s) URL dropped, empty title refused.
9. **Other tools.** `add_task` refuses a title over 200 characters and replies with the due date from the `TaskPhrase` that D3's `addTask` returns; nil becomes an error text. `today` awaits `reloadInBackground()` and reuses D4's `IntentText.todaySummary`. `focus_status` reports `inFocus` only for a running focus kind.
10. **Connect UI, replacing behaviour 4.** In `ClaudeAccountSettingsView`, after the Never touch row (`:48-55`), shown only when `agentToolsEnabled` is on and the account is NotchDeck-enabled and not excluded (`HerdrService.dispatchAccounts`, `HerdrService.swift:155-157`): the add command as selectable monospaced text with a Copy button, and the remove command below it. The command is `claude mcp add --scope user notchdeck -- '<Bundle.main.executablePath>' --mcp`, prefixed with `CLAUDE_CONFIG_DIR='<dir>' ` when `configDirEnvironment(for:home:)` is non-nil. A pure builder with `MCPInstallTests` (exact strings; an excluded account yields nothing). The app runs nothing and writes no Claude config.
11. **If the planner keeps a run button instead of 10**, all of these apply: run off the main actor through `ClaudeAskRunner.run(_:input:timeout:)`; build the environment like `ClaudeAskRunner.environment` (`ClaudeAskRunner.swift:67-77`) and leave `CLAUDE_CONFIG_DIR` out when it is nil, never inherited; remove then add; refuse a path containing `/AppTranslocation/`; remove the entry before `setExcluded(true)` (`ClaudeAccountSettingsView.swift:49`); add removal for non-excluded accounts to `Uninstaller` (`Uninstaller.swift:121-129`).
12. **Uninstall.** With 10, add one line to the uninstall list (`PrivacySettingsView.swift:350-355`) telling the user to run the remove command.
13. **Owned files.** `MCP/*`, `Services/SocketServer.swift`, `notchiApp.swift`, `Views/ClaudeAccountSettingsView.swift`, `Views/PrivacySettingsView.swift`, `Core/AppSettings.swift` (one key). Not `AppDelegate.swift`.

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

- D1, D2, D3 and D4 can be built in parallel from the current base.
- D3 goes first because it owns the `addTask` contract.
- D2 goes before D1 so D1 rebases onto the shared settings files once.
- D4 is new files only; it merges after D2 and D3 so its final build runs against their real APIs.
- D5 starts only after D3 and D4 are merged, and is built on the fully merged tree.
- Run the full suite after each merge.
