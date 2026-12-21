# Usage / cost / credentials review (read-only)

Paths are relative to `lazynotch/lazynotch/Services/`. No credential leaks found: tokens stay in memory (`KeychainManager.cachedTokens`), the UserDefaults recovery snapshot holds usage numbers only, nothing token-bearing is logged, and `security find-generic-password -w` takes only the service name in argv. No keychain prompt storm: every call site uses `allowInteraction: false` (UISkip), and CLI failures back off for 60s per service.

## 1. [bug] Codex cost double-counts repeated `token_count` events
`Cost/CodexCostScanner.swift:126` uses `last_token_usage` as the delta whenever it is present. It never checks that `total_token_usage` actually grew. The dedup key at `:156` includes the timestamp, so re-emitted events with a new timestamp are not caught.
Verified on this machine's `~/.codex` logs: 8 of 1458 `token_count` events repeat the previous cumulative total with a fresh timestamp. They carry the old `last_token_usage` again (about 100k to 400k tokens each), so about 943k tokens are counted twice.
Fix: skip the event when `total_token_usage` equals `runningBaseline`, or take the delta from totals as the no-`last` branch already does.

## 2. [bug] A transient keychain miss permanently switches Claude usage off
`ClaudeUsageService.swift:213` (`startPolling`, called at launch from `AppDelegate.swift:150`) and `:150` (`connectAndStartPolling`) both call `dependencies.setUsageEnabled(false)` when `resolveStoredAccessToken` returns nil and no usage is cached.
Nil also results from a locked keychain at login (UISkip), a `/usr/bin/security` call that hits its 2s timeout on a busy boot, or Claude Code mid-rewrite of its item.
`setUsageEnabled(false)` writes the persisted `AppSettings.isUsageEnabled` (and the per-account disabled set). The user then has to reconnect manually, and nothing retries.
Fix: treat "no credentials" as retryable at launch, using `scheduleSelfHealRetry`. Disable only on a definite failure.

## 3. [risk] Claude dedup state is per scan, so resumed or forked sessions double-count on incremental scans
`Cost/ClaudeCostScanner.swift:24` clears `seen` on every scan. Only the last 4 keys per file are persisted (`CostUsageCache.swift`, `retainedDedupKeyCount`).
A cold scan dedups `message.id|requestId` across all files. An incremental scan does not: a new transcript that replays earlier messages (resume or fork copies history) is read from offset 0 against an empty `seen`, so those messages are counted again.
Cold and incremental results therefore differ, and the total jumps after a cache wipe (see 4).
I did not reproduce this: 0 of 87 local transcripts share a key across files. Severity is low-to-medium, depending on how Claude Code versions copy history.

## 4. [risk] Any price-table change wipes the cache and forces a full 366-day rescan, and re-prices only part of the history
`Cost/CostUsageCache.swift:41` (`reconciled`) wipes `files` and `buckets` when `pricing.signature()` changes. The signature covers every model in the merged table, so any models.dev tweak, including to a model nobody uses, triggers it (`PricingCatalog.swift:194`).
- The result is a re-parse of every transcript in the window, on every price drift.
- `Cost/CostLedger.swift` `merged` keeps the ledger day whenever `ledgerRequests > scannedRequests`. After Claude Code's transcript cleanup removes old files, those days keep old prices and recent days get new ones, so the totals mix price lists silently.
Suggestion: signature only the models actually seen, or re-price from stored token buckets instead of re-reading transcripts.

## 5. [risk] The headers fallback sends a real inference request every 60s
`ClaudeUsageService.swift:~725-735` (`fetchViaHeaders`) POSTs to `/v1/messages` (Haiku, `max_tokens: 1`, content "x") with the user's OAuth token to read rate-limit headers.
- In enterprise-403 mode (`preferHeadersFallback`), 9 of every 10 polls take this path.
- In 429 fallback mode, it runs every 60s (`headersFallbackRefreshInterval`, `:73`).
- That is up to 1440 billable or auditable inference calls a day per account, visible in org logs and counted against the very limits being measured.
- The response status is also ignored apart from 401. A 5xx or 529 without headers returns `.noHeadersFallback`, which in the `.normalNoRetry` path (`handleEnterprise403Fallback`) clears the cached token and forces a credential re-read.
- There is no backoff on this path.

