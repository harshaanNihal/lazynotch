# A2. Connection Doctor (hook health)

Tier: Gemini 4 Hydrogen medium. Worktree: `.claude/worktrees/gem-a2`, branch `gem/a2-doctor`.

## Why
The top reason users abandon agent monitors is hooks that silently stop firing. Claude Code is reported to drop the `hooks` key when it rewrites `settings.json`; hook scripts need `/usr/bin/python3`, which is a stub on Macs without Apple's Command Line Tools.

## Behaviour
For each provider with hooks (Claude per enabled account, Codex, Devin), compute a health status:
- **Healthy**: hook entries present in the config, bundled hook script present and executable, socket listening, and an event received from that provider within the last 24 h, or no sessions started since launch.
- **Degraded**: everything installed, but no event received for a session we know exists (e.g. Herdr reports an agent of that kind) — optional; skip if it needs new plumbing.
- **Broken**: hook entries missing from a config that should have them (account is NotchDeck-enabled but `isInstalled` is false), or hook script missing/not executable, or `/usr/bin/python3` cannot run (`/usr/bin/xcode-select -p` fails, or running `/usr/bin/python3 -c pass` exits non-zero; run at most once per launch, off the main thread, 3 s timeout, via `runProcessWithTimeout` in `Services/ProcessRunner.swift`).

UI:
1. **Settings → Agent Hooks** (find the existing hooks settings screen via `SettingsScreen.swift` / `PanelSettingsView.swift`): each provider/account row gets a status light (lime healthy, amber broken because the user must act, slate unknown) and a one-line reason ("Hooks missing from settings.json", "python3 unavailable: install Command Line Tools with xcode-select --install", "No events yet").
2. A **Reconnect** button on broken rows that re-runs that provider's install (reuse the existing enable/install path, e.g. `ClaudeAccountStore.setNotchiEnabled(true, for:)` or the adapter's `installIfNeededStatus()`). Never auto-reinstall silently: the user clicks. Never act on excluded ("Never touch") accounts.
3. **Copy diagnostics** button: copies a plain-text report (app version, macOS version, per-provider status and reason, socket path exists yes/no, last event time per provider, python3 ok yes/no). It must not include prompts, file contents, tokens, or full home paths (replace the home directory with `~`).
4. In the closed notch, when any provider is Broken, the left ear creature gets a small amber dot at its top-left (only when no agent currently needs the user, so it never hides a real request). Clicking the ear opens Settings → Agent Hooks. Keep this to a minimal insertion in `NotchContentView.swift`'s sprite slot.

Live detection of removal: watch each enabled Claude account's `settings.json` with a `DispatchSource.makeFileSystemObjectSource` (re-arm on rename/delete, since editors replace files) and recompute health on change. Debounce 1 s.

## Design
- New `notchi/notchi/Services/HookHealthService.swift`: `@MainActor @Observable final class HookHealthService { static let shared; private(set) var statuses: [HookHealthItem]; func refresh(); func noteEvent(from provider: AgentProvider) }`. `HookHealthItem { id, provider, accountName: String?, state: .healthy/.broken(reason)/.unknown(reason), lastEventAt: Date? }`.
- Record last-event times: one-line call `HookHealthService.shared.noteEvent(from:)` where events are delivered on the main actor (`NotchiStateMachine.handleEvent` start, or `IntegrationCoordinator`'s main-actor delivery). Pick one, minimal insertion.
- Pure function for the status rule: `static func status(configHasHooks: Bool, scriptExecutable: Bool, socketListening: Bool, pythonOK: Bool?) -> HookHealthState`, unit-tested.
- Start it from `AppDelegate.applicationDidFinishLaunching` after hooks install finishes (there is a `notchiLaunchHookInstallDidFinish` notification).

## Owned files
New `HookHealthService.swift`, new `Views/HookHealthRow.swift` (or similar), the Agent Hooks settings view file, minimal insertions in `AppDelegate.swift`, `NotchContentView.swift`, and the main-actor event entry point.

## Acceptance
- `HookHealthTests`: status rule table; diagnostics text contains no home path and no token-like strings; excluded accounts never appear as reconnectable.
- Build passes; full suite no new failures.
