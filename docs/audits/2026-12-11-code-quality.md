# Notchfly Code-Quality and Efficiency Audit

Scope: `lazynotch/lazynotch` (branch `planner`) and `lazynotch/Tests`, excluding `build/`, `.claude/worktrees/`, `site/`, and `website/`.
Excluded as already measured: root `NSHostingView` frame re-measurement (`AppDelegate`), transcript first read from byte 0 / double JSON parse (`ConversationParser`), and unchanged value publishing in `HerdrService` and `ProcessDiscoveryService`.

Written by Antigravity (Gemini) as a read-only pass on 2026-12-11, base `planner` at 0.14.0. Items 1, 2 and 8 were re-checked against the code before filing: `NowPlayingService` assigns `current` on every AppleScript poll and the root `NotchContentView` reads it; `WorkingIndicatorView` keeps two Combine timers (expanded panel only); `SynthVisualizer` does not read `isAnimationPaused`. Other entries carry the auditor's citations and are unverified until someone acts on them.
---

### 1. Root `NotchContentView.body` observes 12+ `@Observable` singletons and invalidates every 1 s during AppleScript playback
- **Location:** `lazynotch/lazynotch/NotchContentView.swift:72-80`, `lazynotch/lazynotch/NotchContentView.swift:423-440`, `lazynotch/lazynotch/NotchContentView.swift:526-678`, `lazynotch/lazynotch/Services/NowPlaying/AppleScriptBackend.swift:111-158`
- **What is wrong:** `NotchContentView.body` and its helper properties read `stateMachine`, `panelManager`, `usageService`, `codexUsageService`, `devinUsageService`, `earReadouts`, `animationVisibility`, `ThemeStore.shared`, `FocusTimer.shared`, `NowPlayingService.shared`, `SetupState.shared`, `HookHealthService.shared`, `MascotSettings.shared`, and `ClaudeUsageServices.shared`. Meanwhile `AppleScriptBackend.poll()` fires every 1 s and unconditionally calls `onUpdate?(best)` with a fresh `timestamp: now`, which mutates `NowPlayingService.shared.current` and re-evaluates the entire root `NotchContentView.body` every second while Music or Spotify runs.
- **Evidence:** `NotchContentView.swift:426-427` reads `FocusTimer.shared.phase` and `NowPlayingService.shared.current`; `AppleScriptBackend.swift:104,114` sleeps `.seconds(1)` and line `157` calls `onUpdate?(best)` unconditionally, setting `NowPlayingService.shared.current = snapshot` at `NowPlayingService.swift:73`.
- **Proposed fix:** Push `@Observable` reads for ears, usage line, and island mode down into isolated child views so root layout stays stable. In `AppleScriptBackend`, only invoke `onUpdate` when track identity, play state, artwork, or playback position drift changes rather than every 1 s tick.
- **Benefit & risk:** High battery and CPU savings during media playback and polling updates; medium risk because `NotchContentView.swift` is actively edited across branches.
- **Touches `NotchContentView.swift`:** Yes.

### 2. `WorkingIndicatorView` runs 0.15 s and 0.4 s `.autoconnect()` timers even when paused or waiting
- **Location:** `lazynotch/lazynotch/UI/WorkingIndicatorView.swift:17-18`, `lazynotch/lazynotch/UI/WorkingIndicatorView.swift:39`, `lazynotch/lazynotch/UI/WorkingIndicatorView.swift:55-62`, `lazynotch/lazynotch/UI/WorkingIndicatorView.swift:108-133`
- **What is wrong:** `WorkingIndicatorView` starts two Combine `Timer.publish(...).autoconnect()` publishers at 0.4 s and 0.15 s (~6.7 Hz) on `.main` that keep firing and calling `onReceive` even when `reduceMotion`, `isAnimationPaused`, or `state.task == .waiting` causes the handler to return early. It also runs a 1 s `TimelineView` even when `workingSince == nil` or `state.task == .waiting` (where elapsed time is not displayed).
- **Evidence:** Lines `17-18`: `Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()` and `Timer.publish(every: 0.15, on: .main, in: .common).autoconnect()`; line `39`: `TimelineView(.periodic(from: .now, by: 1))`; lines `172-173`: `.waiting` returns `String(localized: "Waiting") + dots` without `elapsed`.
- **Proposed fix:** Replace both Combine timers with a single `TimelineView(.animation(minimumInterval: 0.15, paused: reduceMotion || isAnimationPaused || state.task == .waiting))` and skip the 1 s elapsed `TimelineView` when `workingSince == nil || state.task == .waiting`.
- **Benefit & risk:** High CPU/battery reduction while the expanded panel is open; low risk.
- **Touches `NotchContentView.swift`:** No.

### 3. `ScreenSelector` 1 s follow timer duplicates `didActivateApplicationNotification` and has no tolerance
- **Location:** `lazynotch/lazynotch/Core/ScreenSelector.swift:208-230`
- **What is wrong:** When `selectionMode == .followActive`, `ScreenSelector` observes `NSWorkspace.didActivateApplicationNotification` and also schedules a repeating 1.0 s `Timer` with no `tolerance` set. The timer wakes the main thread every second to query `NSScreen.screens` and `NSEvent.mouseLocation` even when the pointer has not moved or the display is asleep.
- **Evidence:** Line `225`: `followTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true)` with no `.tolerance`, running alongside `followWorkspaceObserver` at lines `215-223`.
- **Proposed fix:** Replace the repeating 1 s timer with a `.mouseMoved` event monitor (using `EventMonitor`) that schedules a one-shot dwell timer only when the pointer moves onto a different screen, and pause on `screensDidSleepNotification`.
- **Benefit & risk:** High battery savings (eliminates 3,600 main-thread wakeups/hour in `followActive` mode); low risk.
- **Touches `NotchContentView.swift`:** No.

