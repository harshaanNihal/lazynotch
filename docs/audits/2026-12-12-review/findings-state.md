# Findings: state / lifecycle slice (read-only review)

Paths are relative to `/Users/you/workspace/lazynotch/lazynotch/lazynotch/`.

## Concurrency warnings in build.log: real vs harmless

The project builds with `SWIFT_VERSION = 5.0` and `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` (project.pbxproj:369-373). Every type is implicitly `@MainActor` unless marked `nonisolated`. That is the source of most of the ~77 warnings.

I found no real data race in this slice.

- **"captured var 'self'/'session'" (SendableClosureCaptures)**: harmless. All sites are `[weak self]` or `[weak session]` captures inside `withObservationTracking` `onChange` blocks, `Timer` blocks, or `Task.detached` blocks. Each one hops back with `Task { @MainActor }` or `MainActor.run` before touching state. Sites: NotchPanel.swift:46, MergeGuard.swift:338, QuietFocus.swift:97, HookHealthService.swift:73-74, DispatchStore.swift:238-240, AskStore.swift:322, AntigravityUsageStore.swift:156. Reading a weak ref from another thread is safe. The `#ImplicitStrongCapture` warning at DispatchStore.swift:238 is cosmetic.
- **"main actor-isolated static property/let ... from a nonisolated context"**: harmless. The targets are string-literal keys or `Logger` constants: `setupCompletedKey`, `mascotsEnabledKey`, `showNowPlayingInNotchKey`, `stripRecordLimit`, `drawInDuration`, `logger`, `approvalLogLogger`. Marking them `nonisolated` clears all of them. Logger is Sendable.
- **"call to main actor-isolated static method 'abbreviate'/'trimmed'/'select'/initializers"** (Uninstaller.swift:335-342, ClaudeProfile.swift:32, NeoRail.swift:55, NotchContentView.swift:184/1184/1236): these are pure helpers that only lack `nonisolated`. They are latent Swift 6 errors, not races.
- **Isolated conformances (`HookedCwdProvider`/`HerdrCwdKind: Hashable`, ProcessDiscoveryService.swift:471/524/528, `Signal.Wire: Decodable`, `PetMood: Equatable`)**: mostly harmless. The structs hold immutable `let`s and are `Sendable`, so hashing them in the detached scan (ProcessDiscoveryService.swift:149) reads no shared state. They become hard errors in Swift 6 mode. Fix: `nonisolated struct`/`enum`. `SignalStore.swift:29` is the same story.
- **"'nonisolated' cannot be applied to mutable stored properties" (NotchDeckIntents.swift:26,49)**: this one is semantic. The `@Parameter var` on an `nonisolated AppIntent` is mutable and non-Sendable. In practice it is written once by the system before `perform()`, so it is low risk. Fix by dropping `nonisolated` on the property.
- **TerminalBackends.swift:39/372/394 "main actor-isolated default value in a nonisolated context"**: the defaults are `AppSettings.controlsTerminalTabs` and `isValidUserOwnedSocket`, evaluated at the call site. If a caller is off-main, this reads `UserDefaults` from the wrong actor. `UserDefaults` is thread-safe, so the risk is low.
- **HerdrService.swift:82 "converting @MainActor function to non-isolated"**: a latent Swift 6 error. It is only a race if that parser closure touches main-actor state.
- **TerminalBackends.swift:274 "result of run(resultType:body:) is unused"**: a real, minor bug. The jump-to-terminal code ignores the `MainActor.run` result. Not a race.

I did not read AskStore, DispatchStore, QuietFocus or HookHealthService beyond the flagged lines.

## Ranked findings

### 1. [bug] Hookless process discovery never starts after first-run setup (until relaunch)
- `Services/ProcessDiscoveryService.swift:73-77` (`start()` bails if `setupCompleted` is false). `Services/SectionServices.swift:9-12` calls `start()` only at launch. `Views/SetupView.swift:524` and `:534` set `setupCompletedKey = true` but never call `ProcessDiscoveryService.shared.start()` or `SectionServices.hooklessChanged()`.
- Scenario: a fresh install launches, the user finishes setup, and starts `claude` or `codex` in a terminal without hooks, or one that has them disabled. No discovered creature appears for the whole first session. It only appears after the user toggles the "hookless agents" setting or relaunches.
- Verified: the only call sites of `ProcessDiscoveryService.shared.start()` are SectionServices.swift:11 and :26.
- Fix: call `SectionServices.startEnabled()`, or just `ProcessDiscoveryService.shared.start()`, at the end of setup.

### 2. [risk] A session waiting on the user flips to "asleep"/"working" after 5 min, hiding the needs-you state
- `Models/SessionData.swift:594-600` (`resetSleepTimer`) sets `updateTask(.sleeping)` after 300 s without checking the current task or `pendingQuestions`. The timer is only re-armed at the end of `handleEvent` (`Services/LazyNotchStateMachine.swift:~182`).
- Scenario: a permission prompt or `AskUserQuestion` is shown and the user steps away for 5 min.
  - The task becomes `.sleeping` while `pendingQuestions` is non-empty.
  - `PetMood` (PetMood.swift:6-9) then reads `.asleep`, or `.working` if `isProcessing` is true. It no longer reads `.needsYou`.
  - `anyNeedsYouProvider` (`task == .waiting`, NotchPanelManager.swift:~170) turns false. With "hide in fullscreen" on, the notch hides again exactly when the user is blocked.
  - `waitingSince` is cleared.
  - With the sleep-retirement setting at 30 min or 1 hour (SleepRetirement.swift), `retireLongSleepingSessions` (LazyNotchStateMachine.swift:425) dismisses the session. `dismissSession` also calls `abandonWait`.
