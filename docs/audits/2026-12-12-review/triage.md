# Triage of 2026-12-12 review findings vs HEAD e9b23f2 (branch planner)

Paths relative to lazynotch/lazynotch/ unless noted. Status: FIXED / OPEN / STALE / NEEDS-DECISION. Size S/M/L.
ear-fps overlap: branch review/ear-fps only changes Views/GlowPetView.swift (+ Tests/GlowPetMotionTests.swift). Only UI-8 overlaps (marked EAR-FPS).

## findings-hooks.md
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1 | FIXED | d902c44 | HookConfigJSON.hooksObject/entries return nil for wrong-shape values; all 3 installers bail | - |
| 2 | FIXED | d902c44 | HookConfigJSON.runsScript path-token match replaces substring | - |
| 3 | OPEN | Services/HookFile.swift:65-74, HookInstaller/Codex/Devin write paths | no .bak and no re-read/mtime check before rename (grep finds no backup code). Write `<file>.lazynotch-bak` once before first modification; compare mtime/bytes just before atomic rename | M |
| 4 | FIXED | d902c44 + 3c2d77f | HookFile.shellWord quotes only when path needs it (keeps old hash for plain paths) | - |
| 5 | FIXED | b1c34a6 | ArrivalOrderGate in SocketServer applies events in accept order; releaseTurn before permission wait. (No hook-side timestamp; accepted) | - |
| 6 | FIXED | b1c34a6 | 8 MiB payload cap + 3s total read deadline | - |
| 7 | OPEN | Services/SocketServer.swift:323 (clientQueue concurrent), :365-377 (MCP semaphore.wait 5s); IntegrationCoordinator permission waitForResponse; HookInstaller.swift settings entries set no `timeout` | permission waits still pin GCD workers (up to 300s); gate adds more blocked workers. Fix: cap concurrent blocked waits or move permission wait to a continuation/dedicated queue; add explicit `timeout` (>=300) to Claude hook entries. Thread-pool exhaustion is theoretical; the settings `timeout` is the cheap part | M |
| 8 | FIXED | b1c34a6 | listener start retries forever with capped exponential backoff on every start failure | - |
| 9 | OPEN | Resources/lazynotch-hook.sh:234, lazynotch-codex-hook.sh:247, lazynotch-devin-hook.sh:196 | no `sock.settimeout` before connect/sendall; no python3/CLT gate in installers. Add `sock.settimeout(1)` pre-connect (hook.sh keeps 290 for the read). CLT gate is optional | S |
| 10a | OPEN | Models/HookEvent.swift:97-120 | non-optional decode of status/interactive/claudeProcessId/toolInput etc. throws on type mismatch and drops the event. Wrap non-essential fields in `(try? ...) ?? nil` like terminal/agentId; keep sessionId/cwd/event strict | S |
| 10b | FIXED | d902c44 | dotted `features.hooks` and inline-table `features` handled, no duplicate `[features]` | - |

## findings-usage.md
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1 | FIXED | 0f8d3ed | CodexCostScanner skips events whose total did not grow; ledger revision marks old days stale (52bcede keeps old days) | - |
| 2 | FIXED | fd2cb9d | nil token never calls setUsageEnabled(false); self-heal retry | - |
| 3 | OPEN (low) | Services/Cost/ClaudeCostScanner.swift:24, :47 | `seen` cleared per scan; only last 4 keys persisted. Not reproduced by reviewer. Persist per-file keys or accept. Defer unless data shows forked transcripts | M |
| 4 | OPEN | Services/Cost/CostUsageCache.swift:41-45, PricingCatalog.swift:215 signature(), CostLedger merged | any price-table change wipes cache; ledger mixes price lists. Signature only models seen, or reprice from buckets | M |
| 5 | NEEDS-DECISION | Services/ClaudeUsageService.swift:73, 709 (fetchViaHeaders), 1237 | /v1/messages inference probe every 60s in fallback modes. Product call: drop fallback, lengthen interval, or opt-in. Backoff on 5xx/529 (do not clear cached token) is a separable S fix | M |
| 6 | OPEN | Services/ClaudeCLIResolver.swift:31-44 (only hits cached), ClaudeUsageService.swift:464,821,1251 | misses re-spawn up to 4 shells; no static UA fallback. Add 5 min negative cache. Static UA fallback is a small policy choice, safe default `claude-code/unknown`? | S |
| 7 | OPEN | Services/CodexUsageService.swift:68-82 fetchLive, :235 unexpiredOnly | 401/429/5xx collapse to nil, fixed 60s retry, no Retry-After; nil resetDate never expires. Return a result enum, add backoff, surface "sign in again" | M |
| 8 | OPEN | Services/Antigravity/AntigravityUsageStore.swift:~169 (reload), AntigravityStatusline.swift:~246 | last-status.json shown without mtime/reset_time check; samples.jsonl fully re-parsed every 90s; rotation can shrink today's total. Add staleness check (S); incremental cost read is M | M |
| 9a | OPEN | Services/Cost/PricingCatalog.swift:96 (snapshot overlays fallback), :183 cache_write ?? 0 | snapshot shadows newer bundled fallback; missing cache_write priced as free but counts as priced. Apply fallback over snapshot when bundle is newer; treat nil cache_write as unpriced | S |
| 9b | OPEN (verify) | Services/Cost/ClaudeModelPricing.swift:23 | fastModeMultiplier 2.0 still unverified against Anthropic pricing; comment now says Opus-only but code applies to any `speed == fast`. Needs a doc check, then restrict | S |
| 10 | OPEN | Cost/CostLogFiles.swift:76 (carry + chunk copy), CostHistoryStore 90s tree enumerate, CostUsageCache track size< only, tz change ledger keys | perf/housekeeping, low priority. Cap carry buffer + skip over-long lines is the S piece | M |