### 4. `ClipboardHistory` polls `NSPasteboard.general` every 1 s unconditionally whenever Rewrite is enabled
- **Location:** `lazynotch/lazynotch/Ask/ClipboardHistory.swift:23-30`, `lazynotch/lazynotch/Services/SectionServices.swift:13`, `lazynotch/lazynotch/Core/AppSettings.swift:253`
- **What is wrong:** Because `showRewriteSectionKey` defaults to `true`, `SectionServices.startEnabled()` starts `ClipboardHistory.shared.start()` at launch, creating a repeating 1 s `Timer` that checks `NSPasteboard.general.changeCount` 3,600 times/hour regardless of whether the panel is open, the Mac is idle, or the display is asleep.
- **Evidence:** `ClipboardHistory.swift:26-29`: `Timer.scheduledTimer(withTimeInterval: 1, repeats: true)` with `timer?.tolerance = 0.5`; `AppSettings.swift:253`: `showRewriteSectionKey: true`.
- **Proposed fix:** Poll `NSPasteboard.general.changeCount` on `NSWorkspace.didActivateApplicationNotification`, on panel/Ask open, and pause the background timer while `AnimationVisibility.shared.isDisplayAsleep` is true (or lengthen the background interval when collapsed).
- **Benefit & risk:** High battery savings (removes a permanent 1 s timer on every default install); low-to-medium risk (clipboard items copied while idle without switching apps might wait until app switch or panel open if background polling is reduced).
- **Touches `NotchContentView.swift`:** No.

### 5. `HerdrService` (5 s) and `ProcessDiscoveryService` (10 s) unconditionally spawn child processes
- **Location:** `lazynotch/lazynotch/Services/HerdrService.swift:78-87`, `lazynotch/lazynotch/Services/ProcessDiscoveryService.swift:37,80-86,381-385`, `lazynotch/lazynotch/AppDelegate.swift:49`, `lazynotch/lazynotch/Services/SectionServices.swift:11`
- **What is wrong:** `HerdrService.startPolling()` spawns a `herdr agent list` child process every 5 s whenever the `herdr` binary exists on disk, and `ProcessDiscoveryService.start()` spawns `/bin/ps -axo pid=,ppid=,tty=,comm=` every 10 s whenever `showHooklessAgents` is enabled (default `true`). Both run indefinitely even while the panel is closed or the display is asleep.
- **Evidence:** `HerdrService.swift:82-84`: `Self.run(["agent", "list"])` and `try? await Task.sleep(for: .seconds(5))`; `ProcessDiscoveryService.swift:37,83,381-383`: `scanInterval = 10` and `runProcessWithTimeout(executablePath: "/bin/ps", arguments: ["-axo", "pid=,ppid=,tty=,comm="], ...)`.
- **Proposed fix:** Gate both loops on display-awake state (and slow or pause polling when the panel is collapsed and no hookless UI is open), and replace `/bin/ps` spawning in `ProcessDiscoveryService` with `sysctl([CTL_KERN, KERN_PROC, KERN_PROC_ALL])` or `proc_listallpids`.
- **Benefit & risk:** High battery and CPU savings (eliminates up to 18 child-process forks per minute); low-to-medium risk for replacing `/bin/ps` with `sysctl`/`libproc`.
- **Touches `NotchContentView.swift`:** No.

### 6. `AgendaEar` runs a 1 s `TimelineView` when idle and calls `NSFontManager.shared.convert` on every tick
- **Location:** `lazynotch/lazynotch/Views/AgendaEar.swift:51-75`, `lazynotch/lazynotch/Views/AgendaEar.swift:114-120`
- **What is wrong:** `AgendaEar` wraps its body in `TimelineView(.periodic(from: .now, by: 1))` unconditionally, ticking every 1 s even when `FocusTimer.shared.phase` is `.idle`/`.paused` and there are no imminent meetings (rendering only `fallback`), or when showing a meeting countdown that only changes once per minute. Every 1 s tick also maps `PlannerStore.shared.events.map(\.start)`, calls `NSFontManager.shared.convert(...)`, and measures string width via `NSString.size(withAttributes:)`.
- **Evidence:** Line `58`: `TimelineView(.periodic(from: .now, by: 1))`; lines `52-53`: `NSFontManager.shared.convert(...)` and `(text as NSString).size(withAttributes: [.font: font])` inside `Self.width(of:withPause:)`; line `64`: `PlannerStore.shared.events.map(\.start)`.
- **Proposed fix:** Render `fallback` directly without a `TimelineView` when `FocusTimer.shared.phase` is not `.running` and no meeting is within lookahead (using a 60 s timeline only for meetings), and cache the bold `NSFont` instead of calling `NSFontManager.shared.convert` per tick.
- **Benefit & risk:** Medium-to-high CPU/battery savings when `AgendaEar` is selected in a closed notch slot; low risk.
- **Touches `NotchContentView.swift`:** No.