- Note: `HookInteractionRequest.responseWaitTimeout` is also 300 s (HookInteraction.swift:4). After that timeout nothing tells `SessionStore` to clear the card. A stale permission card stays until the next hook event.
- Fix: do not sleep while `task == .waiting` or `pendingQuestions` is non-empty. Clear the card when the broker wait times out.

### 3. [improvement / energy] `isHiddenForFullscreen` sorts all sessions on every mouse move and hit test
- `Services/NotchPanelManager.swift:110-117` evaluates `anyNeedsYouProvider()` eagerly as an argument. The default provider (`SessionStore.shared.sortedSessions.contains{...}`, lines ~170) allocates and sorts the whole session list. `shouldHideForFullscreen` (DisplayPolicy.swift:45-52) would short-circuit on `enabled && hasFullscreenWindow` anyway.
- `isHiddenForFullscreen` is read by `NotchHitTestView.hitTest` (Core/NotchHitTestView.swift:10), `activeCollapsedRect`, `collapsedTrackingRect`, `visibleCollapsedRect` (`NotchPanel.sendEvent` calls it at NotchPanel.swift:72), and SwiftUI bodies.
- Scenario: moving the mouse over the 100%-screen-width, transparent panel window calls `hitTest` repeatedly. Each call sorts N sessions even when the fullscreen feature is off or no fullscreen window exists.
- Fix: evaluate lazily, e.g. `enabled && hasFullscreenWindowOnScreen && !frontmostAppIsSelf && !anyNeedsYouProvider()`. Use `contains` on `sessions.values` rather than `sortedSessions`.

### 4. [risk] The collapsed hover tracking area can disappear after fullscreen and never come back
- `Services/NotchPanelManager.swift:175-178` returns `.zero` when hidden for fullscreen. `Core/NotchHitTestView.swift:36-38` then removes the tracking area.
- `updateTrackingAreas()` is not called when `refreshFullscreenState()` flips (NotchPanelManager.swift:492). It only runs on a panel expansion change, a screen or scale change (AppDelegate.swift:304), or when AppKit decides to.
- Scenario: the user is in a fullscreen video. A defaults change, a screen reconfiguration, or an AppKit-driven refresh happens, and `updateTrackingAreas` rebuilds while hidden. This leaves no tracking area. After the user leaves fullscreen, hover-to-expand and ear hover are dead until the next expand, collapse or reposition.
- Not reproduced. It depends on AppKit calling `updateTrackingAreas` at the wrong moment. The window is a fixed-size full-width panel, so that call is not frequent.
- Fix: do not return `.zero` for the tracking rect. The `handleMouseLocationChanged` guard already handles the hidden case.

### 5. [risk] Panel is never created if no screen is available at launch
- `AppDelegate.swift:152-154`: `setupNotchWindow()` returns early when `selectedScreen` is nil and never retries. `repositionWindow` (AppDelegate.swift:296-306) does `guard let panel = notchPanel else { return }`.
- Scenario: the app launches as a login item while the lid is closed with no external display, or during display reconfiguration. No panel is created. A later screen-connect notification is ignored, so there is no notch until the app is relaunched.
- Fix: in `repositionWindow`, call `setupNotchWindow()` when `notchPanel == nil`.

### 6. [risk] Ghost sessions when the agent PID is unknown or reused
- `Models/SessionData.swift:181-183` (`monitoredProcessId`) and `Services/LazyNotchStateMachine.swift:309-335` (`reconcileProcessLiveness`, `kill(pid, 0)` in `defaultProcessAlive`, lines ~650).
- (a) Sessions with no PID have no liveness check. A Claude session without `claudeProcessId`, and a Codex session that is not CLI-origin or has no host bundle id, only goes away via sleep retirement. The default is 5 h of sleeping (AppSettings.swift:304-311), and "Never" is selectable. If the agent crashes mid-turn without a SessionEnd hook, the creature stays as a ghost for that long, or forever.
- (b) PID reuse: `kill(pid,0)` returns true for any live process with that PID. After a reuse, the dead session's creature persists even when PID tracking exists.
- Fix: also compare process start time, or the `ps` command name, against the recorded values. Combine with a staleness bound on `lastActivity`.