## findings-state.md (ranked findings; the unnumbered concurrency-warning section is informational: OPEN, S each, mark helpers/keys `nonisolated`, none are races)
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1 | FIXED | c8d8934 | finishing setup starts ProcessDiscoveryService | - |
| 2 | FIXED | 1760a81 + 2df20df | waiting sessions never sleep; hook timeout clears card / keeps session waiting | - |
| 3 | OPEN | Services/NotchPanelManager.swift:110-117 (eager anyNeedsYouProvider()), :196 default provider uses sortedSessions | evaluate provider lazily after `enabled && hasFullscreenWindow`; use `sessions.values.contains` | S |
| 4 | OPEN | Services/NotchPanelManager.swift:176 (`.zero` rect when hidden), Core/NotchHitTestView.swift:36-38; refreshFullscreenState :492 | tracking rect removed while fullscreen and not rebuilt on flip. Stop returning .zero for tracking rect (hover guard already handles it) or call updateTrackingAreas from refreshFullscreenState | S |
| 5 | OPEN | AppDelegate.swift:180 (setupNotchWindow early return), :298 (repositionWindow guard) | when notchPanel == nil in repositionWindow call setupNotchWindow() | S |
| 6 | OPEN | Models/SessionData.swift:193 monitoredProcessId, Services/LazyNotchStateMachine.swift:601 defaultProcessAlive | pid-less sessions have no liveness; pid reuse not detected. Record process start time (proc_pidinfo) at first event and compare; add lastActivity staleness bound. Sub-point (a) pid-less staleness bound is a policy choice (default 5 h) | M |
| 7 | OPEN | Services/LazyNotchStateMachine.swift:186-213 (removeValue at 213 unconditional), :515-517 (defer nils newer task) | compare task identity/generation before removing (pattern from codexCompactionSignalRefreshGeneration) | S |
| 8 | OPEN | Services/NotchPanelManager.swift:378-385 (100ms island poll), ProcessDiscoveryService.swift:81-86 (10s scan forever), 2 defaults observers | island poll: use tracking area / mouse-moved path (M); pause discovery on display sleep (S). Rest acceptable | M |
| 9 | OPEN | Services/ProcessDiscoveryService.swift:114-117 | second scanOnce races poll loop's scan on previousCPUTimes/lastScanDate. Skip if a scan is in flight (flag) or fold into the loop | S |
| 10 | FIXED | 1760a81 | file-sync revival re-arms sleep timer | - |