### 7. `GlowPet` and `MascotView` nest two simultaneous 20–30 fps `TimelineView`s
- **Location:** `lazynotch/lazynotch/Views/GlowPetView.swift:71-79,116,394-400`, `lazynotch/lazynotch/Mascots/MascotView.swift:78,101,124,141`
- **What is wrong:** `GlowPet.animates(...)` ignores whether a mascot is active, so `GlowPet` runs its outer `TimelineView(.animation(minimumInterval: interval, paused: still))` at 20 fps (`working`) or 30 fps (`needsYou`) while `mascotFace` renders `MascotView`, which runs a second independent `TimelineView` (up to 30 fps for upstream/Ferris, 24 fps for Bot/Owl).
- **Evidence:** `GlowPetView.swift:71-79` computes `animates` without checking `mascot`; `GlowPetView.swift:116` creates the outer `TimelineView`; `MascotView.swift:78,101,124,141` create inner `TimelineView`s.
- **Proposed fix:** Disable `GlowPet`'s outer `TimelineView` when a mascot is active and `glow == .off` (and either `mood != .needsYou` or `mascot.drawsOwnAlert`), or drive both glow and mascot frame from one `TimelineView`.
- **Benefit & risk:** Medium-to-high GPU/CPU savings per visible mascot creature; low risk.
- **Touches `NotchContentView.swift`:** No.

### 8. `SynthVisualizer` ignores `isAnimationPaused` and ticks at 30 fps when occluded or display asleep
- **Location:** `lazynotch/lazynotch/Views/Components/SynthVisualizer.swift:11,17-23`
- **What is wrong:** Unlike `IslandPlayerView` and `MusicView`, `SynthVisualizer` does not read `@Environment(\.isAnimationPaused)`, so its 30 fps `TimelineView` continues rendering while the panel is occluded or the display is asleep whenever `isPlaying` is true.
- **Evidence:** Line `11` reads `@Environment(\.accessibilityReduceMotion)` only; line `18` passes `paused: still || !isPlaying`.
- **Proposed fix:** Add `@Environment(\.isAnimationPaused) private var isAnimationPaused` and pass `paused: still || !isPlaying || isAnimationPaused`.
- **Benefit & risk:** Medium-to-high GPU/battery savings when media plays in the background; negligible risk.
- **Touches `NotchContentView.swift`:** No.

### 9. `CostHistoryStore` (90 s) and `AntigravityUsageStore` (10 s main-actor I/O) overwrite `@Observable` state when data is unchanged
- **Location:** `lazynotch/lazynotch/Services/Cost/CostHistoryStore.swift:24,133-136,191-200`, `lazynotch/lazynotch/Services/Antigravity/AntigravityUsageStore.swift:113,151-170`, `lazynotch/lazynotch/Views/UsageDetailView.swift:95-104`
- **What is wrong:** Each `CostHistoryStore` (`shared`, `sharedCodex`, `sharedDevin`, `AntigravityUsageStore.costStore`, plus per-account Claude stores) runs a 90 s `Timer` and `publish(_:now:)` unconditionally assigns `self.buckets`, `report`, and `lastScan = now`, invalidating `UsageDetailView`'s `CostReportMemo` even when zero tokens changed. `AntigravityUsageStore.startPolling()` fires every 10 s and `reload()` reads `settings.json` (`statusline.isInstalled`) and `last-status.json` synchronously on `@MainActor`.
- **Evidence:** `CostHistoryStore.swift:195-199` unconditionally assigns `self.buckets = buckets`, `report = ...`, `lastScan = now`; `AntigravityUsageStore.swift:113,155,166-170` polls every `10` s and calls `Data(contentsOf: statusline.lastStatusURL)` on `@MainActor`.
- **Proposed fix:** Guard `CostHistoryStore.publish` so it skips assigning `buckets`/`report`/`lastScan` when `buckets == self.buckets` on the same calendar day, and move `AntigravityUsageStore.reload()` file reads off `@MainActor` with an mtime/data equality guard.
- **Benefit & risk:** Medium CPU/battery savings and fewer UI invalidations on `UsageDetailView`; low risk.
- **Touches `NotchContentView.swift`:** No.

### 10. Usage pollers (`ClaudeUsageService`, `CodexUsageService`, `DevinUsageService`) run 60 s `Timer`s without `tolerance` or sleep/idle gating
- **Location:** `lazynotch/lazynotch/Services/ClaudeUsageServiceDependencies.swift:116-121`, `lazynotch/lazynotch/Services/ClaudeUsageService.swift:86,391-405`, `lazynotch/lazynotch/Services/CodexUsageService.swift:52-56,108,139`, `lazynotch/lazynotch/Services/DevinUsageService.swift:29,50-52`
- **What is wrong:** Each enabled provider and each enabled Claude account runs an independent 60 s `Timer` without setting `tolerance`, preventing macOS timer coalescing, and keeps polling at 60 s even while the display sleeps or no sessions are active.
- **Evidence:** `ClaudeUsageServiceDependencies.swift:117`, `CodexUsageService.swift:53`, and `DevinUsageService.swift:50` all construct `Timer.scheduledTimer(withTimeInterval: ..., repeats: ...)` with default `tolerance` (0) at 60 s intervals (`pollInterval = 60`, `apiUsageRefreshInterval = 60`, `refreshInterval = 60`).
- **Proposed fix:** Set `timer.tolerance = 10` on all usage timers, pause them on `NSWorkspace.screensDidSleepNotification` (resuming on wake), and back off to a longer interval when no sessions are active and the panel is closed.
- **Benefit & risk:** Medium battery savings (allows timer coalescing and avoids background network/disk polls during sleep); low risk.
- **Touches `NotchContentView.swift`:** No.