## 6. [risk] Usage depends on the Claude CLI binary, and a failed lookup is retried expensively
`ClaudeCLIResolver.swift` only caches successful lookups (`resolveUserAgent`).
`performFetch` (`ClaudeUsageService.swift:~270`) refuses to poll without a user agent ("Install Claude Code CLI") even when the keychain token is valid, for example for a user whose `claude` is only on an nvm/shell PATH.
Each miss, on retry, connect or self-heal, spawns up to 4 shell probes (`-lc` and `-ic` for `$SHELL`, zsh and bash, 2s timeout each). Interactive `-ic` shells source the user's whole `.zshrc` from a GUI app.
`resolveVersion` also runs whatever `claude` is first on `PATH`.
Suggestion: fall back to a static user agent, and negative-cache misses for a few minutes.

## 7. [risk] The Codex poller has no backoff and hides the failure reason
`CodexUsageService.swift:68-82` (`fetchLive`) collapses 401, 429, 5xx and decode errors into `nil`. `refreshFromAPI` then polls again every 60s, forever, with a fixed interval.
- There is no `Retry-After` handling, so a rate-limited `chatgpt.com/backend-api/wham/usage` call is retried every minute.
- An expired token (`isAccessTokenExpired`) silently skips the request. The UI only shows "stale", never "sign in to Codex again".
- `unexpiredOnly` (`:236`) keeps any window whose `resetDate` is nil forever, so a response without `reset_at` or `reset_after_seconds` never expires.

## 8. [bug/risk] Antigravity: a stale quota is shown as live, and cost history can shrink
- `Antigravity/AntigravityUsageStore.swift:169` reads `last-status.json` and never checks its mtime or its `reset_time`. While the statusline is "installed" but the CLI is not running, yesterday's quota is shown as current, with no stale flag.
- The cost store re-reads and re-parses `samples.jsonl` plus `.1` in full on every 90s refresh (`CostHistoryStore`, scan provider). It is unbounded except for the relay's rotation CAP (`AntigravityStatusline.swift:246`).
- Rotation keeps only one older file. The first sample per session is treated as a baseline and counts nothing, so after a rotation the baselines move forward and today's in-progress total (not yet in the ledger) can drop.

## 9. [risk] Pricing snapshot and fallback edge cases
- `Cost/PricingCatalog.swift:194` persists the whole merged table (bundled fallback plus network) to Caches. On the next launch `:96` applies that file over the bundled fallback with "new wins". An app update that ships corrected fallback prices is shadowed by the old snapshot until a network refresh succeeds, so it stays shadowed while offline.
- `PricingCatalog.swift:183` maps a missing `cache_write` to 0. A model without that field makes cache creation free, and that model counts as "priced" (`pricedCount`), so no unpriced warning appears.
- `Cost/ClaudeModelPricing.swift:23`: `fastModeMultiplier = 2.0` is applied to every model whose usage has `speed == "fast"`. I could not verify the 2x figure against current Anthropic pricing for fast mode, so check it. If it is wrong, every fast reply is mispriced.

## 10. [improvement] Cost scan housekeeping
- `Cost/CostHistoryStore.swift` (90s timer): `CostLogFiles.list` enumerates and stats the whole projects tree every tick, once per account, for a 366-day window.
- `Cost/CostLogFiles.swift:76`: `carry + chunk` copies the carry buffer on each 1 MB chunk. A multi-MB line with no newline (one huge tool result, or a corrupt file) makes this O(n^2) and keeps the whole line in memory.
- `CostUsageCache.track` only detects a rewrite by `size < old size`. A same-size or larger in-place rewrite is not detected, and a single shrunken file resets all providers' buckets for that store.
- On a time-zone change the cache is rebuilt, but the ledger days are keyed in the old zone. `merged` picks per day, so events near the boundary can appear in two adjacent days.

## Not read
- `Models/UsageQuota.swift` / `Models/UsageWindow.swift` (the `QuotaPeriod.isExpired` display handling)
- `Services/DevinUsageReader.swift` (rest of file)
- `Services/ClaudeAccountStore.swift`
- `Services/ClaudeConfigDirectoryResolver.swift`
- `Services/ProcessRunner.swift` (only the signatures)
- `Services/Antigravity/AntigravityStatusline.swift` (only the relay script excerpt)
- `Views/*Usage*` (stale rendering)
- `UsagePaceStore`
- `NetworkReceipts`
- `AppSettings` persistence
- `Resources/claude-pricing-fallback.json` and `codex-pricing-fallback.json`. I only read the head of `devin-pricing-fallback.json`, so the actual price values are unchecked.
- the test suite