## findings-ui.md
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1 | NEEDS-DECISION (+ small OPEN) | Views/NotchContentView.swift:126-139,183,475,1038,1256; Services/SessionStore.swift:31 sortedSessions | EarModel/NotchContentView restructure is the architecture choice. Separable OPEN S: cache sortedSessions in SessionStore (invalidate on mutation) and compute ear values once per body pass | L (S for cache) |
| 2 | NEEDS-DECISION | Views/NotchContentView.swift:91-96, 626-720, 944-993, 1129, +CollapsedRing | PanelRoute enum rewrite of navigation state; touches same file as UI-1; do together or not at all | L |
| 3 | OPEN | Mascots/MascotView.swift:78 | bob amplitude>0 forces 1/30 timeline for sub-pixel motion. Cap interval at 1/12-1/15 or quantise bob | S |
| 4 | OPEN | Views/AgendaEar.swift:59 (`.periodic by 1`), :59-128 width(of:), 5-min poll task | tick per second always, no isAnimationPaused. Tick every minute unless timer running/meeting <1h; cache widths; move poll into PlannerStore | M |
| 5 | OPEN | UI/WorkingIndicatorView.swift:22-100 (no isAnimationPaused), Views/Fleet/SessionFeedView.swift:341 (1s tick) | read isAnimationPaused in ShimmeringText and gate loop + TimelineView; schedule row tick from cacheSecondsLeft. MotionPolicy env value is the broader refactor (optional, M) | S-M |
| 6 | OPEN | UI/UserPromptBubbleView.swift:144-148,172 (promptAttributed computed twice), FileChipText.swift:106-112,340-346 | memoize parsed markdown in PromptBubbleCache keyed by prompt; keep file-size stat separate | S |
| 7 | OPEN (dup) + NEEDS-DECISION (split) | Views/UsageDetailView.swift:449 & :576 (duplicate periodDisplay mapping), PanelSettingsView.swift:~655-668 | extracting the shared Antigravity period mapping is S; splitting giant views into models is the NEEDS-DECISION part | S / L |
| 8 | OPEN, EAR-FPS | Views/GlowPetView.swift:93-99,120-127 | review/ear-fps already caps needs-you on-band to 15fps; idle 4 fps baseline for resting glow remains, needs profiling. Do NOT assign alongside ear-fps; revisit after merge | S |
| 9 | OPEN (low) | Views/Island/IslandEars.swift:60, IslandProgressLine.swift:39, Music/MusicView.swift:134, IslandPlayerView.swift:104 | switch `.animation(minimumInterval: 1, ...)` 1 Hz clocks to `.periodic`. Low value; bundle with UI-4 | S |
| 10 | STALE | n/a | "no finding" entry | - |

## findings-features.md
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1 | FIXED | dca7000 | unreadable notes/links no longer overwritten | - |
| 2 | FIXED | 7f78b3b | Ask hotkey refuses concealed pasteboard content. (Remaining note: copyResult writes untyped; minor) | - |
| 3 | OPEN (partial) | Ask/ClaudeAskRunner.swift:~75 (environment()) | PATH fixed in c54f71e. Still passes only HOME/USER/LOGNAME/PATH/CLAUDE_CONFIG_DIR: forward allowlist HTTPS_PROXY, HTTP_PROXY, NO_PROXY, NODE_EXTRA_CA_CERTS, ANTHROPIC_BASE_URL, CLAUDE_CODE_USE_BEDROCK/VERTEX | S |
| 4 | OPEN | Ask/ClaudeAskRunner.swift:208-220 (SIGTERM only on cancel, waits full timeout; drained.wait() on pipe EOF), :191 stdout.raw unbounded | on cancel escalate to SIGKILL after terminationGrace; bound drained.wait; cap stdout.raw | M |
| 5 | OPEN | Services/GlobalShortcutService.swift:~190-206 (failed register `continue`, lastAttemptedShortcuts set first) | do not record failed registers as attempted (retry on activation); expose failure to Settings. Default Opt-Cmd letters shadowing is a choice (NEEDS-DECISION for changing defaults) | M |
| 6 | OPEN | Services/NowPlaying/AppleScriptBackend.swift:126-133 send(), :135 poll() | wrap scripts in `if application id "..." is running`, re-check NSRunningApplication in send | S |
| 7 | OPEN | Services/NowPlaying/MediaRemoteBackend.swift:166 (failed=true sticky), :170 (2s restart no backoff), :114 | clear `failed` on next retain(), exponential backoff + retry budget | S |
| 8 | NEEDS-DECISION (+ small OPEN) | MCP/MCPRequestHandler.swift:84-112, MCP/MCPBridge.swift:110-113 | per-client auth model is a product/security choice (off-by-default setting + 0600 socket today). Separable OPEN S: distinguish timeout from "not running" in bridge message, advertise or drop `detail` in schema, make `today` not block past 5s | S |
| 9 | OPEN | Ask/AskAction.swift:181-186 | restrict `> open` URL scheme to http/https (match Signal.decode) | S |
| 10 | OPEN | Planner/FocusTimer.swift:314-324 (decode failure -> [] then overwritten), :333-337 (keys never pruned), no running-session restore | on decode failure don't overwrite; prune old day keys (>90d); relaunch recovery is optional | M |