### 11. `LazyNotchStateMachine` polls `kill(pid, 0)` every 2 s and spawns `sqlite3` every 5 s; `SessionStore` polls git/PRs every 30 s
- **Location:** `lazynotch/lazynotch/Services/LazyNotchStateMachine.swift:48-51,435-490`, `lazynotch/lazynotch/Services/CodexThreadSQLite.swift:119-123`, `lazynotch/lazynotch/Services/SessionStore.swift:385-401,835`
- **What is wrong:** While monitored sessions exist, `LazyNotchStateMachine` polls `kill(pid, 0)` every 2 s instead of listening for process exit via kernel events, and spawns `/usr/bin/sqlite3` every 5 s while a Codex session is processing (`45 s` when idle). `SessionStore.ensureGitRefreshLoop()` wakes every 30 s to inspect `.git/HEAD` and trigger `gh` PR lookups for sessions active in the last 15 minutes.
- **Evidence:** `LazyNotchStateMachine.swift:48-51`: `processMonitorInterval = .seconds(2)`, `codexThreadMetadataActiveMonitorInterval = .seconds(5)`, `codexThreadMetadataIdleMonitorInterval = .seconds(45)`; `SessionStore.swift:835`: `gitRefreshInterval: Duration = .seconds(30)`.
- **Proposed fix:** Replace the 2 s `kill(pid, 0)` loop with `DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit, queue: .main)`, and watch `.git/HEAD` / Codex SQLite files with `DispatchSource` or suspend polling while the display sleeps.
- **Benefit & risk:** Medium battery/CPU savings when Codex or monitored CLI agents are open; medium risk for `DispatchSourceProcess` edge cases (e.g., PID reuse or `EPERM`).
- **Touches `NotchContentView.swift`:** No.

### 12. `HookHealthService` (30 s main-actor I/O), `TmuxService` (30 s dual `tmux` spawns), and `KeepAwake` (30 s poll) run unconditional timers
- **Location:** `lazynotch/lazynotch/Services/HookHealthService.swift:79-86,88-147`, `lazynotch/lazynotch/Services/TerminalBackends.swift:545-562,578-602`, `lazynotch/lazynotch/Services/KeepAwake.swift:11,19-25`
- **What is wrong:** `HookHealthService` runs `refresh()` every 30 s on `@MainActor` (reading JSON/TOML hook files and unconditionally assigning `statuses = items`, plus calling `refresh()` on every hook event in `noteEvent`). `TmuxService.init()` starts an eternal 30 s loop spawning two subprocesses (`tmux -V` and `tmux list-sessions`) even when `tmux` is not installed or Dispatch is unused. `KeepAwake` polls `SessionStore.shared.sortedSessions` every 30 s instead of reacting to session updates.
- **Evidence:** `HookHealthService.swift:81,139,144-146`; `TerminalBackends.swift:546-561,583-600`; `KeepAwake.swift:11,22-24`.
- **Proposed fix:** Run `HookHealthService` file checks off the main actor only on launch, Settings open, or hook toggles (guarding `if statuses != items`), stop `TmuxService` polling when `tmux` is absent or Dispatch is closed, and evaluate `KeepAwake` on session transitions with a single delayed timer for the 2-minute tail.
- **Benefit & risk:** Medium battery and main-thread responsiveness improvement; low risk.
- **Touches `NotchContentView.swift`:** No.

### 13. `FlockStrip` wraps the entire strip (`ViewThatFits` + all `GlowPet`s) in a 60 s `TimelineView` just for minute captions
- **Location:** `lazynotch/lazynotch/Views/Fleet/FlockStrip.swift:218-224`, `lazynotch/lazynotch/Views/Fleet/FlockStrip.swift:466-470`, `lazynotch/lazynotch/Views/Fleet/FlockStrip.swift:584-592`
- **What is wrong:** `FlockStrip.body` wraps `ViewThatFits(in: .horizontal) { centredRow; overflowRow }` in `TimelineView(.periodic(from: .now, by: 60))` solely so `captionMinutes` updates once a minute, forcing SwiftUI to re-evaluate and re-measure every `GlowPet`, `TimeCapsule`, and `TetherThread` on every minute tick.
- **Evidence:** Line `219`: `TimelineView(.periodic(from: .now, by: 60)) { _ in ViewThatFits(in: .horizontal) { ... } }`; line `584`: `Self.sessionCaption(mood: mood, minutes: captionMinutes, ...)`.
- **Proposed fix:** Move `TimelineView(.everyMinute)` down to wrap only the caption text view at line `584` (and compute `shadowWidth` from a static or minute-granularity value).
- **Benefit & risk:** Medium CPU savings when the panel is pinned open with multiple agents; low risk.
- **Touches `NotchContentView.swift`:** No.

