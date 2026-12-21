# Rework A, C, B: event reducer, one agent roster with persistence, one integration per provider

Date 2026-12-12. Base: branch `planner`. Status: design, approved for implementation in the steps below.
Inputs: `docs/audits/2026-12-12-review/findings-first-principles.md` (F2-F6, F8), `findings-state.md`, `triage.md`,
`docs/audits/2026-12-11-code-quality.md`, and Waves 1-3 (`git log`): subagent events clobbering the parent (eb4df5f),
sleeping while waiting (1760a81), event ordering (b1c34a6), wait timeouts (2df20df), pid reuse (fbdc638). Each of those
was a symptom of one of three root causes this plan removes:

1. Many writers change a session's lifecycle. Nothing owns the transitions. (A)
2. Many places decide whether to interrupt the user, each with its own gates. (A)
3. The provider and the source of an agent are encoded as strings and `provider == .x` checks, and they are merged in the view. (B, C)

Paths are relative to `lazynotch/lazynotch/` unless they start with `lazynotch/Tests/` or `docs/`.
Piece D (the NotchContentView split) is designed separately. It owns `NotchContentView*.swift` and `Views/*`. Coordination points are in §3.3.

---

## 1. Target types

All new code is `@MainActor` by default (project setting). The reducer and the policy are pure: they read no singleton, no clock and no file.
Purity comes from their inputs, not from `nonisolated`, so no helper needs re-annotating.

### 1.1 A: observations

```swift
// Models/AgentObservation.swift
/// One thing a source saw an agent do. Hooks, transcripts, the Codex thread db, timers, the user and relaunch all speak this.
struct AgentObservation {
    let sessionKey: ProviderSessionKey
    /// Where the agent runs, as a hook reports it. Nil for non-hook sources.
    var context: ObservedContext?
    let kind: Kind

    enum Kind {
        // Agent activity (hooks and transcript parsing)
        case sessionStarted
        case promptSubmitted(PromptRecord)              // text already provider-normalised (Claude pasted-content tags stripped)
        case toolStarted(ToolCall)
        case toolFinished(ToolCall, succeeded: Bool)
        case permissionRequested(ToolCall, suggestions: [AnyCodable]?, requestId: String?)
        case compacting
        case turnEnded(reply: AssistantMessage?)        // Devin's last_assistant_message; id made at normalisation
        case helperStarted(id: String)                  // anonymous ids are made at normalisation, not in the reducer
        case helperStopped(id: String?)
        case helperActive(id: String)                   // any helper event that only proves the helper is alive
        case ended                                      // SessionEnd, pid gone, Codex thread archived or deleted
        // Lifecycle signals from non-hook sources
        case transcriptSynced(TranscriptSync)           // messages appended, interrupted, watcher active
        case compactionSignal(CodexCompactionSignal?)
        case idleTimeout                                // the sleep timer fired
        // The user
        case answered(SessionAnswer?, delivered: Bool)  // answer, approve, deny, cancel paths in SessionStore+Approvals
        case interactionExpired(requestId: String)      // the hook stopped waiting
        case dismissed                                  // user dismissal or sleep retirement; keeps the transcript position
        // Relaunch (C2)
        case restored(PersistedSession)
    }
}

struct ObservedContext {            // replaces HookEvent's 15 runtime fields
    var cwd: String
    var transcriptPath: String?
    var isInteractive: Bool?
    var processId: Int?             // one field; B1 deletes claudeProcessId/codexProcessId/devinProcessId
    var codexOrigin: CodexOrigin?
    var claudeConfigDir: String?
    var herdrPaneId: String?
    var terminal: [String: String]?
    var permissionMode: String?
}

struct ToolCall { var id: String?; var name: String?; var input: [String: AnyCodable]? }
struct TranscriptSync { var messages: [AssistantMessage]; var interrupted: Bool; var watcherActive: Bool }
struct PromptRecord {               // what UserPromptSubmit carries today, minus HookEvent's loose fields
    var text: String?
    var hasAttachments = false, imageAttachments: [UserPromptImageAttachment] = [], hasOtherAttachments = false
}
enum UsageTrigger: Equatable { case sessionStarted, promptSubmitted, turnEnded, lastSessionEnded }
enum TranscriptFormat { case claudeJSONL, codexRollout }   // B1: replaces ConversationParser's provider switch
```

There is no `status` string anywhere. `NormalizedAgentEvent` survives only as the hook vocabulary (its raw values are the
`hookEventName` that permission responses echo back to Claude).

The status table this replaces is below. It was computed in three Python scripts plus `ConversationParser`. Swift only ever read three facts
from it: `isProcessing = status ∉ {waiting_for_input, ended}`, `isDone = status == waiting_for_input`, and `success = status != "error"`.

| Event | Claude hook | Codex hook | Devin hook | Transcript (Codex) | busy? | Notes |
|---|---|---|---|---|---|---|
| SessionStart | waiting_for_input | waiting_for_input | waiting_for_input | – | no | so `case .sessionStarted: if isProcessing` in `SessionStore.process` is unreachable |
| UserPromptSubmit | processing | processing | processing | – | yes | |
| PreToolUse | running_tool | – | running_tool | running_tool | yes | so `if isDone` sound branch in `handleEvent` is unreachable |
| PostToolUse | processing | – | processing | processing / error | yes | `error` only from Codex transcripts → `succeeded: false` |
| PermissionRequest | waiting_for_input | – | – | waiting_for_input | **no** | quirk kept: ends the turn (`finishTurn`), affects the mascot's clean-turn streak |
| PreCompact | compacting | – | – | – | yes | the `default:` sound branch only sees this, so it is unreachable |
| Stop | waiting_for_input | waiting_for_input | waiting_for_input | – | no | |
| SubagentStart | processing | – | – | – | yes | |
| SubagentStop | waiting_for_input | – | – | – | (not applied) | a helper stopping never flips the parent |
| SessionEnd | ended | – | ended | – | no | |

The Claude script uses `input_data.get('status', map)`. **Assumption**: Claude Code's hook input has no top-level `status` key (none is
documented, and no test or fixture has one), so the map always wins. A1's table test pins today's behaviour. If Claude ever adds the key,
this table is where to handle it.
A1 encodes this table once, in Swift, as `AgentObservation.Kind.marksBusy`, and adds a test that pins it.

### 1.2 A: the reducer

`SessionData` stays the `@Observable` class that the views read. Its read API keeps the same property names, so D's views do not change.
What changes is that the reducer-owned fields move into one value, and only the reducer produces a new value.

