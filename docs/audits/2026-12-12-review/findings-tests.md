# Test suite review (read-only, no tests run)

Scale: ~155 test files, ~35k lines, ~1866 `func test`. CI exists: `.github/workflows/test.yml` (macos-15, Xcode 26.3, runs `./scripts/test.sh all` on PR/push to main, ignores md/docs/website; uploads xcresult) and `release.yml`. The CI posture is good. Gaps are below, ranked.

1. [risk] Tests mutate the real `UserDefaults.standard` domain.
   - `lazynotch/Tests/DispatchTests.swift:20-23` writes `ClaudeAccountStore.excludedAccountsKey`, then restores it with `defaults.set(saved, ...)`. If a test crashes before the `defer`, the developer's real exclusion list is left corrupted. Restoring a nil `saved` also writes an explicit nil.
   - `GlobalShortcutServiceTests.swift:107-116` and `TerminalBackendsTests.swift:506` touch `AppSettings` keys in the real domain. At 506 the test removes the real key and asserts the default, so it fails on a machine whose setting is overridden by an MDM or `defaults write` value.
   - Consequence: running tests locally changes real app settings, and results depend on the developer's own prefs. Most other suites use `UserDefaults(suiteName:)` (27 files), so these call sites are the odd ones out. Inject a suite instead.

2. [risk] Timing-based waits in the largest, most important suites.
   - `SessionStoreTests.swift` has 15 sleeps (e.g. 108 and 746 sleep a fixed 600 ms, 86/166/725 use `Thread.sleep` 0.2-0.3 s inside fixtures). Line 2489 is a poll helper with a deadline, which is the right pattern. The fixed 600 ms sleeps are not.
   - `NotchPanelManagerTests.swift:235-825` has 12 sleeps of 30-60 ms. These are very tight on a loaded CI runner.
   - `SocketServerTests.swift:152,176,210` sleeps 100-300 ms for socket I/O.
   - Consequence: flaky on a slow macos-15 runner. The fixed sleeps also add wall-time, and `scripts/test.sh` has a retry that only covers Xcode junk, so a real flake fails the build. Fixed sleeps that wait for a negative ("nothing happened") also pass trivially when the work is slow.
   - Fix: replace the sleeps with the poll helper at `SessionStoreTests.swift:~2480` (move it to a shared test util), or inject a clock.

3. [risk] Several large, central sources have no test file for their main logic. This is a name-based scan, not a coverage run. Files with zero test references by type name:
   - `Services/CodexThreadSQLite.swift` (389 lines; SQLite parsing of real Codex data).
   - `Core/ScreenSelector.swift` (263 lines; multi-display and notch placement).
   - `Services/NowPlaying/AppleScriptBackend.swift` and `MediaRemoteBackend.swift`.
   - `Models/CostUsageModels.swift` (485 lines). It may be covered indirectly through the cost tests.
   - `Theme/ThemePacks.swift` (621 lines), `ThemeColours.swift`, `Mascots/MascotCatalog.swift`.
   - `UI/MarkdownRenderer.swift` (163 lines; renders untrusted agent text).
   - Many `Views/*SettingsView.swift`, `SetupView`, `PrivacySettingsView`, `DispatchView`, `AskView`, `PlannerTodayView`. For pure SwiftUI views this is acceptable. The service and parsing files above are the real gap.
   - Consequence: regressions in Codex session reading and in screen/notch placement ship unnoticed.

4. [risk] The `focused` preset (`scripts/test.sh:36-46`) skips the riskiest, most-edited areas.
   - It covers only 9 suites: ClaudeUsageService, ClaudeCLIResolver, KeychainManager, NotchPanelManager, UsageBarView, DailyCostReport, CostHistoryStore, ClaudeModelPricing, HookScriptImportIsolation.
   - It omits `SessionStoreTests` (2523 lines), `LazyNotchStateMachineTests`, `SocketServerTests`, `PermissionPolicyTests`, `MergeGuardTests`, `HookInstallerTests`, `ConversationParserTests`, `ClaudeAccountStoreTests`, `TerminalBackendsTests` and `ProcessDiscovery`. These are the approval/permission and hook-socket paths, which are security-sensitive.
   - Consequence: the default local preset (`focused` is the default) gives false confidence. It is weighted toward usage and cost UI. CI runs `all`, so the gap is local-only.
   - Mitigation: add the approval, socket and session suites to `focused`, or add a `core` preset.