### 14. `NotchPanelManager` polls `NSEvent.mouseLocation` every 100 ms in island mode and observes all `UserDefaults` writes
- **Location:** `lazynotch/lazynotch/Services/NotchPanelManager.swift:364-373`, `lazynotch/lazynotch/Services/NotchPanelManager.swift:506-517`, `lazynotch/lazynotch/AppDelegate.swift:243-253`
- **What is wrong:** `NotchPanelManager.showIsland` spawns `islandWatchTask`, which sleeps 100 ms in a 10 Hz loop polling `mouseLocationProvider()` while the island is open. Both `NotchPanelManager` and `AppDelegate` also observe `UserDefaults.didChangeNotification` with `object: nil`, running key checks on every defaults write anywhere in the process.
- **Evidence:** `NotchPanelManager.swift:367`: `try? await Task.sleep(for: .milliseconds(100))` in `while !Task.isCancelled`; `NotchPanelManager.swift:508` and `AppDelegate.swift:244`: `addObserver(forName: UserDefaults.didChangeNotification, object: nil, ...)`.
- **Proposed fix:** Replace the 100 ms polling loop with a `.mouseMoved` monitor that starts a single 1 s collapse timer when the cursor leaves `islandRect`, and post targeted notifications for the few window-geometry settings instead of listening to `UserDefaults.didChangeNotification`.
- **Benefit & risk:** Medium CPU reduction while the island player is open; low risk.
- **Touches `NotchContentView.swift`:** No.

### 15. `SessionStore.sortedSessions` re-sorts and allocates `[SessionData]` on every read, including unordered checks
- **Location:** `lazynotch/lazynotch/Services/SessionStore.swift:31-38`, `lazynotch/lazynotch/NotchContentView.swift:128,168,467,1159`, `lazynotch/lazynotch/Services/ProcessDiscoveryService.swift:124-132`, `lazynotch/lazynotch/Services/KeepAwake.swift:65`, `lazynotch/lazynotch/Services/NotchPanelManager.swift:182`
- **What is wrong:** `SessionStore.sortedSessions` is a computed property that allocates and sorts `sessions.values` on every access. Callers invoke it multiple times in a single view pass (`NotchContentView`, `ExpandedPanelView`, `FlockRoster`) and in hot paths that do not even need sorted order (`KeepAwake`, `NotchPanelManager.anyNeedsYouProvider`, `ProcessDiscoveryService.scanOnce`, `PanelSettingsView`).
- **Evidence:** `SessionStore.swift:31-38`: `sessions.values.sorted { ... }`; `ProcessDiscoveryService.swift:124-128` reads `SessionStore.shared.sortedSessions` three times in five lines; `KeepAwake.swift:65` and `NotchPanelManager.swift:182` call `.sortedSessions.contains { ... }`.
- **Proposed fix:** Use `sessions.values` directly for unordered `contains`/`Set` lookups, and cache or pass the sorted array once per render/scan pass.
- **Benefit & risk:** Low-to-medium CPU savings across renders and scans, plus cleaner code; low risk.
- **Touches `NotchContentView.swift`:** Optional (core fix is in `SessionStore.swift` and services; `NotchContentView` can optionally read `sessionStore.sessions.values` for `needsYouCount`).

### 16. Repeated `NSImage(data:)` decoding in `IslandEars` / `IslandPlayerView` `body` and dual 10 Hz timelines in `PlannerFocusView`
- **Location:** `lazynotch/lazynotch/Views/Island/IslandEars.swift:43-50`, `lazynotch/lazynotch/Views/Island/IslandPlayerView.swift:50-57`, `lazynotch/lazynotch/Planner/PlannerFocusView.swift:15-16,26,64`
- **What is wrong:** `MusicEars.art` and `IslandPlayerView.art` construct `NSImage(data: data)` directly inside `body` on every SwiftUI evaluation (unlike `MusicView.syncArtworkCache`). In `PlannerFocusView`, two separate `TimelineView`s tick at 0.1 s (10 Hz) while a focus timer runs, and when `isAnimationPaused` is true `timelineInterval` drops to `1.0` instead of pausing the `sessionRiver` `TimelineView`.
- **Evidence:** `IslandEars.swift:45` and `IslandPlayerView.swift:52`: `if let data = snapshot?.artworkData, let image = NSImage(data: data)`; `PlannerFocusView.swift:15-16,26,64`.
- **Proposed fix:** Cache the decoded artwork `NSImage` once per track in `NowPlayingService` (or `@State` keyed by `trackKey`), and pass `paused: !isRunning || isAnimationPaused` to `PlannerFocusView`'s `sessionRiver` `TimelineView`.
- **Benefit & risk:** Medium CPU/memory savings when artwork is present or Focus runs occluded; low risk.
- **Touches `NotchContentView.swift`:** No.

