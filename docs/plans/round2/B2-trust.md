# B2. "What NotchDeck touches", full uninstall, and opt-in live quota

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-b2`, branch `gem/b2`.

## Why
Users must be able to see everything the app touches and remove all of it. Live Claude quota reads the user's Claude Code OAuth login from the Keychain and calls Anthropic's usage endpoint; Anthropic restricted third-party use of subscription logins in February 2026, so this must be an explicit, informed opt-in.

## Part 1: live quota is opt-in, with a warning
Facts: `AppSettings.isUsageEnabled` (UserDefaults bool `isUsageEnabled`, default false). `ClaudeUsageService` checks `dependencies.isUsageEnabled()` before fetching (lines ~162, 353, 364, 1136) and `connectAndStartPolling()` (~line 121) sets it true. There are other `setUsageEnabled(true)` calls (~line 215 and ~294): read them.
1. Make sure NOTHING turns usage on except an explicit user action in the UI. If line ~215 or ~294 enable usage automatically (e.g. after finding a token, or on recovery), change them so they only proceed when usage is already enabled. Do not change behaviour for users who already have it enabled.
2. Before enabling, show a confirmation (inline in the panel, not a modal window): "Live quota reads your Claude Code login from the Keychain and asks Anthropic's usage endpoint. Anthropic restricts third-party use of subscription logins; use at your own risk. Cost and token totals from local logs work without this." Buttons "Turn on live quota" / "Not now". Find where the existing "connect usage" button lives (search for `connectAndStartPolling(` callers in Views) and route it through this confirmation.
3. Never read the Keychain with user interaction (`allowInteraction: true`) unless usage is enabled. Grep `allowInteraction: true` and guard each call site.
4. Never read credentials for an excluded ("Never touch") account: in `ClaudeUsageServices` (per-account services), skip accounts whose key is in `ClaudeAccountStore.excludedKeys()`.

## Part 2: "What NotchDeck touches" page
New Settings screen (add `case privacy` at the END of `Models/SettingsScreen.swift`, and a row appended at the end of the main list in `PanelSettingsView.swift`). Plain-language rows, each with its current state and, where applicable, a toggle or button:
- "Adds hooks to: <list of config files currently containing NotchDeck hooks>" (Claude accounts' settings.json, Codex, Devin). Button "Remove all hooks" (see Part 3, hooks only).
- "Reads your Claude Code login from the Keychain: on/off" — reflects live quota; toggle routes through the Part 1 confirmation.
- "Reads the clipboard every second (memory only, skips password managers): on/off" — reflects Rewrite section; toggling uses the same logic as Settings → General (start/stop `ClipboardHistory`).
- "Reads Calendar and Reminders: on/off" — reflects the Day section.
- "Runs `ps` inside hooks to find the terminal": always on, informational.
- "Runs Herdr commands: yes/no" — `HerdrService.isAvailable`.
- "Checks local web services: N URLs" — from the Local Services list.
- "Writes files: <folder>" — `~/Library/Application Support/lazyNotch/` (notes, approvals log, socket).
- "Sends data over the network: only Anthropic/OpenAI usage endpoints when live quota is on, and pricing catalogs" — verify by grepping `URLSession`/`URL(string: "https` in the code and list what you find in your report; the page must state the truth.

## Part 3: Uninstall NotchDeck completely
A destructive button at the bottom of the page: "Uninstall NotchDeck…". Inline confirmation listing what will be removed. On confirm, in this order:
1. Remove hooks from every account and provider that has them: Claude accounts via `ClaudeAccountStore.shared.setLazyNotchEnabled(false, for:)` for each enabled account (never touch excluded accounts — they have no hooks by construction; skip them anyway), Codex via `CodexHookInstaller.uninstall()`, Devin via `DevinHookInstaller.uninstall()`, plus `HookInstaller.uninstall()` for the shared script.
2. Delete NotchDeck's own Keychain items (service `com.lazynotch.app`; NOT the "Claude Code-credentials" items, which belong to Claude Code).
3. Delete `~/Library/Application Support/lazyNotch/` (socket, notes, approvals log, rewrite chips) after stopping the socket server.
4. Remove the app's UserDefaults domain (`UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)`).
5. Show a summary of what was removed (paths with `~`), and a "Quit" button that terminates the app. Tell the user they can now drag the app to the Trash.
Put the uninstall logic in a new `Services/Uninstaller.swift` with injectable closures (for each step) so it can be unit-tested without touching real files.

## Owned files
New `Views/PrivacySettingsView.swift`, new `Services/Uninstaller.swift`, `Models/SettingsScreen.swift` (append one case), `PanelSettingsView.swift` (append one row), `ClaudeUsageService.swift` / `ClaudeUsageServices.swift` (Part 1 guards only), the view that hosts the connect-usage button (route through confirmation), `KeychainManager.swift` (only if needed to delete the app's own items).

## Acceptance
- `UninstallerTests`: runs steps in order, never calls the delete for "Claude Code-credentials", continues after a failing step and reports it.
- `UsageOptInTests`: the automatic `setUsageEnabled(true)` paths no longer fire when usage is off (use the existing dependency injection in `ClaudeUsageServiceDependencies`).
- Excluded accounts get no usage service (unit test at the `ClaudeUsageServices` level if feasible; otherwise explain).
- Build passes; full suite no new failures.

## Planner corrections (binding: these override anything above that conflicts)
1. **The real silent read.** `ClaudeUsageService.startPolling()` (~line 185) has no enabled guard and runs every launch; it reads the "Claude Code-credentials" Keychain item via `/usr/bin/security` and then enables usage. Add `guard dependencies.isUsageEnabled() else { return }` at the top of `startPolling`. The automatic `setUsageEnabled(true)` calls are at ~lines 122 (`connectAndStartPolling`, user action: keep), ~215 and ~671: make 215 and 671 no-ops unless usage is already enabled. There are no `allowInteraction: true` callers; instead ensure no Keychain read for Claude credentials happens while usage is off. About ten existing tests assert the auto-enable (`ClaudeUsageServiceTests+TokenRecovery`, `ClaudeUsageServiceTests+Polling`); update them to the new rule and say so in the report.
2. **Codex usage is gated by the same switch.** `CodexUsageService.startPolling()` reads `~/.codex/auth.json` and calls `chatgpt.com/backend-api/wham/usage` every 60 s, ungated. Gate it behind a new `AppSettings.isCodexUsageEnabled` (default false for new installs; for existing installs keep current behaviour by treating "absent" as true when the app has prior defaults), with its own confirmation text naming ChatGPT. The page must list both endpoints and the Claude fallback call to `api.anthropic.com/v1/messages`.
3. **Never-touch default account.** Put the excluded-account check inside `ClaudeUsageServiceDependencies.live`'s `isUsageEnabled` closure (resolve the service's account directory with `ClaudeAccountStore.key(for:)`; if excluded, return false). Add `ClaudeUsageServiceDependencies.swift` to owned files.
4. **Uninstall only what has NotchDeck hooks.** `HookInstaller.uninstall()` prunes the default account unconditionally and re-serialises any config with a `hooks` object; Codex/Devin uninstalls do the same. So: for each Claude account call removal only if `HookInstaller.isHookInstalled(inAccount:)` is true AND the account is not excluded; Codex/Devin uninstall only if `IntegrationCoordinator.shared.isInstalled(for:)` is true. Never call the unconditional `HookInstaller.uninstall()`; remove the shared script file directly (path from `HookInstaller`'s shared-script constant) instead.
5. **Keychain delete.** Use only `KeychainManager.deleteItem(service:account:)` with `LegacyCleanup.legacyKeychainService` and its account constants. No new Keychain queries, never a query without both service and account. Nothing else writes the Keychain today, so that's the complete set.
6. **What "completely" covers.** Also delete `~/Library/Caches/CostUsage/` (verify the exact folder name in the cost cache code) and the fallback socket folder `~/.lazynotch/` if it exists; remove the Codex `[features]` hooks flag only if NotchDeck added it (check how `CodexHookInstaller` writes it). Delete Application Support only via a URL whose `lastPathComponent == "lazyNotch"` and whose parent is the user's Application Support directory. The summary must disclose that the bundle id and folder name are shared with upstream lazyNotch, so uninstalling also removes upstream lazyNotch's settings if both were installed.
7. **Two connect call sites**: `ExpandedPanelView.swift` (~line 651) and `PanelSettingsView.swift` (~line 459). Route both through the confirmation.
8. Your Settings row goes after the Approvals row in `PanelSettingsView.swift`, and the destination case after `.approvals` in the destination switch. Clipboard toggles call `ClipboardHistory.shared.start()/stop()` themselves.