5. [improvement] Over-coupled units, shown by test file size.
   - `SessionStoreTests.swift` is 2523 lines with ~86 `func test` in one class, plus `SessionStore+Approvals.swift` (359 lines) which has no test file of its own.
   - `ClaudeUsageServiceTests` is split into 4 files (+TokenRecovery 1212, +Polling 1011, +HeadersFallback 776, base) against a 1457-line `ClaudeUsageService.swift`, plus a separate `ClaudeUsageServicesTests.swift`.
   - `NotchPanelManagerTests` (911), `LazyNotchStateMachineTests` (976), `HookScriptImportIsolationTests` (857).
   - Consequence: each source file is a god-object (`ClaudeUsageService` 1457, `NotchContentView` 1290, `SessionStore` 873, `NotchPanelManager` 767). Tests need heavy fixtures and sleeps (finding 2), and the files are hard to review. Splitting the sources is the real fix. Splitting only the tests, which is what has been done for ClaudeUsageService, hides the coupling.

6. [risk] Tests depend on the host machine.
   - `ClaudeCLIResolverTests.swift:133-137,179-181` compares against `FileManager.default.homeDirectoryForCurrentUser`. It is stubbed through `runProcess`, so it does not read the real `~/.claude`. It still assumes `CLAUDE_CONFIG_DIR` is unset in the test process. If the developer exports it, the "fallback" assertions at 135 and 181 may fail.
   - `ClaudeAccountSettingsViewTests.swift:7,14` uses `NSHomeDirectory()`. This is benign.
   - `KeychainManagerTests` appears to use decode and reset hooks (`_resetCredentialResolutionStateForTesting`), not real `SecItem`. I saw no real keychain calls in the `SecItem` grep, which only matched names in this file. Network use through `URLSession.shared` was not found in the greps.
   - Consequence: low. This is mostly well isolated, apart from finding 1.

7. [improvement] `ClaudeCLIResolverTests.swift:125-139` asserts the exact shell invocations: `[["-lc", "printf '%s' \"$CLAUDE_CONFIG_DIR\""], ["-ic", ...]]`.
   - This pins the implementation (argument strings and call order) rather than the outcome. The behavior is "falls back to `~/.claude` when the env var is empty".
   - Consequence: harmless refactors, such as quoting changes or a different shell flag, break the test. The related `Terminal*` seam tests (`TerminalBackendsTests.swift:~500`) use the same style of closure-seam asserts (`run: { _ in "true" }`). They do check behavior, but only for the stubbed return, so they would not catch a wrong real osascript command.

8. [improvement] Tests that exercise seams and so would pass when the real integration is broken.
   - `TerminalBackendsTests`, `TerminalJumpServiceTests` and `AntigravityUsageTests` stub the process and AppleScript runner. They never check that the real `osascript`/CLI string works. The same pattern applies to `HookScriptImportIsolationTests` (857 lines), which exercises hook scripts in an isolated import setup.
   - Consequence: a bad AppleScript or CLI flag still passes the suite. I did not read bodies deeply enough to rate this beyond "likely".

9. [improvement] `PermissionPolicyTests.swift` is 326 lines and 8 tests for a 543-line policy engine.
   - The approvals path (`SessionStore+Approvals.swift`) is covered only indirectly through SessionStoreTests.
   - Consequence: deny/allow rule edge cases are thin for a security-relevant component. A mutation in a rarely hit branch is unlikely to be caught.

10. [improvement] The focused preset and the CI retry logic may hide a flake. `scripts/test.sh` retries once for known Xcode junk only (`code object is not signed`, LLDB crashes). Real flakes from finding 2 are not retried, and there is no sharding or timing report. `timeout-minutes: 25` with a serial `all` run leaves limited headroom as the suite grows.

No outright tautologies (`XCTAssertTrue(true)`) were found by grep.

## What I did NOT read
- I did not open most test bodies (about 150 of 155 files). Findings rely on greps, line counts and spot reads of `ClaudeCLIResolverTests`, `DispatchTests`, `TerminalBackendsTests` and `SessionStoreTests`' sleep sites.
- The source-to-test mapping is by type-name grep. A file with no hits may be covered indirectly, and a hit does not mean good coverage.
- I did not read `SessionStoreTests`, `LazyNotchStateMachineTests`, `SocketServerTests` or the `ClaudeUsageServiceTests+*` files in full, so I cannot say whether they have mocks that return what they assert.
- I did not read `release.yml` closely, the Xcode project test target config, or `scripts/` beyond `test.sh` lines 1-120 (including the retry tail).
- I did not run tests, build, or measure coverage. No `.xcresult` or coverage data was consulted.