### 7. [risk] `scheduleFileSync` completion can drop the newer task handle, and the codex refresh `defer` can too
- `Services/LazyNotchStateMachine.swift:185-215`: an old task that is cancelled (by a newer `scheduleFileSync`, or `stopTrackingSession`) can still complete its in-flight `parseIncremental`. It then runs `pendingSyncTasks.removeValue(forKey:)` at line ~214. That removes the newer task's handle, so a later cancel misses it and two parses overlap. `ConversationParser` is an actor and parsing is incremental, so there is no corruption, only duplicated work and wasted wakeups.
- Same pattern at lines 516 and ~396: `defer { self.codexThreadMetadataRefreshTask = nil }` can clear a newer task assigned after `refreshCodexThreadMetadataMonitoring` cancelled the old one. The result is a duplicate sqlite3 spawn.
- Fix: compare identity or generation before removing, as `codexCompactionSignalRefreshGeneration` already does.

### 8. [improvement / energy] Idle wakeups owned by this slice
- `Services/NotchPanelManager.swift:378-385`: the island watch polls the mouse every 100 ms while the island is open (10 Hz). It runs until the island collapses. Use a tracking area or the existing mouse-moved path instead.
- `Services/LazyNotchStateMachine.swift:410-424` (60 s), `:436-449` (2 s liveness poll while any session has a PID), `:455-460` (5 s or 45 s Codex sqlite3 spawn): all gated on sessions existing, which is reasonable.
- `Services/ProcessDiscoveryService.swift:80-86`: a 10 s `ps` + per-candidate `proc_pidinfo` scan runs forever, regardless of whether the panel is visible or any session is present. Consider pausing when the display sleeps or the panel is hidden for fullscreen.
- Two `UserDefaults.didChangeNotification` observers here (NotchPanelManager.swift:522, AppDelegate.swift:246) each hop a `Task @MainActor` on every defaults write in the process. Those handlers are cheap and diffed, but the hops add main-thread wakeups on every usage-poll cache write.

### 9. [risk] `refreshForActivityOptInChange` starts a second concurrent `scanOnce`
- `Services/ProcessDiscoveryService.swift:114-117`.
- Scenario: toggling the activity opt-in runs a scan in parallel with the poll loop's scan. Both read and write `previousCPUTimes` and `lastScanDate`. The second scan computes `interval` from a just-updated `lastScanDate`, so `cpuDelta` over a short interval reads as idle. A busy agent flickers to "resting" for one cycle. Cosmetic.

### 10. [risk] `reconcileFileSyncResult` revives a sleeping session without re-arming its sleep timer
- `Services/LazyNotchStateMachine.swift:294-296`: `session.updateTask(.working)` is called from a file-watcher-driven parse, not from `handleEvent`, so `resetSleepTimer()` (line ~182) is not called.
- Scenario: the session is `.sleeping`, the transcript is appended (the user typed into the terminal), and the task is set to `.working` with no armed sleep timer. If hooks never fire again (crashed agent, hooks disabled), it stays `.working` indefinitely. Nothing sets it back, and `hasSlept` is false, so retirement never applies.
- Fix: call `session.resetSleepTimer()` after any task change made outside `handleEvent`.

## Checked and fine
- `SessionStore.removeSession` clears `refreshGenerations`, `promptBackfillAttempted` and `armedPullRequestInvalidations`. The only UI entry point, `LazyNotchStateMachine.dismissSession`, also calls `stopTrackingSession`, so file watchers (fd) and pending tasks are cleaned. `endSession()` cancels the per-session sleep timer.
- Git refresh loop (SessionStore.swift:380-396) stops itself when `sessions` is empty. PR lookups are cached by `GitPullRequestResolver` (hit 120 s, backoff miss up to 300 s).
- `NotchPanelManager` observer tokens and hover tasks are removed in `deinit`. It is a singleton, so `MainActor.assumeIsolated` there is only a hazard if tests release an instance off-main.
- Screen changes: `repositionWindow` refreshes `ScreenSelector`, recomputes geometry and the frame, and rebuilds tracking areas. `refreshFullscreenState()` runs from `updateGeometry`, so the fullscreen detector gets the new screen.
- `IntegrationCoordinator.start` takes a `@MainActor` event callback, so the socket-to-state-machine hop is correctly typed.

## Files I did NOT read
- `Core/ScreenSelector.swift`: only 120-215 skimmed. The 1 s `followTimer` (line 225) is an extra wakeup source, and it re-posts `didChangeScreenParametersNotification` itself on follow switches (line ~137).
- `Views/EdgeGlow/EdgeGlowController.swift`, `Services/DisplayPolicy.swift` (beyond `shouldHideForFullscreen`), `Core/AnimationVisibility` and the rest of `NotchPanel.swift` (lines 90-259).
- `Models/SessionData.swift` apart from `updateTask`, `resetSleepTimer`, `endSession` and the PID properties.
- `Services/ConversationParser`, `HookInteractionResponseBroker` (beyond grep), `SoundService`, `QuietFocus`, `AttentionAnnouncer`, `KeepAwake`, `HerdrService`, `IntegrationCoordinator` internals (the socket `eventSource` and its queue), and `MCPBridge`.
- `ProcessDiscoveryService.swift` lines 200-340 and 540-618 (helpers, `ps` parsing, `proc_pidinfo`).
- Views (`NotchContentView`, `ExpandedPanelView`), Planner/FocusTimer and the Clips, Ask and Dispatch stores.
