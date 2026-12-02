# E2. Merge duplicated helpers

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-e2`, branch `gem/e2`.

Source: `docs/plans/round3/audit-gemini.md` section 3. Re-verify each with `rg`.

1. **Subprocess runner**: extend `runProcessWithTimeout` in `Services/ProcessRunner.swift` with a sibling `runProcessWithStatus(executablePath:arguments:environment:currentDirectoryURL:timeout:) -> (status: Int32, stdout: Data)?` (status from `terminationStatus` only when `terminationReason == .exit`, else nil). Replace `TerminalBackends.runProcess` + `ProcessOutputBuffer` with it. Leave `GitPullRequestResolver.runProcess` alone unless the new function covers its SIGTERM/SIGKILL escalation exactly (it probably doesn't; then leave it and say so). Leave `ClaudeAskRunner` and `CodexHookStatusService` runners.
2. **Home abbreviation**: one helper `String.abbreviatingHome(home: String = NSHomeDirectory()) -> String` (boundary-safe: only replaces when the path equals home or starts with home + "/"), moved from `SetupState.abbreviatingHome`; replace the copies in `Uninstaller`, `ClaudeAccountSettingsView.displayPath`, `DispatchView` (line ~41), `HookHealthService` (~301). Test `/Users/alice2` stays unchanged under home `/Users/alice`.
3. **Existing-path canonicalisation**: one `String.canonicalPath` (`URL(fileURLWithPath:).standardizedFileURL.resolvingSymlinksInPath().path`); use it in `ProcessDiscoveryService.normalizePath` (keep empty → empty), `ClaudeAccountStore.key(for:)`, `HookInstaller`, `GitBranchReader` where the expression is literally the same. Keep `PermissionRisk.resolvePath` and `HookFile` symlink handling as they are.
4. **ISO 8601**: `HookHealthService` uses `ISO8601Timestamps.date(from:)`.
5. **Cost scanners**: one shared `intval` in `Services/Cost/CostLogFiles.swift`; delete the two copies.
6. **UserDefaults JSON**: keep one pair of `decoded`/`store` helpers (as a `UserDefaults` extension) used by both `AppSettings` and `ClaudeUsageServiceDependencies`.
Skip anything the audit marked `keep`. Do not touch hook scripts.

## Owned files
`Services/ProcessRunner.swift`, `Services/TerminalBackends.swift` (runner only), `Services/SetupState.swift`, `Services/Uninstaller.swift`, `Views/ClaudeAccountSettingsView.swift`, `Views/DispatchView.swift` (one line), `Services/HookHealthService.swift`, `Services/ProcessDiscoveryService.swift` (normalizePath only), `Services/ClaudeAccountStore.swift` (key only), `Services/HookInstaller.swift`, `Services/GitBranchReader.swift`, `Services/Cost/*.swift` (intval only), `Core/AppSettings.swift` (JSON helpers only), `Services/ClaudeUsageServiceDependencies.swift`, a new `Core/PathHelpers.swift`, tests.

## Acceptance
- `PathHelpersTests` (home abbreviation boundary, canonical path), `ProcessRunnerTests` for the status variant (exit 0, exit 3, timeout → nil).
- Existing tests unchanged in meaning; build passes; full suite passes.

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: "Rules for all five plans" (G1 to G4) and the block "Planner corrections (E2)". Every numbered correction there is binding and overrides this plan.
Also do the E1 follow-ups 1 to 4 in the block "Planner corrections (E1)" of the same file (D1 is merged, so follow-up 4 is allowed).
