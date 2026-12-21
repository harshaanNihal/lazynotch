# A2. Connection Doctor (hook health)

Tier: Gemini 4 Hydrogen medium. Worktree: `.claude/worktrees/gem-a2`, branch `gem/a2-doctor`.

## Why
The top reason users abandon agent monitors is hooks that silently stop firing. Claude Code is reported to drop the `hooks` key when it rewrites `settings.json`; hook scripts need `/usr/bin/python3`, which is a stub on Macs without Apple's Command Line Tools.

## Behaviour
For each provider with hooks (Claude per enabled account, Codex, Devin), compute a health status:
- **Healthy**: hook entries present in the config, bundled hook script present and executable, socket listening, and an event received from that provider within the last 24 h, or no sessions started since launch.
- **Degraded**: everything installed, but no event received for a session we know exists (e.g. Herdr reports an agent of that kind) — optional; skip if it needs new plumbing.
- **Broken**: (a) a Claude account directory is in `ClaudeAccountStore.accountDirectoriesWithLazyNotch()` (the saved "should have hooks" list), is NOT excluded (`ClaudeAccountStore.excludedKeys()`), and its settings.json no longer contains the hook (use the existing check, e.g. `HookInstaller.isHookInstalled(inAccount:)` or whatever function `ClaudeAccountStore` uses to compute `isLazyNotchEnabled`, around `Services/ClaudeAccountStore.swift:165`). Do NOT use `account.isLazyNotchEnabled` for this, because it is derived from the same file; (b) the bundled hook script is missing or not executable; (c) python unavailable: first run `/usr/bin/xcode-select -p` (3 s timeout, off the main thread, via `runProcessWithTimeout` in `Services/ProcessRunner.swift`); ONLY if that succeeds, run `/usr/bin/python3 -c pass`. If `xcode-select -p` fails, report python unavailable without ever invoking `/usr/bin/python3` (invoking the stub would pop Apple's installer dialog).

UI:
1. **Settings, hooks rows**: there is no separate Agent Hooks screen; the per-provider/account hook rows are inline in `lazynotch/lazynotch/Views/PanelSettingsView.swift` (roughly lines 203-320, behind a private `areHooksExpanded`). Each provider/account row gets a status light (lime healthy, amber broken because the user must act, slate unknown) and a one-line reason ("Hooks missing from settings.json", "python3 unavailable: install Command Line Tools with xcode-select --install", "No events yet").
2. A **Reconnect** button on broken rows that re-runs that provider's install (reuse the existing enable/install path, e.g. `ClaudeAccountStore.setLazyNotchEnabled(true, for:)` or the adapter's `installIfNeededStatus()`). Never auto-reinstall silently: the user clicks. Never act on excluded ("Never touch") accounts.
3. **Copy diagnostics** button: copies a plain-text report (app version, macOS version, per-provider status and reason, socket path exists yes/no, last event time per provider, python3 ok yes/no). It must not include prompts, file contents, tokens, or full home paths (replace the home directory with `~`).
4. In the closed notch, when any provider is Broken, the left ear creature gets a small amber dot at its top-left (only when no agent currently needs the user, so it never hides a real request). No click behaviour change. Keep this to a minimal insertion in `NotchContentView.swift`'s sprite slot (`spriteSlot`).

Detection of removal: re-run `refresh()` every 30 s on a timer (cheap file reads) and when the accounts list changes. No file-system watcher.

## Design
- New `lazynotch/lazynotch/Services/HookHealthService.swift`: `@MainActor @Observable final class HookHealthService { static let shared; private(set) var statuses: [HookHealthItem]; func refresh(); func noteEvent(from provider: AgentProvider) }`. `HookHealthItem { id, provider, accountName: String?, state: .healthy/.broken(reason)/.unknown(reason), lastEventAt: Date? }`.
- Record last-event times inside the existing event closure in `AppDelegate.startProviderServices` (`integrationCoordinator.start { event in LazyNotchStateMachine.shared.handleEvent(event) }`, around AppDelegate.swift line 89-91): add `HookHealthService.shared.noteEvent(from: event.provider)` there.
- Pure function for the status rule: `static func status(shouldHaveHooks: Bool, isExcluded: Bool, configHasHooks: Bool, scriptExecutable: Bool, pythonOK: Bool?) -> HookHealthState`, unit-tested.
- Start/refresh: call `HookHealthService.shared.start()` at the END of `startProviderServices`'s task, after the account list has been built (accounts are empty when `lazyNotchLaunchHookInstallDidFinish` posts). `start()` does the first refresh, the python probe once, and the 30 s timer.

## Owned files
New `HookHealthService.swift`, new `Views/HookHealthRow.swift`, the hooks-row section of `PanelSettingsView.swift` (lines ~203-320 only), minimal insertions in `AppDelegate.swift` (`startProviderServices` only) and `NotchContentView.swift` (`spriteSlot` only).

## Acceptance
- `HookHealthTests`: status rule table; diagnostics text contains no home path and no token-like strings; excluded accounts never appear as reconnectable.
- Build passes; full suite no new failures.