```swift
// Models/SessionLifecycle.swift
/// Everything a transition reads or writes. A value: the reducer returns a new one.
struct SessionLifecycle {
    var task: LazyNotchTask = .idle
    var waitingSince: Date?
    var isProcessing = false
    var turnStartedAt: Date?, lastTurnEndedAt: Date?, lastTurnWasClean = false, cleanTurnStreak = 0
    var lastActivity: Date
    var recentEvents: [SessionEvent] = [], recentAssistantMessages: [AssistantMessage] = [], recentAnswers: [SessionAnswer] = []
    var lastUserPrompt: String?, lastUserPromptHasAttachments = false
    var lastUserPromptImageAttachments: [UserPromptImageAttachment] = [], lastUserPromptHasOtherAttachments = false
    var promptSubmitTime: Date?
    var permissionMode = "default"
    var pendingQuestions: [PendingQuestion] = []
    var pendingQuestionResponseContext: PendingQuestionResponseContext?
    var runningHelpers: Set<String> = [], helperLastSeen: [String: Date] = [:]
    var plan = PlanTracker()
    var touchedFiles: [String: Date] = [:]
    var runtime: SessionRuntime                     // processId, codexOrigin, herdrPaneId, terminal, claudeConfigDir(+Directory), transcriptPath
    var compactionSignal: CodexCompactionSignal?    // holds .compacting against a .working write
    var armedPullRequestTools: Set<String> = []     // was SessionStore.armedPullRequestInvalidations
    var promptBackfillAttempted = false             // was SessionStore.promptBackfillAttempted

    // Today's SessionData mutators move here as `mutating` funcs with an explicit `now:`
    // (updateTask, updateProcessingState, recordUserPrompt, recordPreToolUse, recordPostToolUse, setPendingQuestions, ...).
}

@MainActor @Observable final class SessionData: Identifiable {
    let id: String, provider: AgentProvider, rawSessionId: String, sessionKey: ProviderSessionKey
    let cwd: String, sessionStartTime: Date, isInteractive: Bool
    private(set) var lifecycle: SessionLifecycle
    var task: LazyNotchTask { lifecycle.task }          // forwarding, same names as today
    var isProcessing: Bool { lifecycle.isProcessing } // ... one line per field the views read
    // Enrichment, set by effect completions and never read by the reducer:
    private(set) var gitBranch: String?, gitPullRequest: GitPullRequest?, claudeSessionName: String?, codexTitle: String?
    private(set) var hostBundleIdentifier: String?, diffSummary: MergeGuard.DiffSummary?, contextTokens: Int?, isFastMode = false
    private(set) var currentSpinnerVerb: String
    init(sessionKey: ProviderSessionKey, cwd: String, isInteractive: Bool = true, sessionStartTime: Date = Date(),
         lifecycle: SessionLifecycle? = nil)          // tests build fixtures with a lifecycle value, not mutators
    func apply(_ next: SessionLifecycle) { lifecycle = next }   // SessionStore is the only caller
}

// Services/SessionReducer.swift
enum SessionReducer {
    /// The whole transition table. No singletons, no Date(), no UUID(), no randomness.
    static func reduce(
        _ state: SessionLifecycle,
        _ observation: AgentObservation,
        capabilities: ProviderCapabilities,   // A2 passes `provider`; B1 swaps it for capabilities
        now: Date
    ) -> (SessionLifecycle, [SessionEffect])
}

enum SessionEffect: Equatable {
    // Transcript tracking: the runner owns watchers and the parser
    case markTranscriptPosition(path: String), cancelPositionMark
    case watchTranscript(path: String), stopWatchingTranscript, syncTranscript(path: String)
    case stopTracking(keepTranscriptPosition: Bool)
    case armSleepTimer                          // the runner's timer comes back as .idleTimeout
    case abandonInteraction(requestId: String)  // computed by comparing before/after responseContext.requestId
    // Lookups whose results land on SessionData's enrichment setters, not as observations
    case refreshGitBranch, invalidatePullRequests(cwd: String), refreshDiff, advanceSpinnerVerb, resolveHostBundle(processId: Int)
    case backfillPrompt(transcriptPath: String), refreshSessionName(processId: Int, after: Duration)
    case refreshPermissionMode(transcriptPath: String), noteClaudeAccount, refreshThreadMetadata
    case usage(UsageTrigger)                    // .sessionStarted, .promptSubmitted, .turnEnded
    // The user
    case attention(AttentionMoment)
    case needsYouResolved                       // left .waiting or ended: the ears drop the readout
}
```

`SessionStore.apply(_:) -> SessionData?` is the single entry point. It does the following, in order:

1. It resolves the transcript path once (`ConversationParser.resolvedTranscriptPath`, from B1 the integration's) into `context.transcriptPath`.
2. If the observation is `.sessionStarted` for an unknown key, it reduces against a fresh lifecycle, keeps only the effects, and remembers the
   start time for the next observation. This is today's pending-start rule.
3. Otherwise it gets or creates the session. A session created by any kind other than prompt, stop or ended also gets `.watchTranscript`.
   This is today's `isNewSession` rule.
4. It calls `SessionReducer.reduce`, then `session.apply(next)`.
5. On `.ended` or `.dismissed` it removes the session and fixes up selection and display numbers.
6. It returns the effects to `LazyNotchStateMachine`.

`LazyNotchStateMachine` keeps its name, because views reference it, but it becomes the effect runner. It holds the file watchers, the parser
sync, the per-session sleep timers, the pid and Codex monitors, and the retirement timer. After every apply it re-arms the monitors
idempotently, exactly as `refreshProcessMonitoring` and `refreshCodexThreadMetadataMonitoring` do today.

Every writer of `task`, `isProcessing` or `pendingQuestions` becomes an observation, so the reducer is the only owner of transitions:

| Today's writer | Becomes |
|---|---|
| `SessionStore.process` (all hook events) | the hook kinds |
| `applyParsedSessionEvents` (fake `HookEvent`s) | `.toolStarted` / `.permissionRequested` / `.toolFinished` from `ConversationParser` |
| `reconcileFileSyncResult` | `.transcriptSynced` (revive, interrupt, clear the 2 s waiting guard) |
| `SessionData.resetSleepTimer` Task → `updateTask(.sleeping)` | `.armSleepTimer` effect → `.idleTimeout` (the reducer ignores it while waiting) |
| `SessionData.updateCodexCompactionSignal` | `.compactionSignal` |
| `HookEvent.syntheticEnd` (pid gone, Codex archived or deleted) | `.ended` |
| `SessionStore+Approvals` answer, approve-all-safe, deny, cancel | `.answered(_, delivered:)`. Broker IO and the approval log stay in Approvals. |
| `expireInteractionRequest` | `.interactionExpired` |
| `dismissSession`, `retireLongSleepingSessions` | `.dismissed` |
| `seedDemoPermissionRequests` (DEBUG) | `.permissionRequested` |
| `DebugEarHooks` (DEBUG) `updateTask(.working)` | `.promptSubmitted(PromptRecord(text: nil))` |

```swift
struct SessionRuntime: Equatable {  // where the agent runs; merged from each hook's context ("kept once known" as today)
    var processId: Int?                 // A2 keeps today's three pid fields here; B1 collapses them into this one
    var processStartedAt: TimeInterval? // moved from LazyNotchStateMachine's private processStartTimes (C2 needs it to persist)
    var codexOrigin: CodexOrigin?
    var herdrPaneId: String?
    var terminal: [String: String]?
    var claudeConfigDir: String?, claudeConfigDirectory: URL?
    var transcriptPath: String?         // resolved once by the store (Claude's derived fallback included)
}
```

The store fills `processStartedAt` the first time it sees a pid: it calls `dependencies.processStartTime` (the existing `proc_pidinfo`
read) at the boundary, before it reduces. The pid-reuse check then compares against the lifecycle, not a private dictionary, and C2
persists it.

**The sleep timer re-arm rule.** The reducer emits `.armSleepTimer` in exactly the cases today's code calls `resetSleepTimer`. Each case is
pinned by a `SessionReducerTests` case. This is the bug class 1760a81 fixed.
1. After any hook-sourced observation except `.ended` and the pending `.sessionStarted`. This is the tail of today's `handleEvent`, and
   the runner appends it in A2 because only it knows the path.
2. When `task` leaves `.waiting` for anything but `.sleeping`.
3. When a non-empty card is cleared.
4. On the `.transcriptSynced` revive.
5. On `.restored` (C2).

Transcript-parsed tool events and compaction signals do not re-arm unless rule 2 or 3 applies.
`.idleTimeout` sets `.sleeping` only when the session is not waiting and has no card.

### 1.3 A: AttentionPolicy

```swift
// Services/AttentionPolicy.swift
enum AttentionMoment: Equatable {
    case needsYou(ask: String?)               // entered .waiting
    case finished(failed: Bool, wasBusy: Bool) // .turnEnded
    case reminder(minutes: Int)               // still waiting after the reminder delay
    case focusReleased                        // Focus ended with finishes held
}

struct AttentionContext {                     // assembled by the runner from AppSettings, FocusTimer, panel and terminal state
    var isInteractive: Bool
    var soundSelected: Bool                   // notificationSoundSelection != .none (mute sets .none)
    var isMuted: Bool
    var terminalFocused: Bool                 // TerminalFocusDetector, synchronous
    var focusHoldsFinishes: Bool              // QuietFocus.shouldHold(phase:settingOn:)
    var glow: EdgeGlowSettings
    var liveEars: Bool
    var hiddenForFullscreen: Bool
}

struct AttentionDecision: Equatable {
    var sound = false
    var glow: EarReadout.Status?              // fired through EdgeGlowController.fire (rate limit, pane check, display asleep)
    var ear: EarReadout.Status?               // offered to EarReadoutController (queue, dwell, suppression while open or hovered)
    var announce = false                      // AttentionAnnouncer (grouping, 10 s cooldown)
    var holdFinish = false                    // QuietFocus.hold
}

enum AttentionPolicy {
    static func decide(_ moment: AttentionMoment, _ context: AttentionContext) -> AttentionDecision   // pure
}
```

The gates per channel are set out below. **P** means the gate moves into `AttentionPolicy.decide`. **M** means it stays as channel
mechanics inside the device. The rule: whether to interrupt is policy, and whether the device can or should repeat is mechanics.

| Gate | Sound | Glow | Ear | Announce | Reminder | Owner after A4 |
|---|---|---|---|---|---|---|
| Session is interactive | required | ignored | ignored | required | sound and announce only | P |
| Sound selected / muted | required | `onlyWhenMuted` option | – | – | sound | P |
| Any terminal frontmost | blocks | – | – | – | sound | P (sync input) |
| The agent's own pane focused (async, `stayQuietInPane`) | – | blocks → QuietDip | – | – | glow | **M** (stays in EdgeGlowController: async, bounded 0.5-1.5 s) |
| Focus run holds finishes | held (QuietFocus) | blocks done/failed | blocks done/failed | – | blocks everything | P |
| Per-status glow toggles | – | yes | – | – | yes | P |
| Hidden for fullscreen | – | blocks done/failed | suppressed | – | – | P (glow), M (ear) |
| Live ears setting | – | – | required | – | ear | P |
| Panel open or hovered | – | – | suppressed | – | – | M |
| 2 s per-session cooldown | yes | – | – | – | – | M (SoundService) |
| Rate limiter, display asleep | – | yes | – | – | – | M (EdgeGlowController) |
| 10 s cooldown, grouping of 3 | – | – | – | yes | – | M (AttentionAnnouncer) |

The policy has no auto-open field. No code opens the panel on attention today: the only automatic `expand` calls are first-run setup and DEBUG
launch flags. See open question 1.

### 1.4 B: provider integration

```swift
// Services/ProviderIntegration.swift  (renamed from AgentProviderAdapter.swift)
nonisolated struct ProviderCapabilities: Sendable {
    var hooks = true                          // false: Antigravity
    var permissionPrompts = false             // answer from the notch (Claude)
    var usageResumeTriggers = false           // Claude
    var derivedTranscriptFallback = false     // Claude
    var backfillsPrompt = false, namesSessionsByProcess = false, accounts = false   // Claude
    var permissionModeFromTranscript = false, threadMetadata = false, marksTranscriptOnSessionStart = false  // Codex
    var refreshesUsageOnTurnEnd = false       // Devin
}

nonisolated protocol ProviderIntegration: Sendable {
    var provider: AgentProvider { get }
    var capabilities: ProviderCapabilities { get }
    var displayName: String { get }
    var spinnerVerb: String { get }
    var transcriptFormat: TranscriptFormat? { get }     // .claudeJSONL, .codexRollout, nil
    // Hooks (unchanged members from AgentProviderAdapter)
    func installIfNeeded() -> Bool; func uninstall(); func isProviderAvailable() -> Bool; func isInstalled() -> Bool
    var hookScriptURL: URL? { get }; func configureForLaunch()
    func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation?
    // Sessions
    func monitoredProcessId(_ s: SessionLifecycle, hostBundleId: String?) -> Int?   // default: s.runtime.processId
    func appURL(rawSessionId: String, _ s: SessionLifecycle) -> URL?              // default nil; Codex desktop thread URL
    // Usage
    @MainActor var usage: (any ProviderUsage)? { get }
}

extension AgentProvider {           // the one switch; adding a provider = one case + one arm + one file
    nonisolated var integration: any ProviderIntegration { switch self { case .claude: ClaudeIntegration() /* … */ } }
    static let hooked = allCases.filter { $0.integration.capabilities.hooks }
}

@MainActor protocol ProviderUsage: AnyObject {
    var isEnabled: Bool { get }
    var windows: [UsageWindow] { get }       // what UsageWindow.all builds per provider today
    var headline: QuotaPeriod? { get }       // the ring's own-provider fallback
    var isUnlimited: Bool { get }            // Codex credits without quota, Devin without quota
    var liveQuotaDisclosure: LocalizedStringResource? { get }
    func handle(_ trigger: UsageTrigger)     // resume triggers, turn end, last session ended
}
```

A new provider still needs a `ChartSeries` colour and a `MascotSlot` if it wants its own. Those enums stay where they are on purpose
(theme frozen, mascots isolated), and without entries the provider gets the defaults.

### 1.5 C: one roster, typed identity, persistence

```swift
// Models/AgentID.swift   (C4; replaces Views/Fleet FlockMemberID and its "herdr:"/"proc:" prefix parsing)
nonisolated enum AgentID: Hashable, Sendable {
    case session(ProviderSessionKey)    // hooked
    case herdrPane(String)              // Herdr-only agent
    case process(pid_t)                 // found by the process scan
}

// Services/AgentRoster.swift
struct AgentEntry: Identifiable {
    let id: AgentID
    let source: Source
    enum Source {
        case hooked(SessionData)
        case herdr(HerdrAgent, activity: HooklessActivity?)
        case process(DiscoveredAgent)
    }
}

enum AgentRoster {
    struct HookedClaim: Hashable { let provider: AgentProvider; let cwd: String; let pid: pid_t?; let herdrPaneId: String? }
    /// The single dedup rule set. Pure: callers pass snapshots. C1: discovery calls it per scan. C4: the store calls it per read.
    static func claim(
        hooked: [HookedClaim],
        herdr: [HerdrAgent],
        herdrActivity: (HerdrAgent) -> HooklessActivity?,
        discovered: [DiscoveredAgent],
        hookedKinds: Set<String>          // AgentProvider.hooked raw values
    ) -> (herdr: [(HerdrAgent, HooklessActivity?)], processes: [DiscoveredAgent])
}

extension SessionStore {
    /// Hooked sessions, then Herdr-only agents, then discovered processes, deduped live. Views render this and never merge.
    var agents: [AgentEntry] { get }      // C4; respects the show-hookless and read-activity settings
}

// ProcessDiscoveryService (C4): publishes every agent it finds; the claim moves out
struct DiscoveredAgent: Identifiable, Equatable, Sendable {
    let pid: pid_t, name: String, cwd: String, mood: PetMood
    var activity: HooklessActivity?
    var ancestors: [pid_t] = []          // new: parent chain, 6 levels, for the hooked-ancestor claim
    var sessionId: String? { activity?.sessionId }
}

// Services/SessionPersistence.swift (C2)
struct PersistedSession: Codable, Equatable {      // fields and rules in §4
    let provider: AgentProvider; let sessionId: String; let cwd: String; let startedAt: Date
    var lastActivity: Date?, interactive: Bool?, sleeping: Bool?, transcriptPath: String?
    var processId: Int?, processStartedAt: TimeInterval?, codexOrigin: CodexOrigin?, hostBundleId: String?
    var herdrPaneId: String?, terminal: [String: String]?, claudeConfigDir: String?, permissionMode: String?
    init(_ session: SessionData)
}

enum SessionPersistence {
    static let currentVersion = 1
    static func load(from url: URL = defaultURL, now: Date = Date(),
                     isAlive: (Int, TimeInterval) -> Bool, maxIdleAge: TimeInterval,
                     excludedAccountKeys: Set<String>) -> [PersistedSession]   // keep rules applied; never throws
    static func save(_ records: [PersistedSession], to url: URL = defaultURL) // atomic, 0600
}
```

The store owns save scheduling. After each `apply` it compares `sessions.values.map(PersistedSession.init)` with the last saved array, and
when they differ it debounces a `save`. Restore is just another observation (`.restored`), so the reducer decides what a restored session
looks like, and no separate restore code path writes to `SessionData`.

---

## 2. Data flow

### Before

```
lazynotch-*-hook.sh  python: status_map, ps for pid/interactive
   │ JSON {event, status:String, ...}
SocketServer (ArrivalOrderGate) → IntegrationCoordinator → adapter.normalize → HookEvent{event, status:String, 27 fields}
   │ AsyncStream → MainActor
LazyNotchStateMachine.handleEvent
   ├─ SessionStore.process(event)        20+ SessionData setters; git/PR/name/permission-mode/backfill/broker side effects
   ├─ entered waiting? → AttentionAnnouncer + EdgeGlow(.needsYou)
   ├─ per event: SoundService, EdgeGlow(.done/.failed), QuietFocus, watchers, parser sync, usage triggers, Devin refresh
   └─ session.resetSleepTimer()          Task inside SessionData → updateTask(.sleeping)
ConversationParser → ParsedSessionEvent{status:String} → fake HookEvent → SessionStore.process   (no sound, glow or announce)
                   └→ reconcileFileSyncResult → session.updateTask directly
Codex sqlite → SessionData.updateCodexCompactionSignal → updateTask;  archived → fake HookEvent(.sessionEnded)
pid poll → fake HookEvent(.sessionEnded);   Approvals UI → session.clearPendingQuestions / updateTask directly
NotchContentView.body ─ earSnapshots diff ─→ EarReadoutController.ingest → EarTransitions (ears) → WaitReminder.sync → glow+sound+announce
ProcessDiscoveryService.scanOnce reads SessionStore + HerdrService, drops hooked pids/cwds (10 s stale)
FlockRoster (Views/Fleet) = sessions ∪ Herdr minus hooked panes ∪ discovered, ids "herdr:…"/"proc:…"/"claude:…" parsed back by prefix
Relaunch → sessions = []   (an Orca chat with no tty is invisible to discovery and vanishes)
```

### After

```
hook.sh (no status) → SocketServer → IntegrationCoordinator → provider.integration.normalize → AgentObservation{key, context, kind}
ConversationParser → .toolStarted / .permissionRequested / .toolFinished / .transcriptSynced
Codex thread monitor → .compactionSignal / .ended    pid monitor → .ended    sleep timer → .idleTimeout
Approvals → .answered / .interactionExpired    dismiss, retire → .dismissed    launch → .restored(record)
        │ all on MainActor
SessionStore.apply(obs)
   (next, effects) = SessionReducer.reduce(session.lifecycle, obs, capabilities, now)
   session.apply(next)                     views read SessionData exactly as before
   SessionPersistence.scheduleSave()       (C2)
   LazyNotchStateMachine runs effects:        watchers, parser, timers, lookups
       .attention(m) → AttentionPolicy.decide(m, context) → SoundService | EdgeGlowController.fire | EarReadoutController.offer | AttentionAnnouncer | QuietFocus
       after every apply: WaitReminder.sync(store.waitingSessions)
SessionStore.agents = AgentRoster.claim(sessions, HerdrService.agents, ProcessDiscoveryService.agents)   live, typed AgentID
   → FlockRoster, ScreenHandoff and the hookless detail view render it; they no longer merge
Usage → provider.integration.usage (windows, headline, isUnlimited) → ring, footer, usage page
```

---

## 3. Steps

Every step ships green on `CI=1 ./scripts/test.sh all` (about 1970 tests), follows `docs/audits/2026-12-12-review/WORKER-RULES.md`
(own worktree off `planner`, behaviour-level tests first, one commit per fix), and is behaviour-preserving unless it lists changes.
Each step migrates its callers and deletes the legacy path in the same step. No step leaves a parallel API behind, with one
exception: between A2 and A3, `HookEvent` is the input type of `apply`.

### 3.1 Order

```
parallel with D:   A1 → A2 → A3 → B1          C1 → C3          A2 → C2          A1 → A5
after D merges:    A3 + D → A4      C1 + D → C4      B1 + D → B2 → B3
```

"Parallel with D" means the step touches no file D owns. It does not mean the steps can run alongside each other. A1, A2, A3, B1 and C2
all edit `SessionStore.swift`/`LazyNotchStateMachine.swift`, so run them one at a time in the order above. C1, C3 and A5 touch disjoint files
and can run alongside any of them. A5 is the exception: it edits `HookEvent.swift` and `HookInteraction.swift`, so slot it between
two of the serial steps.

| Step | Title | Depends on | Parallel with D | Size | Worker |
|---|---|---|---|---|---|
| A1 | Swift decides busy/done/success; `status` leaves Swift | – | yes | M | Sonnet |
| A2 | SessionLifecycle + SessionReducer + effect runner | A1 | yes | L | Sonnet, Opus review |
| A3 | AgentObservation replaces HookEvent end to end | A2 | yes | M | Sonnet |
| A5 | Hook scripts stop sending `status`; one wait timeout | A1 | yes | S | Haiku |
| C1 | One pure claim function for agent dedup | – | yes | S | Sonnet |
| C2 | Session persistence and restore | A2 (A3 preferred) | yes | M | Sonnet |
| C3 | Discovery sees Orca-hosted `claude` | C1 | yes | S | Haiku |
| B1 | ProviderIntegration absorbs the Services/Models provider checks | A3 | yes | M | Sonnet |
| A4 | AttentionPolicy; ears and reminder fed by the store | A3, D | **no** | M | Sonnet; Fable or Opus reviews the matrix |
| C4 | The store owns the merge; typed `AgentID`; views render only | C1, D | **no** | M | Sonnet |
| B2 | Antigravity becomes a provider; fold the duplicate enums | B1, D | **no** | M | Sonnet |
| B3 | One usage surface per provider | B2 | **no** | M-L | Sonnet |

### 3.2 Step details

**A1. Swift decides busy, done and success; `status` leaves Swift** (M, Sonnet, parallel with D)
- Goal: delete status strings from the Swift side. Behaviour-preserving.
- Changes:
  - Add `NormalizedAgentEvent.marksBusy` as the table in §1.1.
  - `HookEvent.status` → removed. Add `toolSucceeded: Bool = true`.
  - `ParsedSessionEvent.status` → `toolSucceeded`.
  - `AgentHookEnvelope.status` → `(try? decodeIfPresent) ?? nil` and unused, so old and new scripts both decode.
  - Delete `SessionStore.isProcessingStatus`, `LazyNotchStateMachine` `isDone` and its two unreachable sound branches (`.preToolUse if isDone`,
    `default:`), and the unreachable `case .sessionStarted: if isProcessing`.
- Files: Models/HookEvent.swift, Services/{SessionStore,LazyNotchStateMachine,ConversationParser,*ProviderAdapter}.swift, lazynotch/Tests/{SessionStore,LazyNotchStateMachine,ApprovalLog,MergeGuard,SubagentHelpers,SleepRetirement,AgentProviderAdapter}Tests.swift.
  Test helpers lose their `status:` argument (about 203 call sites, mechanical; the `"error"` ones become `toolSucceeded: false`).
  Audit of the pairs these tests use, done now:
  - Every `event:`/`status:` pair matches the table, except six `.sessionStarted` with `"processing"` (LazyNotchStateMachineTests lines 138,
    239, 256, 284, 300, 332) and three `.preToolUse` with `"processing"`.
  - The six target sessions that don't exist yet, so they take the pending-start path, where status is never read.
  - The three are busy either way.
  - No test pins the deleted branches.
- Tests to add:
  - A table test that encodes the three scripts' old status maps as literals and asserts `marksBusy` agrees, for every provider and event.
  - An envelope test: it decodes both with and without `status`.
  - A Codex transcript test: a failed tool still records `.error`.
- Risk: low. The table is the proof.

**A2. SessionLifecycle, SessionReducer and the effect runner** (L, Sonnet, Opus review, parallel with D)
- Goal: one owner for transitions. Behaviour-preserving, including the quirks in §1.1.
- Changes:
  - Add `AgentObservation` (§1.1, new file Models/AgentObservation.swift) and `AttentionMoment` (only the enum from §1.3) here. The reducer
    needs both. A3 switches the producers over, and A4 adds the policy.
  - Add `SessionLifecycle` and `SessionReducer` from §1.2. Move SessionData's mutators into `SessionLifecycle` with an explicit `now`.
    SessionData keeps forwarding read properties, so no view changes.
  - Route every writer in the §1.2 table through `SessionStore.apply`.
  - `SessionStore.process(HookEvent)` becomes a thin `apply(event.observation)` until A3.
  - The runner preserves today's attention exactly. It executes `.attention` effects from the hook path only and drops them on the transcript
    path, which matches today's "Codex approvals get ears only". It plays the permission-request sound by looking at the observation kind.
    A4 removes both special cases.
  - `LazyNotchState` stays: `session.state` is read by three view files. It is deleted after D (see §5).
- Files: Models/{SessionData,SessionLifecycle (new),AgentObservation (new)}.swift, Services/{SessionReducer (new),SessionStore,SessionStore+Approvals,LazyNotchStateMachine,DebugEarHooks,AttentionPolicy (new: the moment enum only)}.swift and their tests.
- Tests to add:
  - `SessionReducerTests`. It is pure, with no store, no singletons and no sleeps. One test per row of the transition table:
    - prompt, including the slash-command case
    - AskUserQuestion via PreToolUse
    - permission request, pinning the turn-ending quirk
    - a tool finishing, successful or failed
    - stop: helpers pruned, `refreshDiff` only when the task was not idle
    - `helperActive` leaves `isProcessing` alone
    - `.abandonInteraction` when a card is replaced, cleared or ended
    - `.idleTimeout` is ignored while waiting
    - the compaction hold
    - `.transcriptSynced` revive, interrupt and 2 s guard
    - `.answered` delivered and undelivered
    - `.interactionExpired` keeps `.waiting`
  - Keep: all SessionStoreTests and LazyNotchStateMachineTests, which now pass through `apply`.
  - The sleep tests stop using the `SessionData.sleepDelay` static. They feed `.idleTimeout`, plus one runner test for timer → observation
    with an injected delay.
  - The 24 test fixtures that call mutators directly (MascotTests, IntentTextTests, SessionDataTests and others) build
    `SessionData(…, lifecycle:)` instead.
- Risk: medium-high. This is the largest diff, but each row is pinned by an existing or new test.
- Observation: `@Observable` now tracks `lifecycle` as one property. Every event already rewrote `lastActivity`, `isProcessing` and `task`,
  so readers were already invalidated per event and invalidation stays about the same. If Instruments shows a regression, assign only when
  the value changes (`if lifecycle != next`, which needs manual `Equatable` on `PendingQuestion`). Don't add that up front.

**A3. AgentObservation replaces HookEvent end to end** (M, Sonnet, parallel with D)
- Changes:
  - `AgentProviderAdapter.normalize` returns `AgentObservation?`.
  - `IntegrationCoordinator` streams observations.
  - `SetupState`'s `onEventArrived` becomes `onObservation`.
  - `ConversationParser` emits `AgentObservation.Kind`.
  - Delete `HookEvent`, `HookEvent.syntheticEnd` and `applyParsedSessionEvents`.
  - Claude's pasted-content stripping and the anonymous helper id move into normalisation. The `agentId` rule (any event but
    start, stop, permission or end becomes `.helperActive`) moves into the Claude adapter.
  - Give `AgentHookEnvelope` a memberwise init. The test helpers (`makeEvent` in SessionStoreTests and others) then build an envelope and run
    it through the real adapter, so most call sites don't change and the tests exercise the production path.