## findings-tests.md
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1 | FIXED | d34c02a | DispatchTests/GlobalShortcut/TerminalBackends use suites (no UserDefaults.standard left in those files) | - |
| 2 | OPEN | Tests/SessionStoreTests.swift (15 sleeps), NotchPanelManagerTests.swift (12), SocketServerTests.swift (b1c34a6 added more) ; 39 sleep calls across the three | move poll helper to shared util, replace fixed sleeps. Conflicts with any unit editing those test files | M |
| 3 | OPEN | no tests reference CodexThreadSQLite, ScreenSelector, MediaRemoteBackend, MarkdownRenderer, ThemePacks, MascotCatalog, CostUsageModels (grep 0); NowPlayingAppleScript 1 | add focused tests for Codex SQLite parsing, ScreenSelector placement, MarkdownRenderer first | L |
| 4 | FIXED | d34c02a | focused preset now includes SessionStore, StateMachine, SocketServer, PermissionPolicy, hook installers | - |
| 5 | NEEDS-DECISION | n/a | real fix is splitting god-object sources (ClaudeUsageService 1457, NotchContentView, SessionStore); refactor choice | L |
| 6 | OPEN (low) | Tests/ClaudeCLIResolverTests.swift:~27,133-137,179-181 | stub `environment` instead of reading process CLAUDE_CONFIG_DIR | S |
| 7 | OPEN (low) | Tests/ClaudeCLIResolverTests.swift:125-139 | assert outcome not exact shell argv | S |
| 8 | NEEDS-DECISION | Terminal/AntigravityUsage/HookScriptImportIsolation tests | seam tests by design; real-osascript smoke tests would be a new test tier | M |
| 9 | OPEN | Tests/PermissionPolicyTests.swift (8 tests / 327 lines); no SessionStore+Approvals test file (73df662 added some in SessionStoreTests) | add deny/allow edge cases for PermissionPolicy | M |
| 10 | OPEN (partial) | scripts/test.sh | signing now disabled always (d34c02a) so the "not signed" retry reason is moot; still no flake retry/timing report, timeout-minutes 25 unchanged. Low value | S |