### 17. Uncached `DateFormatter` / `DateComponentsFormatter` allocations and non-thread-safe `ISO8601Timestamps`
- **Location:** `lazynotch/lazynotch/Models/ISO8601Timestamps.swift:4-15`, `lazynotch/lazynotch/Models/AgentHours.swift:321-328`, `lazynotch/lazynotch/Views/HooklessAgentDetailView.swift:199-212`, `lazynotch/lazynotch/Services/Cost/CostLogFiles.swift:153-156`
- **What is wrong:** `CostLogLine` notes that `ISO8601DateFormatter` is slow and uses `Date.ISO8601FormatStyle`, yet `ISO8601Timestamps` still exposes two shared `ISO8601DateFormatter` instances used concurrently from background threads (`DevinCostScanner`, `AgentHours`, `KeychainManager`, `ConversationParser`), even though `ISO8601DateFormatter` is not documented thread-safe. `AgentHoursReport.weekdayLabel` allocates a new `DateFormatter()` per call (including every hover cell), and `HooklessAgentDetailView.formattedUptime` allocates a `DateComponentsFormatter()` every 30 s tick.
- **Evidence:** `ISO8601Timestamps.swift:5-13`; `AgentHours.swift:322`: `let formatter = DateFormatter()`; `HooklessAgentDetailView.swift:201`: `let formatter = DateComponentsFormatter()`.
- **Proposed fix:** Replace `ISO8601Timestamps` internals with `Date.ISO8601FormatStyle`, reuse `CostStatFormatter.formatter("EEE", calendar:)` (or `Date.FormatStyle`) in `AgentHoursReport.weekdayLabel`, and use `Duration.formatted(.units(...))` in `HooklessAgentDetailView.formattedUptime`.
- **Benefit & risk:** Medium CPU savings during log scans and UI formatting, plus removes a potential thread-safety hazard; low risk.
- **Touches `NotchContentView.swift`:** No.

### 18. Repeated `JSONDecoder` / `JSONEncoder` allocations and redundant JSON parsing (`AppSettings`, `ClaudeAccountStore`, `AskStore`)
- **Location:** `lazynotch/lazynotch/Core/AppSettings.swift:534-547`, `lazynotch/lazynotch/Services/ClaudeAccountStore.swift:186-197,225-229`, `lazynotch/lazynotch/Services/PermissionPolicy.swift:454,526`, `lazynotch/lazynotch/Ask/AskStore.swift:126-130`
- **What is wrong:** `UserDefaults.decoded` / `setEncoded` and `ApprovalLog` allocate fresh `JSONDecoder`/`JSONEncoder` instances on every call; `ClaudeAccountStore.resolvedUsageAccount` re-decodes the entire preferences dictionary from `UserDefaults` per account; `AskStore.reloadUserChips` parses `rewrite-actions.json` twice back-to-back.
- **Evidence:** `AppSettings.swift:537,542`; `ClaudeAccountStore.swift:188`: `Self.preferences(in: defaults)[account.key]?.configDir`; `AskStore.swift:128-129` calls `RewriteChip.decodeList(data)` and then `JSONDecoder().decode([RewriteChip].self, from: $0)` on the same `data`.
- **Proposed fix:** Share static `JSONDecoder`/`JSONEncoder` instances (where isolated/thread-safe), cache decoded account preferences in `ClaudeAccountStore`, and decode `rewrite-actions.json` once in `AskStore.reloadUserChips`.
- **Benefit & risk:** Low-to-medium CPU savings and cleaner error handling; low risk.
- **Touches `NotchContentView.swift`:** No.

### 19. Giant files and types (18 files over 600 lines, led by `ClaudeUsageService.swift` and `NotchContentView.swift`)
- **Location:** `lazynotch/lazynotch/Services/ClaudeUsageService.swift:1-1457` (1,457 lines), `lazynotch/lazynotch/NotchContentView.swift:1-1193` (1,193 lines), `lazynotch/lazynotch/Views/UsageDetailView.swift:1-942` (942 lines), `lazynotch/lazynotch/Services/SessionStore.swift:1-878` (878 lines), `lazynotch/lazynotch/UI/QuestionPromptView.swift:1-775` (775 lines), `lazynotch/lazynotch/Views/PanelSettingsView.swift:1-755` (755 lines), `lazynotch/lazynotch/Services/NotchPanelManager.swift:1-753` (753 lines), `lazynotch/lazynotch/Models/AgentHours.swift:1-751` (751 lines)
- **What is wrong:** Eighteen production Swift files exceed 600 lines (plus `AskView.swift` 720, `TerminalBackends.swift` 696, `CostDashboardView.swift` 681, `FlockStrip.swift` 680, `ExpandedPanelView.swift` 676, `SessionData.swift` 665, `LazyNotchStateMachine.swift` 664, `PlannerStore.swift` 651, `ThemePacks.swift` 622, `ProcessDiscoveryService.swift` 618). `ClaudeUsageService` combines OAuth fetching, headers fallback, exponential backoff, self-heal timers, and recovery persistence in one class; `NotchContentView` combines collapsed ears, island hooks, debug routes, keyboard focus, and panel chrome.
- **Evidence:** Line counts measured with `wc -l`: `ClaudeUsageService.swift` = 1,457, `NotchContentView.swift` = 1,193, `UsageDetailView.swift` = 942, `SessionStore.swift` = 878.
- **Proposed fix:** Split `ClaudeUsageService` into transport, backoff/recovery state, and persistence collaborators; split `AgentHours.swift` into report model vs scanner; split `UsageDetailView.swift` and `NotchContentView.swift` into focused subviews.
- **Benefit & risk:** High maintainability improvement (reduces merge conflicts and cognitive load); medium risk if touching `NotchContentView.swift` while parallel branches edit it.
- **Touches `NotchContentView.swift`:** Yes (for splitting `NotchContentView.swift`; other giant files are independent).