- Files: Models/HookEvent.swift (shrinks to the envelope), Models/AgentObservation.swift, Services/{IntegrationCoordinator,*ProviderAdapter,ConversationParser,SetupState,SessionStore,LazyNotchStateMachine}.swift, tests.
- Tests: update AgentProviderAdapterTests to assert observations; SetupHookTest still sees its event.
- Risk: medium; mechanical.

**A5. Hook scripts stop sending `status`; one wait timeout** (S, Haiku, after A1, parallel with D)
- Changes:
  - Delete the three `status_map`s and the `status` key from Resources/lazynotch-*-hook.sh, and remove `status` from `AgentHookEnvelope.CodingKeys`.
  - Set `HookInteractionRequest.responseWaitTimeout` from 300 to 285, below the script's 290 s read (F2). The app then expires the card before
    the hook gives up, which closes the 10 s window where an answer goes to a closed socket.
- Installed scripts refresh at launch (`HookFile.writeScriptIfNeeded`), and A1 already stopped reading `status`, so the order is safe both ways.
- Files: Resources/lazynotch-hook.sh, lazynotch-codex-hook.sh, lazynotch-devin-hook.sh, Models/HookEvent.swift (the envelope's CodingKeys),
  Services/HookInteraction.swift, lazynotch/Tests/HookScriptImportIsolationTests.swift. The HookEvent.swift and HookInteraction.swift edits
  overlap A1/A3 and B1, so land A5 between steps, not alongside them.
- Tests:
  - HookScriptImportIsolationTests: script output has no `status`.
  - A test that pins `responseWaitTimeout` below the script's `settimeout(...)` by reading the bundled script text.
- Risk: low.

**A4. AttentionPolicy; ears and reminder fed by the store** (M, Sonnet, after D. It touches `NotchContentView` (2 lines) and `Views/EdgeGlow/*`.)
- Goal: one owner of whether to interrupt the user.
- Changes:
  - Add §1.3.
  - `EdgeGlowController.trigger` loses its decision gates and becomes `fire(_:session:)`, keeping only the rate limiter, pane check and
    display asleep.
  - `EarReadoutController` gains `offer(_:session:)` and `resolveNeedsYou(id)`. Delete `ingest`, `previous` and `EarTransitions`.
    `drawsAsLabels` reads the store's waiting sessions.
  - `WaitReminder.sync` is called by the runner after every apply, with store sessions instead of `EarSessionSnapshot`s.
  - `WaitReminder.fire` and `QuietFocus`'s release emit moments.
  - Delete `AttentionAnnouncer.shouldNotifyWaiting`.
  - Delete `NotchContentView.swift:620-621` (`earReadouts.ingest`) and `earSnapshots` if nothing else reads it. That line is in D's file,
    hence after D.
- Files: Services/{AttentionPolicy,LazyNotchStateMachine,EarReadout,WaitReminder,QuietFocus,AttentionAnnouncer,SoundService}.swift,
  Views/EdgeGlow/{EdgeGlowController,EdgeGlowSettings}.swift, NotchContentView.swift (2 lines), lazynotch/Tests/{AttentionPolicy (new),
  EarReadout,EdgeGlow*,WaitReminder*,QuietFocus*}Tests.swift.
- Behaviour changes. Each follows Product Principle 1 (a blocked agent is never hidden). Veto any in review.
  1. A Codex approval found in a transcript gets the full needs-you set (sound, glow, announcement, ear) instead of ears only.
  2. AskUserQuestion sent via PreToolUse plays the needs-you sound. Today the sound branch for it is unreachable.
  3. Interrupting your own agent (`[Request interrupted by user`) shows no "done" ear. Today that comes from the view diff by accident.
  4. VoiceOver hears needs-you once, from AttentionAnnouncer with grouping. Ear announcements stay for done, failed and reminder.
- Preserved: the chime on every Stop, even when the task was already idle (`wasBusy: false` keeps sound only). Restore and `.idleTimeout`
  produce no moment.
- Tests to add:
  - `AttentionPolicyTests`: every moment against every gate in §1.3, pure.
  - Store-level tests: a Codex transcript approval produces a needs-you decision; an interrupt produces none; a restored session produces
    none; a reminder respects Focus.
  - Keep: the EarQueue tests unchanged.
  - Delete: the EarTransitions tests.
- Risk: medium. Users will notice changes 1 and 2.

**C1. One pure claim function for agent dedup** (S, Sonnet, parallel with D)
- Changes:
  - Move the dedup rules into `Services/AgentRoster.swift` as `static func claim(...)`. Today they are split between
    `ProcessDiscoveryService.performScan`/`unclaimed` and `FlockRoster.makeFlockMembers`/`herdrFlockMembers`. The rules:
    - hooked pid or hooked ancestor within 6 levels
    - hooked Herdr pane
    - Herdr cwd+kind
    - Herdr session id
    - one-to-one cwd/provider claim for sessions with no pid
  - Discovery calls it with the same snapshot inputs as today. No behaviour change, no view change.
- Rules that stay inside discovery: excluded Claude accounts, which is privacy, because an excluded account's process is never read, and
  wrapper processes whose parent is the same agent.
- Files: Services/{AgentRoster (new),ProcessDiscoveryService}.swift, lazynotch/Tests/AgentRosterTests.swift (new). Signature in §1.5.
- Tests: `AgentRosterTests`, one per rule. Keep the ProcessDiscovery tests.
- Risk: low.

**C2. Session persistence and restore** (M, Sonnet, after A2, parallel with D)
- Changes:
  - Add `Services/SessionPersistence.swift` (format in §4).
  - The store schedules a debounced (1 s) save whenever the set of persisted records changes: a session was created, removed, or its runtime
    fields changed. AppDelegate's `applicationWillTerminate` flushes synchronously.
  - On launch, before `IntegrationCoordinator.start`, AppDelegate loads the file. Each kept record is applied as `.restored(record)`.
- Restore produces:
  - lifecycle: `task = .sleeping` if it was sleeping, else `.idle`; `isProcessing = false`; no pending questions; `lastActivity` as saved.
  - effects:
    - `markTranscriptPosition` then `watchTranscript`, if interactive. The mark comes first so the first sync doesn't replay history.
    - `refreshGitBranch`, `backfillPrompt` (Claude), `refreshSessionName` (Claude, by pid), `refreshThreadMetadata` (Codex).
    - `resolveHostBundle` if it wasn't saved.
    - `armSleepTimer`.
  - No `.attention`.
  - The runner then re-arms the pid and Codex monitors and the retirement timer. Today only `handleEvent` starts those.
- Tests:
  - round-trip
  - keep, drop and version rules (§4)
  - a reused pid is dropped
  - restore emits no attention and marks before it watches
  - a corrupt file is ignored
  - debounce writes once
  - the terminate flush
- Files: Services/{SessionPersistence (new),SessionStore,SessionReducer,LazyNotchStateMachine}.swift, Models/SessionLifecycle.swift,
  AppDelegate.swift, lazynotch/Tests/SessionPersistenceTests.swift (new).
- Follow-up after D, one string: the privacy ledger (`Views/PrivacySettingsView.swift:306`) lists what lives in `Application Support/lazyNotch/`.
  Add "running sessions (ids, folders, transcript paths)". The file holds no prompt text, but cwds and paths are disclosure-worthy.
- Restore rule for a pid with no recorded start time: treat the record as having no pid (age-bounded, §4), and don't use the pid for the
  reuse check. That matches today's fail-open read.
- Risk: medium. A wrong keep rule shows ghosts. The pid start-time check from fbdc638 is the guard.

**C3. Discovery sees Orca-hosted `claude`** (S, Haiku, after C1, parallel with D)
- Decision: do it, gated narrowly. The check against live `ps` output: Orca runs
  `orca-provider-exec … -- /Users/…/.local/bin/claude --output-format stream-json --input-format stream-json --permission-prompt-tool=stdio --resume=<id> …`
  with tty `??`.
  - With Claude hooks on, the hook walks parents to argv0 `claude`. It reports a pid, and it reports `interactive = true` because there is
    no `-p`. Orca chats are therefore ordinary hooked sessions, and C2 is what fixes "vanishes on relaunch".
  - Discovery adds only two cases: chats that started while Notchfly was down and have been silent since, and users with Claude hooks off.
- Change: accept a candidate whose tty is `??` only when its parent's comm is in `ttylessAgentHosts = ["orca-provider-exec"]`.
  The `tty != "??"` filter otherwise stays. It is what keeps headless and SDK `claude` processes out.
- Tests:
  - `performScan` with a fixture where tty-less `claude` sits under `orca-provider-exec`: accepted.
  - The same fixture under `node` or `launchd`: rejected.
  - Hooked pid dedup still applies.
- Files: Services/ProcessDiscoveryService.swift, lazynotch/Tests/ProcessDiscovery*Tests.swift.
- Out of scope, worth a look: Orca passes `--permission-prompt-tool=stdio`, but the hook reports `interactive = true`. A PermissionRequest
  from an Orca chat may therefore make the hook wait for Notchfly while Orca shows its own prompt.

**B1. ProviderIntegration absorbs the Services/Models provider checks** (M, Sonnet, after A3, parallel with D)
- Changes: rename `AgentProviderAdapter` → `ProviderIntegration` and extend it and `ProviderCapabilities` (§1.4). Don't add a parallel type.
  - `AgentProvider.integration` is the one switch. `IntegrationCoordinator` keeps its injectable `adapters:` list for tests.
  - Collapse `claudeProcessId`/`codexProcessId`/`devinProcessId` and the `updateXRuntime` trio into `runtime.processId`.
    `hostProcessId`'s switch goes.
  - `isCodexProcessMonitored`/`monitoredProcessId` → `integration.monitoredProcessId(_:)`.
  - The reducer takes `capabilities` instead of `provider`.
  - Move these provider checks behind integration members:
    - Codex permission mode → `permissionModeFromTranscript`
    - Claude backfill, session name and account note → `backfillsPrompt`, `namesSessionsByProcess`, `accounts`
    - Codex thread metadata → `threadMetadata`
    - Devin refresh on stop and Claude resume triggers → `UsageTrigger` handled by the integration
    - Codex SessionStart transcript mark → `marksTranscriptOnSessionStart`
    - the `ConversationParser` switch → `transcriptFormat`
    - TerminalJumpService's Codex desktop URL → `appURL`
    - `HookInteraction` Claude-only waits → `permissionPrompts`
    - SpinnerVerbs' provider verb → `spinnerVerb`
- Files: Models/{AgentProvider,SessionData,SessionLifecycle,SpinnerVerbs}.swift, Services/{IntegrationCoordinator,*ProviderAdapter→*Integration,SessionReducer,SessionStore,SessionStore+Approvals,LazyNotchStateMachine,TerminalJumpService,HookInteraction,ConversationParser}.swift.
- Tests:
  - Per integration: normalize, `monitoredProcessId`, `appURL`, capabilities.
  - Keep AgentProviderAdapterTests, renamed.
  - Report the `provider ==` count before and after in the PR (68 → about 35; the rest are view-side or deliberate, see §5.1).
- Risk: medium. Codex liveness rules move, and the existing CodexThread and liveness tests pin them.

**C4. The store owns the merge; typed `AgentID`; views render only** (M, Sonnet, after C1 and D)
- Changes:
  - `FlockMemberID` → `Models/AgentID.swift`, with the case `session(ProviderSessionKey)` instead of a String.
  - Discovery publishes every agent it finds, including hooked ones, plus `ancestors: [pid_t]` (6 levels) and the transcript session id.
    `scanOnce` stops reading SessionStore and HerdrService.
  - `SessionStore.agents: [AgentEntry]` calls `AgentRoster.claim` live at read time. A hook that arrives for a discovered process removes the
    hookless creature at once instead of up to 10 s later. This is the one visible change, and it is an improvement.
  - Sessions with a pid claim by pid and ancestors. Sessions with no pid claim by cwd. The "pid not in the ps table" clause goes, because
    the liveness monitor ends a dead-pid session within 4 s.
  - FlockRoster, ScreenHandoff, ExpandedPanelView and HooklessAgentDetailView consume `AgentEntry` and switch on `AgentID`. The
    `"herdr:"`/`"proc:"` prefix parsing is deleted.
  - `PrivacySettingsView.swift:130` shows `ProcessDiscoveryService.shared.agents.count` ("N found"). Once discovery publishes hooked agents
    too, point it at the hookless entries of `SessionStore.agents`, so the number on screen doesn't change.
- Files: Models/AgentID.swift (new), Services/{AgentRoster,ProcessDiscoveryService,SessionStore}.swift, Views/Fleet/FlockRoster.swift,
  Views/{ExpandedPanelView,HooklessAgentDetailView,PrivacySettingsView}.swift, Clips/ScreenHandoff.swift, and their tests.
- Tests:
  - Move the roster tests to the store.
  - Live dedup: a hook removes the process creature without a scan.
  - Keep the FlockOrder and ScreenHandoff tests.
- Risk: medium. Ordering and numbering of creatures. `FlockMember` keeps its shape, so D's views don't change.

**B2. Antigravity becomes a provider; fold the duplicate enums** (M, Sonnet, after B1 and D)
- Changes:
  - Add `AgentProvider.antigravity`, raw value `"antigravity"`, and `AntigravityIntegration` with no hooks: usage, cost from statusline
    samples, display name, accent.
  - Add `AgentProvider.hooked`, filtered by `capabilities.hooks`.
  - Audit every `allCases` consumer: IntegrationCoordinator (3 loops), `HerdrService.hookedKinds`, SetupView (2), PanelSettingsView,
    FleetEmptyState. All of them switch to `.hooked`. `ProviderSessionKey(stableId:)` and `lastUsedAgentProvider` decode `"antigravity"`
    harmlessly. An envelope claiming `antigravity` finds no hook normaliser and is dropped.
  - `CostProvider` → `AgentProvider`. The raw values are identical, so the cost caches and ledgers decode unchanged.
  - `UsageWindow.Source` → `AgentProvider`.
  - `MascotSlot.init(_:)` gains the `.antigravity` arm. `MascotSlot` and `ChartSeries` stay (see §5.1).
  - The new case breaks every exhaustive `switch` on `AgentProvider` that B1 or B3 hasn't removed. B2 adds the arm. B3 deletes most of
    these switches later.
    | Switch | Arm |
    |---|---|
    | `NotchContentView+CollapsedRing.swift:20` (`collapsedRingUsage`) | `.antigravity: nil` |
    | `NotchContentView+CollapsedRing.swift:76` (`collapsedRingContent`) | `.antigravity: nil` |
    | `PanelUsageFooter.swift:38` (`hasUnlimitedUsage`) | `false` |
    | `PanelUsageFooter.swift:96` (`connectHandler`) | `nil` |
    | `SharedUsageBarState.swift:278` (`sharedUsageBarIsEnabled`) | `AntigravityUsageStore.shared.isShown` |
    | `UsageDetailView.swift:803` (`costReport`) | `storeReport(antigravity store)`, matching how the cost page reads it today |
    | `SetupHookTest.swift:23` (`scriptURL`) | `nil`; unreachable, since only `.hooked` providers are tested |
    | `MascotCatalog.swift:44` | `.antigravity` |
    | `CostHistoryStore.makeScan` | already has the arm, since `CostProvider` had the case |
    `SessionData.hostProcessId`, `SpinnerVerbs` and the `ConversationParser` switches are gone by B1.
- Files: Models/{AgentProvider,CostUsageModels,AgentHours,UsageWindow}.swift, Services/{IntegrationCoordinator,HerdrService,HookHealthService,AntigravityIntegration (new)}.swift,
  Services/Cost/*, Mascots/MascotCatalog.swift (one arm), NotchContentView+CollapsedRing.swift, Views/{PanelUsageFooter,SharedUsageBarState,
  UsageDetailView,SetupView,PanelSettingsView,Settings/SetupHookTest,Fleet/FleetEmptyState,Cost/CostDashboardView}.swift, and tests.
- Tests:
  - `.hooked` excludes Antigravity.
  - `HerdrService.hookedKinds` is unchanged.
  - A cost cache written before the change decodes after it.
  - The settings rows are unchanged.
- Risk: low-medium. Persisted keys are the trap, and the tests pin them.

**B3. One usage surface per provider** (M-L, Sonnet, after B2)
- Changes:
  - Add `@MainActor protocol ProviderUsage` (§1.4) on ClaudeUsageServices (all accounts), CodexUsageService, DevinUsageService and
    AntigravityUsageStore.
  - `UsageWindow.all` → `AgentProvider.allCases.flatMap { $0.integration.usage?.windows ?? [] }`.
  - Delete the provider switches in `CollapsedRing` (`collapsedRingUsage`/`Percentage`/`Content`), `sharedUsageBarIsEnabled` and
    PanelUsageFooter. They become `headline`, `isUnlimited` and `isEnabled`.
  - `LiveQuotaProvider` → `integration.liveQuotaDisclosure`.
- Tests:
  - Fixture parity: the old `UsageWindow.all` and ring outputs against the new ones, for each provider state.
  - Keep the usage view tests.
- Files: Services/{ProviderIntegration,ClaudeUsageServices,CodexUsageService,DevinUsageService,Antigravity/AntigravityUsageStore}.swift,
  Models/UsageWindow.swift, NotchContentView+CollapsedRing.swift, Views/{PanelUsageFooter,SharedUsageBarState,UsageDetailView,PrivacySettingsView}.swift, tests.
- Risk: medium. Usage UI has many states, and parity tests guard it. No visible change.

### 3.3 Coordination with D

What D can rely on, and what D should leave alone:

- **SessionData read API is stable** through A1-A3, B1 and C2: the same property names (`task`, `isProcessing`, `waitingSince`,
  `pendingQuestions`, `recentEvents`, `runningHelpers`, …). In new code, D should read `session.task` rather than `session.state.task`,
  because `LazyNotchState` is deleted after D.
- **Ears:** A4 deletes the `earReadouts.ingest(earSnapshots)` feed (`NotchContentView.swift:620-621`). D should keep it in one place and
  should not thread `earSnapshots` into new subviews.
- **Flock:** C4 changes only where `FlockRoster.makeFlockMembers` gets its inputs (`SessionStore.agents`). D should keep `FlockMember`'s
  shape, and the merge logic in `Views/Fleet/FlockRoster.swift` should not be split across new files.
- **Usage:** B3 replaces the per-provider switches with `integration.usage`. When D splits the collapsed ring and the usage footer, each
  provider switch should stay in one helper, so B3 can replace it in place.
- **Out of D's scope:** `Views/EdgeGlow/*` (A4) and `Models/UsageWindow.swift` (B3).

---

## 4. Persistence format

File: `~/Library/Application Support/lazyNotch/sessions.json`, next to the socket. The Uninstaller already deletes that directory.
The file is written atomically (`Data.write(options: .atomic)`) with mode 0600.

```json
{
  "version": 1,
  "savedAt": "2026-12-12T09:41:00Z",
  "sessions": [
    {
      "provider": "claude",
      "sessionId": "1d067ada-6b18-4284-9689-0bd88389ef7a",
      "cwd": "/Users/me/proj",
      "startedAt": "2026-12-12T08:00:00Z",
      "lastActivity": "2026-12-12T09:40:12Z",
      "interactive": true,
      "sleeping": false,
      "transcriptPath": "/Users/me/.claude/projects/-Users-me-proj/1d067ada-….jsonl",
      "processId": 85790,
      "processStartedAt": 1765526400.123,
      "codexOrigin": null,
      "hostBundleId": "com.googlecode.iterm2",
      "herdrPaneId": null,
      "terminal": { "TERM_PROGRAM": "iTerm.app", "ITERM_SESSION_ID": "w0t1p0:…" },
      "claudeConfigDir": "/Users/me/.claude-work",
      "permissionMode": "default"
    }
  ]
}
```

- **What is saved:** identity and runtime only. Pending questions are left out: `AnyCodable` can only decode, and the request ids die with
  the app, so a restored card could never be answered. Prompt text is left out: `backfillPrompt` recovers Claude's prompt and Codex thread
  metadata recovers Codex's title, and leaving it out keeps the file free of user content. Also left out: feed events, the git branch
  (re-read), and names (re-resolved).
- **Swift type:** `struct PersistedSession: Codable, Equatable`. Only `provider`, `sessionId`, `cwd` and `startedAt` are required; every
  other field is optional.
- **Keep rules on load:**
  - A record with `processId` and `processStartedAt` is kept only if the pid is alive and `proc_pidinfo` gives the same start time within
    1 s. That is the same check as fbdc638.
  - A record with no pid (a Codex desktop thread, Devin before its first pid event) is kept only if `lastActivity` is younger than the
    sleep-retirement age: 5 h by default, capped at 24 h when the setting is "Never". After that, Codex thread metadata ends deleted or
    archived threads as usual.
  - Records for a Claude account the user excluded are dropped (`ClaudeAccountStore.excludedKeys`).
- **Writes:** 1 s debounce after any change to the record set, plus a synchronous flush in `applicationWillTerminate`. A crash loses at most
  1 s.
- **Versioning:**
  - The reader decodes `{ "version": Int }` first.
  - Missing, corrupt or `version > 1`: ignore the file and log. The next save overwrites it. The file is a cache, so a downgrade costing the
    session list is acceptable.
  - `version < current`: chain `migrate(vN) -> vN+1` functions.
  - Additive optional fields do not bump the version. Bump only when a field's meaning changes.
- **Migration from today:** none. There is no file before C2. The first launch with C2 starts empty as today, and later relaunches restore.

---

## 5. What gets deleted

| What | Step |
|---|---|
| The three Python `status_map`s, the `status` wire key, `HookEvent.status`, `ParsedSessionEvent.status`, `"waiting_for_input"`/`"running_tool"`/`"error"` literals, `SessionStore.isProcessingStatus` | A1, A5 |
| The unreachable sound branches (`.preToolUse if isDone`, `default:`) and `case .sessionStarted: if isProcessing` | A1 |
| `HookEvent`, `HookEvent.syntheticEnd`, `applyParsedSessionEvents` (fake events), `onEventArrived(HookEvent)` | A3 |
| SessionData's public mutators (`updateTask`, `updateProcessingState`, `record*`, `setPendingQuestions`, `clear*`, helper inserts), its `sleepTimer` Task, `static var sleepDelay` | A2 |
| `SessionStore.process`'s body, `armedPullRequestInvalidations`, `promptBackfillAttempted`, `handleEvent`'s per-event switch, `reconcileFileSyncResult`'s direct writes | A2 |
| The attention gates in `EdgeGlowController.trigger`, `EarTransitions`, `EarReadoutController.ingest`/`previous`, `AttentionAnnouncer.shouldNotifyWaiting`, the view-driven `WaitReminder.sync` | A4 |
| The 300 s / 290 s timeout mismatch | A5 |
| `FlockMemberID` and its string-prefix parsing; ProcessDiscoveryService's reads of SessionStore and HerdrService; `HookedCwdProvider`, `HerdrCwdKind`, `unclaimed` (moved into AgentRoster) | C1, C4 |
| The `AgentProviderAdapter` name; `claudeProcessId`/`codexProcessId`/`devinProcessId` and `updateClaude/Codex/DevinRuntime`; `hostProcessId`'s switch; `isCodexProcessMonitored`; `SpinnerVerbs.providerVerb`'s switch | B1 |
| `CostProvider`, `UsageWindow.Source`, `HerdrService.hookedKinds` derived from `allCases` | B2 |
| `LiveQuotaProvider`; the per-provider switches in CollapsedRing, SharedUsageBarState and PanelUsageFooter; `UsageWindow.all`'s per-provider blocks | B3 |
| The `LazyNotchState` wrapper (three view files read `session.state`). Done right after D, as part of C4 or B2, whichever lands first. | after D |

### 5.1 The 68 provider checks and six provider-like types

| Where | Sites (`==` checks, plus switch arms where noted) | Disposition |
|---|---|---|
| Models/SessionData.swift | 19 | **Absorbed** (A2, B1): runtime fields collapse; the Codex/Claude guards become capabilities or normalisation |
| Services/SessionStore.swift | 9 | 4 **absorbed** (B1). 5 are provider filters in queries (`latestSession(for:)`, `leadSession`): **kept**, they are data, not behaviour |
| Services/LazyNotchStateMachine.swift, ConversationParser, HookInteraction, TerminalJumpService, SessionStore+Approvals | 13 | **Absorbed** (B1) |
| Services/HookHealthService.swift | 5 | Loops → `.hooked` (B2). The Claude account-key lookups are **kept** (accounts are Claude's) |
| Services/Guardrails, CostLedger, Codex/DevinUsageService (rawValue keys) | 6 | **Kept**: persisted key strings |
| Views: SharedUsageBarState 10, UsageDetailView 16, PanelUsageFooter 10, PanelSettingsView 6, CollapsedRing 6, NotchContentView 7, SetupView 2, others 8 | 65 incl. switches | **After D**: B3 for usage switches, B2 for `allCases`. Feature checks that are genuinely Claude-only (Dispatch, account badges) are **kept** or read a capability flag |
| Theme/ChartPalette `ChartSeries` 19, Mascots/MascotCatalog `MascotSlot` 17, UI/TerminalColors 3 | 39 | **Kept deliberately**: theme colours are frozen and mascots stay isolated. `MascotSlot.init(AgentProvider)` gains one arm in B2 |
| Models/NotchSlotContent | 6 | **Kept**: it is a persisted user setting (`claude`/`codex`/`devin` slot choices) |

The provider-like types:
- `AgentProvider`: kept and extended.
- `CostProvider`: folded in B2.
- `UsageWindow.Source`: folded in B2.
- `LiveQuotaProvider`: folded in B3.
- `ChartSeries`: kept (colours).
- `MascotSlot`: kept (isolation).

---

## 6. Open questions for the owner

1. **Auto-open on attention.** No code opens the panel when an agent needs you; the only automatic opens are first-run setup and DEBUG
   flags. The policy has no such output. Do you want one? Default: no.
2. **A4's four attention changes** (§3.2: Codex transcript approvals get the full alert, AskUserQuestion chimes, no "done" after your own
   interrupt, a single VoiceOver announcement). Default: ship all four. Veto any one and that row stays as today.
3. **A session that was waiting when Notchfly quit.** Its card cannot be answered after relaunch, because the hook's socket died. The agent
   is still blocked in its terminal unless you answered there. Default: restore it as idle, and the next hook event corrects it. The
   alternative is to restore it as `.waiting` without a card. Restore raises no alert, but the session would read "needs you" until its
   next event, even if you already answered in the terminal.
