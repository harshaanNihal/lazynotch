# B4. Keyboard triage and accessibility cues

Tier: Gemini 4 Hydrogen medium. Worktree `.claude/worktrees/gem-b4`, branch `gem/b4`.

## Why
Managing several agents should not need the trackpad, and "an agent needs you" must reach users who can't see a colour change or don't watch the notch.

## Behaviour
### Keyboard (only while the expanded panel is key and no text field is first responder; check the pattern in `NotchPanelManager.isTextEditingActive` and `NotchPanel.performKeyEquivalent`, which Rewrite already uses for Cmd+1…9)
- `↑` / `↓`: move the selection between sessions in the Fleet view (same effect as clicking a creature, without jumping to the terminal).
- `⌘⏎`: answer the selected session's pending permission request with the first "allow once" option (the same action as its Yes button). `⌘⌫`: deny it. If there is no pending request, do nothing.
- `⌘J`: jump to the selected session's terminal/pane (`TerminalJumpService.shared.jump(to:)`).
- `⌘R`: focus the reply box (`AgentReplyField`) if visible.
- Show these shortcuts as small hints next to the permission buttons (e.g. "⌘⏎", "⌘⌫") in `TerminalColors.secondaryText`.
- Settings → General: add a row for the existing global "Next agent waiting" shortcut (`GlobalShortcutService.Hotkey.nextBlocked`, currently fixed to ⌥⌘J via `GlobalShortcut.defaultNextBlocked`). Make it configurable like the Rewrite shortcut: add `AppSettings.nextBlockedShortcutKey` and a getter/setter mirroring `askShortcut`, use it in `Hotkey.shortcut`, and add a `ShortcutRecorderView` row titled "Next agent waiting".

### Accessibility cues
- VoiceOver: when a session enters the waiting state (task `.waiting`), post `NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [.announcement: "<agent title> needs approval: <tool summary>", .priority: NSAccessibilityPriorityLevel.high.rawValue])`. Rate-limit to one announcement per session per 10 s, and group: if 3+ sessions start waiting within 2 s, announce "3 agents need you" once. Put the logic in a small `AttentionAnnouncer` with a pure, unit-tested `announcements(events:)` function.
- Shapes, not only colour: in `GlowPet` (`Views/GlowPetView.swift`), each mood already differs by eyes and badge; add `accessibilityLabel` values per mood if missing and make sure `.needsYou` keeps its badge even when reduce-motion is on.
- "Flash the screen edge" option (Settings → Appearance, default off): when a session starts needing the user and sound is muted, briefly flash a 3 pt amber line along the top edge of the screen under the menu bar for 0.6 s (a borderless, click-through `NSPanel` at the top edge; respect `accessibilityReduceMotion` by showing a steady 1.5 s line without animation).

## Owned files
`NotchPanel.swift`, new `Services/AttentionAnnouncer.swift`, new `Views/EdgeFlash.swift`, `GlobalShortcutService.swift`, `Core/GlobalShortcut.swift`, `AppSettings.swift` (shortcut + flash keys), `SettingsGeneralView.swift` (one row), `SettingsAppearanceView.swift` (one row), `GlowPetView.swift` (`GlowPet` accessibility only), `UI/QuestionPromptView.swift` (shortcut hints and the action hooks for ⌘⏎/⌘⌫), minimal insertion where sessions transition to waiting (the `.permissionRequest` case in `LazyNotchStateMachine.handleEvent`) to notify the announcer and flash.

## Acceptance
- `AttentionAnnouncerTests`: rate limit per session; grouping of 3+ within 2 s; no announcement for sessions already waiting.
- `GlobalShortcutServiceTests` (existing) still pass; add a test that `nextBlocked` uses the stored shortcut.
- Arrow keys and ⌘ shortcuts are ignored while a text field is focused (unit-test the guard function).
- Build passes; full suite no new failures.

## Planner corrections (binding: these override anything above that conflicts)
1. **Never steal keys while collapsed.** The panel is made key on every expand and is not resigned on collapse. Every shortcut handler must require `NotchPanelManager.shared.isExpanded` AND the panel is key AND no text view is first responder.
2. **Never approve what isn't on screen.** ⌘⏎/⌘⌫ act only through the mounted `QuestionPromptView` for a permission request it is currently displaying (post a notification the view listens to, or a focused-value action). Match the button by `PermissionRequestDecision.allowOnceLabel` / `denyLabel`; never pick an option of an AskUserQuestion; ignore ⌘⏎ when the displayed request's risk (A3's `PermissionRisk`) is `.danger`.
3. ↑/↓ selection state lives in `NotchContentView` (`@State`); add an `.onReceive` there for a new notification your `NotchPanel` handler posts. Add `NotchContentView.swift` to owned files (that one `.onReceive` only). `AgentReplyField` is in `Services/HerdrService.swift`: add a focus hook there for ⌘R (owned for that only).
4. **Announcer insertion point.** `.waiting` is also set by an AskUserQuestion PreToolUse. Capture "was waiting" before `sessionStore.process(...)` in `LazyNotchStateMachine.handleEvent` (~line 94) and compare after; one insertion around that call, not in the `.permissionRequest` case.
5. Drop the `GlowPet` item (already done) and `GlowPetView.swift` from owned files. Show shortcut hints with SF Symbols (`command`, `return`, `delete.left`), not the ⌘⏎ glyphs as text.
6. Put your `AppSettings` keys immediately after `askShortcutKey`.