## findings-hygiene.md (sections 1-7; sub-bullets grouped)
| id | status | file:line | fix / reason | size |
|---|---|---|---|---|
| 1a user-facing lazyNotch in CONTRIBUTING/ISSUE_TEMPLATE/release.yml | OPEN | CONTRIBUTING.md:1, .github/ISSUE_TEMPLATE/bug_report.yml:2,19, feature_request.yml:2,8,16, .github/workflows/release.yml:88,176,185,195 | rename text to Notchfly. release.yml artifact/asset names (lazyNotch-$VERSION, export/lazyNotch.app) and DMG volname tie into the release pipeline/appcast: change with care or leave | S (text) / M (release.yml) |
| 1b website/ lazyNotch branding | NEEDS-DECISION | website/src/** | website/ vs site/ removal/redesign decision (memory: makeover later) | M |
| 1c stale xcstrings keys | OPEN | lazynotch/Localizable.xcstrings | file now has ~88 `stale` entries (not only 6); delete via Xcode "remove stale" or script. Mechanical but huge file, own commit | S |
| 1d internal identifiers | STALE | n/a | listed as fine | - |
| 2 site/ vs website/ | NEEDS-DECISION | site/, website/, docs/appcast.xml == website/public/appcast.xml | which landing page survives, whether appcast duplicate stays; release pipeline writes both | M |
| 3 TODO markers | OPEN (trivial) | scripts/create-release.sh:20 | TODO is profile-name note only; no code TODOs | S |
| 4a release notes/appcast stale (1.3.2, v1.3.3 off-branch) | NEEDS-DECISION | docs/appcast.xml, docs/release-notes | versioning scheme reset to 0.x (memory: version-bumps); do not reconcile 1.3.3 without owner call | S |
| 4b release.yml build-number check | OPEN/verify | project.pbxproj:347,385 CURRENT_PROJECT_VERSION = 22 equals published 22; MARKETING_VERSION now 0.16.1 | release.yml:68-76 would fail until CURRENT_PROJECT_VERSION > latest appcast. Bump at release time, owner call | S |
| 5a scripts fire_state.sh:48 stale path | OPEN | scripts/fire_state.sh:48 | change to lazynotch/lazynotch/NotchShape.swift (use repo-relative) | S |
| 5b create-release.sh APP_NAME="lazyNotch" vs lazynotch.app | OPEN | scripts/create-release.sh:16 | verify against release.yml before changing; unreferenced script, could delete | S |
| 5c generate-backgrounds.py + scripts/assets/backgrounds/* stale | OPEN | scripts/generate-backgrounds.py | delete script and 2 tilesets (outputs removed per E1) | S |
| 5d unreferenced shots.sh/energy_probe.sh/refresh-devin-pricing.py | NEEDS-DECISION | scripts/ | dev tools; energy_probe has personal config dir path | S |
| 6 unreferenced assets | OPEN | assets/keychain-popup.png, emotion-settings.png, download-macos.svg | delete (0 refs) | S |
| 7 CONTRIBUTING/issue links to upstream sk-ruban/notchi | NEEDS-DECISION | CONTRIBUTING.md:9, .github/ISSUE_TEMPLATE/config.yml:4 | point at harshaanNihal/lazynotch or keep upstream: owner call | S |

## Proposed Wave 3 units (disjoint files; one worktree each)

| unit | worker | items | files touched | risk |
|---|---|---|---|---|
| W3-A Hooks hardening | Sonnet | hooks 3, 7 (settings `timeout` + MCP wait), 9, 10a | Resources/lazynotch-hook.sh, lazynotch-codex-hook.sh, lazynotch-devin-hook.sh, Models/HookEvent.swift, Services/HookFile.swift, HookInstaller.swift, CodexHookInstaller.swift, DevinHookInstaller.swift, SocketServer.swift (MCP wait only) + their tests | Medium: installers just reworked; backup/mtime check on user config; `timeout` changes written settings (existing-install migration) |
| W3-B Usage correctness | Sonnet | usage 4, 6, 7, 8, 9a, 9b, 10 (+ 5's backoff-only part if wanted; not the probe removal) | Services/CodexUsageService.swift, ClaudeCLIResolver.swift, Antigravity/AntigravityUsageStore.swift, Cost/PricingCatalog.swift, ClaudeModelPricing.swift, CostUsageCache.swift, CostLogFiles.swift + tests | Medium: cost ledger/cache invalidation; keep ClaudeUsageService.swift OUT (NEEDS-DECISION) |
| W3-C1 Panel/screen lifecycle | Sonnet | state 3, 4, 5, 8 (island poll) | Services/NotchPanelManager.swift, Core/NotchHitTestView.swift, AppDelegate.swift, NotchPanelManagerTests | Low-Medium: hit-testing/hover regressions; avoid GlowPetView |
| W3-C2 State machine hygiene | Sonnet | state 6, 7, 9, 8 (discovery pause) | Services/LazyNotchStateMachine.swift, Models/SessionData.swift, Services/ProcessDiscoveryService.swift + tests | Medium: pid start-time liveness can kill live sessions if wrong; ship 7 and 9 first (S, safe) |
| W3-D1 Ask/MCP | Sonnet | features 3 (env), 4, 9, 8 (small: message/detail schema) | Ask/ClaudeAskRunner.swift, Ask/AskAction.swift, MCP/MCPBridge.swift, MCP/MCPRequestHandler.swift + tests | Low-Medium: subprocess teardown |
| W3-D2 NowPlaying/shortcuts/focus | Haiku (6, 7 mechanical) + Sonnet review | features 5, 6, 7, 10 | Services/GlobalShortcutService.swift, NowPlaying/AppleScriptBackend.swift, MediaRemoteBackend.swift, Planner/FocusTimer.swift + tests | Low |
| W3-E Motion/idle cost UI | Sonnet | ui 3, 4, 5, 6, 7-dup (shared Antigravity mapping), 9 | Mascots/MascotView.swift, Views/AgendaEar.swift, UI/WorkingIndicatorView.swift, Views/Fleet/SessionFeedView.swift, UI/UserPromptBubbleView.swift, Views/UsageDetailView.swift, Views/Island/*, Views/Music/MusicView.swift. Do NOT touch Views/GlowPetView.swift (ear-fps) or NotchContentView.swift. No colour changes (memory) | Low-Medium: animation behaviour; visual verification |
| W3-F Hygiene + test cleanup | Haiku (mechanical) | hygiene 1a (text only), 1c, 3, 5a, 5c, 6; tests 6, 7; tests 2/3/9 later | CONTRIBUTING.md, .github/ISSUE_TEMPLATE/*, scripts/*, assets/*, Localizable.xcstrings, Tests/ClaudeCLIResolverTests.swift. Run tests 2 (sleep replacement in SessionStoreTests/NotchPanelManagerTests/SocketServerTests) only AFTER C1/C2/A merge to avoid test-file conflicts | Low (xcstrings edit large; own commit) |

Needs owner decision before any unit (not assigned): usage 5 (/v1/messages fallback), ui 1/2/7-split (NotchContentView/PanelRoute/view splits), features 8 (MCP auth model), features 5 default hotkeys, tests 5/8, hygiene 1b/2/4a/5d/7, website/ removal.
Overlap note: UI-8 (GlowPetView idle fps) is the only item touching review/ear-fps files; excluded from W3-E. W3-C1 and W3-E both avoid GlowPetView.