### 20. Direct `.shared` singleton access scattered through SwiftUI views
- **Location:** `lazynotch/lazynotch/NotchContentView.swift:72-79,426-427,974,1016,1043,1146`, `lazynotch/lazynotch/Views/ExpandedPanelView.swift:90,97-98,236,261,286,339-341,500-519`, `lazynotch/lazynotch/Views/PanelSettingsView.swift:74,266,278-306,444-454,650`, `lazynotch/lazynotch/Views/Cost/CostDashboardView.swift:28,93,156,264,309,675`
- **What is wrong:** Views reach directly into global `.shared` singletons (`ThemeStore.shared`, `SessionStore.shared`, `FocusTimer.shared`, `NowPlayingService.shared`, `HookHealthService.shared`, `ClaudeAccountStore.shared`, `ClaudeUsageServices.shared`, `QuietFocus.shared`, `SignalStore.shared`, `MascotSettings.shared`, `AskStore.shared`, `DispatchStore.shared`, `ChartPalette.current`) instead of receiving scoped dependencies or `@Environment` values.
- **Evidence:** `NotchContentView.swift:72-79` holds 8 `.shared` defaults and accesses 6 more in `body`/helpers; `ExpandedPanelView.swift:558-566` mixes injected services with direct `CostHistoryStore.shared`, `CostHistoryStore.sharedCodex`, `CostHistoryStore.sharedDevin`, `AntigravityUsageStore.shared`.
- **Proposed fix:** Inject theme, stores, and action callbacks through `@Environment` or view-model inputs so leaf views only observe the narrow state they render.
- **Benefit & risk:** High maintainability and testability improvement, plus reduces accidental `@Observable` over-subscription; medium risk.
- **Touches `NotchContentView.swift`:** Yes.

### 21. Functions and initializers with 10–18 parameters
- **Location:** `lazynotch/lazynotch/Services/NotchPanelManager.swift:166-206` (18 parameters), `lazynotch/lazynotch/Views/GlowPetView.swift:5-30` (16 properties), `lazynotch/lazynotch/Views/ExpandedPanelView.swift:46-60` (13 parameters), `lazynotch/lazynotch/Views/UsageDetailView.swift:50-62` (11 parameters), `lazynotch/lazynotch/Core/ScreenSelector.swift:59-70` (11 parameters), `lazynotch/lazynotch/Services/ProcessDiscoveryService.swift:369-380` (10 parameters), `lazynotch/lazynotch/Services/ClaudeAccountStore.swift:43-54` (10 parameters)
- **What is wrong:** Several constructors and static methods take 10–18 parameters because test closures, navigation bindings, and configuration flags are passed individually.
- **Evidence:** `NotchPanelManager.init` (`NotchPanelManager.swift:166-206`) accepts 18 parameters; `ExpandedPanelView.init` (`ExpandedPanelView.swift:46-60`) accepts 13 parameters (including 7 `@Binding`s); `UsageDetailView.init` (`UsageDetailView.swift:50-62`) and `ScreenSelector.init` (`ScreenSelector.swift:59-70`) accept 11.
- **Proposed fix:** Group test/environment closures into a `Dependencies` struct (matching `LazyNotchStateMachine.Dependencies`) and group `ExpandedPanelView`'s 7 navigation bindings into a small router/navigation state object.
- **Benefit & risk:** Medium maintainability improvement; low risk (medium conflict risk if updating `ExpandedPanelView`'s call site in `NotchContentView.swift:741`).
- **Touches `NotchContentView.swift`:** Yes (only if changing `ExpandedPanelView.init`; service `init`s and `UsageDetailView` do not touch it).

### 22. Duplicated `Process` + `Pipe` + timeout boilerplate across files instead of `ProcessRunner`
- **Location:** `lazynotch/lazynotch/Services/ProcessRunner.swift:4-61`, `lazynotch/lazynotch/Services/GitPullRequestResolver.swift:238-287`, `lazynotch/lazynotch/Services/Antigravity/AntigravityStatusline.swift:80-89`, `lazynotch/lazynotch/Services/CodexThreadSQLite.swift:119-148`, `lazynotch/lazynotch/Services/NowPlaying/MediaRemoteBackend.swift:99-109`
- **What is wrong:** `ProcessRunner.swift` provides `runProcessWithStatus` and `runProcessWithTimeout`, yet `GitPullRequestResolver.runProcess` reimplements `Process`, `Pipe`, `readabilityHandler`, `DispatchSemaphore`, timeout, and `SIGKILL` escalation; `AntigravityStatusline.hasCommandLineTools` and `CodexThreadSQLite.runSQLite` spawn `Process` manually without timeouts; `MediaRemoteBackend.send` uses `DispatchQueue.global().asyncAfter` to terminate `/usr/bin/perl`.
- **Evidence:** `GitPullRequestResolver.swift:238-287` duplicates `ProcessRunner.swift:4-46`; `CodexThreadSQLite.swift:119-148` and `AntigravityStatusline.swift:80-89` create bare `Process()` instances with no timeout guard.
- **Proposed fix:** Add optional `currentDirectoryURL: URL?` and `killGrace` parameters to `runProcessWithStatus` in `ProcessRunner.swift`, then replace the duplicate `Process` wrappers in `GitPullRequestResolver`, `CodexThreadSQLite`, `AntigravityStatusline`, and `MediaRemoteBackend.send`.
- **Benefit & risk:** Medium maintainability improvement and prevents hung `sqlite3`/`xcode-select` child processes; low risk.
- **Touches `NotchContentView.swift`:** No.

### 23. Duplicated executable lookup, path expansion, and hook-installer logic
- **Location:** `lazynotch/lazynotch/Services/HerdrService.swift:57-61`, `lazynotch/lazynotch/Services/TerminalBackends.swift:127-140`, `lazynotch/lazynotch/Services/GitPullRequestResolver.swift:202-204`, `lazynotch/lazynotch/Services/HookInstaller.swift:6-160`, `lazynotch/lazynotch/Services/CodexHookInstaller.swift:6-105`, `lazynotch/lazynotch/Services/DevinHookInstaller.swift:6-143`, `lazynotch/lazynotch/Services/PermissionPolicy.swift:208-244`, `lazynotch/lazynotch/Clips/ClipStore.swift:35-49`
- **What is wrong:** `HerdrService.executablePath` and `GitPullRequestResolver.ghExecutablePath` duplicate candidate-path probing already implemented by `TerminalBackends.resolveExecutable(named:)`. `HookInstaller`, `CodexHookInstaller`, and `DevinHookInstaller` repeat config reading/upserting/pruning orchestration, and `PermissionRisk.resolvePath` vs `ClipStore.screenshotFolder` duplicate tilde path expansion.
- **Evidence:** `HerdrService.swift:59` checks `["/opt/homebrew/bin/herdr", "/usr/local/bin/herdr", ...]` and `GitPullRequestResolver.swift:41,202` checks `["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/usr/bin/gh"]` instead of calling `TerminalBackends.resolveExecutable(named:)`.
- **Proposed fix:** Route `herdr` and `gh` executable resolution through `TerminalBackends.resolveExecutable(named:)`, share a small tilde-expansion helper, and unify the common read-modify-write hook installation sequence in `HookConfigJSON`.
- **Benefit & risk:** Low-to-medium maintainability improvement; low risk.
- **Touches `NotchContentView.swift`:** No.

### 24. Speculative abstractions: `SoundSelector` class and `UsagePollTimer` protocol
- **Location:** `lazynotch/lazynotch/Core/SoundSelector.swift:3-14`, `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:9,21,57`, `lazynotch/lazynotch/Services/UsagePollTimer.swift:1-13`
- **What is wrong:** `SoundSelector` is an `@MainActor @Observable final class` with a custom `nonisolated deinit {}` whose entire state is a single `Bool` (`isPickerExpanded = false`) and a 1-line `rowCount` helper, used only as a `@State` property inside `SoundPickerView`. `UsagePollTimer` is a single-method protocol (`func invalidate()`) with only one production implementation (`LiveUsagePollTimer` wrapping `Timer`).
- **Evidence:** `SoundSelector.swift:5-13` (14 lines total) and `SoundPickerView.swift:9` (`@State private var selector = SoundSelector()`); `UsagePollTimer.swift:3-13` (13 lines total).
- **Proposed fix:** Delete `SoundSelector.swift` and replace `@State private var selector` with `@State private var isPickerExpanded = false` in `SoundPickerView`; replace `UsagePollTimer` with a `() -> Void` cancellation closure or `Task<Void, Never>`.
- **Benefit & risk:** Maintainability improvement (removes unnecessary files, reference-type allocations, and `nonisolated deinit` workarounds); negligible risk.
- **Touches `NotchContentView.swift`:** No.

### 25. Over-engineered `CostReportMemo` type-erased cache and manual `NSFont` measurement caches in `CostDashboardView`
- **Location:** `lazynotch/lazynotch/Views/UsageDetailView.swift:917-942`, `lazynotch/lazynotch/Views/Cost/CostDashboardView.swift:229-285`
- **What is wrong:** `CostReportMemo` builds a type-erased `[Key: Any]` dictionary with a private `Box<T>` wrapper and arbitrary `values.count > 64 { values.removeAll() }` eviction to compensate for `UsageDetailView` rebuilding reports in `body` (and `CostHistoryStore` mutating `lastScan` every 90 s). `CostDashboardView` adds two more static caches (`valueSetsCache` evicting at 24, `fitCache` evicting at 16) to memoize an iterative `NSFont` measurement loop (`measuredValueFontSize`) that manually shrinks font sizes until strings fit.
- **Evidence:** `UsageDetailView.swift:920-942` (`Box<T>`, `[Key: Any]`, `if values.count > 64`); `CostDashboardView.swift:241-285` (`valueSetsCache`, `fitCache`, `while size > 8 { ... size -= 1 }`).
- **Proposed fix:** Store/derive reports in `CostHistoryStore` only when `buckets` changes (fixing item 9) so `CostReportMemo` can be deleted, and replace `measuredValueFontSize` + `fitCache` with SwiftUI `.minimumScaleFactor` on the stat `Text` views.
- **Benefit & risk:** Maintainability and main-thread CPU improvement; low risk (verify visual parity of stat font sizing across the 3 columns).
- **Touches `NotchContentView.swift`:** No.
