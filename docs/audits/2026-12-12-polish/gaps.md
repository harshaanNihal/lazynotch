# Product-completeness gaps: Notchfly 0.17.2 (planner @ 3e5c858)

Read-only audit. Paths are relative to `lazynotch/lazynotch/`. Ranked by how likely a general user hits each gap and how bad it is. Known items from the brief are left out.

**Labels**
- **safe**: new copy in an existing slot, or a fix that changes nothing visible.
- **decision**: a new control, row or surface, or a changed behaviour or default.

## Ranked gaps (safe)

**1. Fleet says "start an agent" when the hooks are broken.**
- **Where:** `Views/Fleet/FleetEmptyState.swift:43-45, 83-93`
- **Problem:** the check only asks whether the hook entry is in the config. A missing script or a broken python3 still gets "Start one in a terminal and it shows up here".
- **User sees:** they start an agent and nothing ever appears, and the only screen they're looking at doesn't say why.
- **Fix:**
  - When `HookHealthService.hasBrokenProvider` is true, show its reason in the subtitle slot.
  - Show the existing "Set up hooks" action and deep-link it to Settings › Providers. Today `ExpandedPanelView.swift:578` opens the Settings root.
- **Size:** S

**2. The python3 check never runs again, and Reconnect can't fix it.**
- **Where:** `Services/HookHealthService.swift:69` (probes only while `pythonOK == nil`), `:200`, `:115`, `Views/HookHealthRow.swift:30-31`
- **User sees:** after installing the Command Line Tools, every provider stays "broken" until the app is relaunched. The row offers Reconnect, which only reinstalls hooks.
- **Fix:** probe again in `refresh()` while `pythonOK == false` and inside `reconnect`. Hide Reconnect for this reason.
- **Size:** S

**3. Day › Notes throws away everything typed when the notes file can't be read.**
- **Where:** `Planner/PlannerNotes.swift:31, 45, 95`. `notesUnreadable` is private and nothing in the UI reads it.
- **User sees:** an empty note they can type into. Nothing they type is ever saved.
- **Fix:** expose the flag. Show a red hint in the notes footer saying the file couldn't be read and isn't being saved, with the path.
- **Size:** S

**4. Codex and Devin usage can't show an error.**
- **Where:**
  - `Views/SharedUsageBarState.swift:124-142` hard-codes `isLoading: false, error: nil, recoveryAction: .none`.
  - The usage detail page has no reference to `error`, `statusMessage` or `recovery` at all (`Views/UsageDetailView.swift`). Its only failure word is "stale data" (`:589`).
- **User sees:** a signed-out Codex or a broken Devin shows bare figures or nothing, with no reason.
- **Fix:**
  - Give the Codex and Devin services an `error`/`statusMessage` and pass them through `quota(...)`.
  - On the detail page, put the error text in the existing "stale data" slot.
- **Note:** overlaps triage usage-7. The Devin part and the detail page are new.
- **Size:** M

**5. No "updated X ago" anywhere for usage or cost.**
- **Where:** `CostHistoryStore.swift:17, 204` (`lastScan` is never shown). Usage staleness is only a dimmed colour plus "stale data" (`UsageDetailView.swift:589`).
- **User sees:** old figures look current, and stale figures have no age.
- **Fix:**
  - Store `lastSuccessAt` per usage service and change "stale data" to "updated 14 min ago".
  - Show the `lastScan` age in the cost dashboard's existing caption line once it's older than about 10 minutes.
- **Size:** M

**6. Rewrite failures show the wrong message, or none.**
- **Where:**
  - `Ask/AskStore.swift:263-270`: a failed `> task` (Reminders denied, or the save failed) appears under "Claude couldn't finish this…" (`Ask/AskView.swift:501`), even though Claude wasn't involved.
  - `AskStore.swift:276-277`: `> open` ignores the result of `NSWorkspace.open`.
- **Fix:**
  - Show the headline only when Claude itself failed. Otherwise show only the command's own message.
  - Treat `open` returning false as a failure.
- **Size:** S

**7. Day task failures are silent.**
- **Where:**
  - `Planner/PlannerStore.swift:300-306`: a failed toggle snaps the checkbox back with only a log entry.
  - `:215-265`: `rollUnfinishedToTomorrow()` returns 0 both for "nothing to move" and for "access lost or save failed".
  - `PlannerTodayView.swift:284-294`: the button stays visible and does nothing.
- **Fix:** return a result enum and show a short note in the existing `addFailure` hint slot (`PlannerTodayView.swift:170`).
- **Size:** S

**8. Screens can be wrong about its own state.**
- **Where:**
  - `Clips/ClipsView.swift:187-191`: says "Take one with ⇧⌘4" even when the screenshot folder is blocked, isn't indexed by Spotlight, or is a custom folder Notchfly can't read.
  - `:469-475`: "Copied" appears without checking that the file still exists.
  - `Clips/ScreenHandoff.swift:36-39`: `give` returns true before the send runs, so "Sent to X" can be false.
- **Fix:**
  - Name the resolved folder in the empty state.
  - Check `fileExists` before copying.
  - Await `TerminalBackends.send` and use its Bool.
- **Size:** S

**9. Permission prompts and some new strings aren't localised.**
- **Where:**
  - There's no `InfoPlist.xcstrings`, so all four prompts (`../Info.plist`) appear in English for ja/ko/vi/zh users.
  - `NSDesktopFolderUsageDescription` still says "Clips".
  - There's no Documents or Downloads usage string, so a screenshot folder there gets a generic prompt.
  - About ten new UI strings are missing from `Localizable.xcstrings`, for example `Ask/AskView.swift:251, 501`, `Planner/PlannerTodayView.swift:180`, `Views/SetupView.swift:285, 353`, `Views/AgentReplyField.swift:50`, `Views/ThemesSettingsView.swift:164`, `Views/UsageDetailView.swift:462`, `Views/Cost/CostDashboardView.swift:71`, `Views/Fleet/SessionFeedView.swift:369`.
  - The "agents need you" Shortcuts reply is a plain `String` (`Intents/IntentText.swift:91-95`).
- **Fine:** every translatable live key in the catalog is translated in all five languages, and every shared component takes a `LocalizedStringKey`.
- **Fix:**
  - Add `InfoPlist.xcstrings`, rename "Clips" to "Screens", and add the two folder strings.
  - Build once, then translate the new keys.
  - Localise the `IntentText` replies.
  - The 11 stale keys are triage hygiene-1c.
- **Size:** S

**10. Music says "Nothing playing" when the real problem is a denied permission.**
- **Where:** `Services/TerminalBackends.swift:409-418` turns any AppleScript error, including -1743 (Automation denied), into nil. `AppleScriptBackend` then reports "stopped", and `Views/Music/MusicView.swift:297-320` shows "Nothing playing".
- **When it matters:** only when MediaRemote gives nothing, because MediaRemote is tried first (`NowPlayingService.swift:36`).
- **Fix:**
  - Return the error number and keep "needs permission" separate from "stopped".
  - Change the empty-state copy to name the missing permission. A settings button there is decision D7.
- **Size:** M

**11. A denied terminal permission is never explained.**
- **Where:** `Services/TerminalBackends.swift:422-430` quietly falls back to just activating the app.
- **User sees:** jumping to an agent stops selecting its tab, with no explanation.
- **Fix:** remember the -1743 error and show a `SettingsHint` under the Terminal tabs row with the Automation link.
- **Size:** S

**12. Possible crash when no display is attached.**
- **Where:** `NSScreen+Notch.swift:6` uses `?? main!`. It's reached from `ScreenSelector.swift:160, 167, 204` during display reconfiguration, such as clamshell mode or unplugging a display.
- **Fix:** return `NSScreen?`. The providers already take an optional.
- **Size:** S

**13. With two identical monitors, the saved screen can be the wrong one.**
- **Where:** `Core/ScreenSelector.swift:20-26`. When the IDs differ, the code still accepts a match on the display name.
- **Fix:** match by ID first, and fall back to the name only when no screen has the saved ID.
- **Size:** S

**14. A failed Dispatch can leave a worktree behind.**
- **Where:** `Views/DispatchStore.swift:233-245`. The worktree is created, the launch then fails, and nothing removes the worktree or mentions it.
- **Fix:** put the worktree's path in the error. Removing it automatically would be a behaviour change.
- **Size:** S

**15. Small discoverability and accessibility dead ends.**
- **Where:**
  - "Panel keys" (`Views/SettingsGeneralView.swift:263-279`) leaves out Day's ⌘1–3 (`Planner/PlannerView.swift:65`).
  - Outside Herdr, tmux and WezTerm, ⌘R does nothing and gives no feedback.
  - The ear readout (`Views/Ears/EarReadoutOverlay.swift:48`) can only be tapped, with no accessibility action.
  - Setup names Settings but never says how to reopen the panel.
- **Fix:**
  - Add the missing rows to Panel keys.
  - Announce "Reply works in Herdr, tmux and WezTerm" on ⌘R when there's no target.
  - Add `.accessibilityAction` to the ear readout.
  - Add one line of copy to setup's last step.
- **Size:** S

**16. Needs a live check: the app may never become active.**
- **Where:** the panel is `.nonactivatingPanel` (`NotchPanel.swift:12`), and only `ClipQuickLookController.swift:195` and `DispatchView.swift:109` call `NSApp.activate()`.
- **Why it matters:** five refresh paths listen for `didBecomeActive` and may rarely fire: `GlobalShortcutService.swift:141` (retry a failed hotkey), `FleetEmptyState`, `PanelSettingsView:106`, `ApprovalsSettingsView:53` and `SettingsGeneralView:137`.
- **Fix:** if confirmed, tie them to the panel opening. The views rebuild on every open, so the hotkey retry matters most.
- **Also needs a live check:**
  - Fullscreen detection timing during the space animation (`Services/DisplayPolicy.swift:69`).
  - Geometry after the menu bar auto-hides.
- **Size:** S

**Accessibility coverage:** Reduce Motion is handled across about 60 views, and Increase Contrast in `Theme/ThemeStore.swift:99-108`. Reduce Transparency and Differentiate Without Colour have no references. Text size is limited to the panel scales. I did not test VoiceOver live.

**Not covered:** whether each Settings toggle has a reader outside Settings. All 69 keys are referenced beyond their declaration, which doesn't prove they're wired up.

## Decisions for the owner

**D1. The app has no way in except the notch.**
- `LSUIElement`, no `NSStatusItem`, and no `applicationShouldHandleReopen` (grep finds none).
- Quit and Settings exist only inside the panel (`Views/PanelSettingsView.swift:495`).
- The global toggle has no default key.
- With "Hide in fullscreen" on (it's off by default), the island can't be reached during fullscreen. Relaunching from Finder or Spotlight never shows anything.
- **Question:** what should happen?
  - (a) Relaunching opens the panel. That's an S-sized reopen handler.
  - (b) (a), plus an optional menu-bar item (Open, Settings, Quit), off by default.
  - (c) (b), with the menu-bar item on by default.
- **Recommendation:** (b). It adds no new chrome for existing users and gives everyone a way back.

**D2. Fleet has no in-place repair when hooks break.**
- **Question:** after the copy fix in item 1, should Fleet itself offer repair?
  - (a) Copy only, plus the existing button deep-linked to Providers.
  - (b) Add "Reconnect" to the empty state, calling `HookHealthService.reconnect`.
  - (c) (b), plus a one-line banner above live sessions whenever any provider is broken. Today the only signal is a dot on the collapsed creature (`Views/Ears/CollapsedEarsRow.swift:236`).
- **Recommendation:** (b). Repair is one click, and the cost is one new button.

**D3. The usage page has no Retry or Reconnect.**
- The footer has a recovery button (`Views/UsageBarView.swift:330`). The detail page has none, even after item 4.
- **Question:**
  - (a) The text from item 4 only.
  - (b) Reuse the footer's recovery button under the detail masthead when there's an error.
  - (c) A full state row: error, "updated X ago" and the action.
- **Recommendation:** (b).

**D4. There's no keyboard shortcut for switching pages.**
- `QuietTabs` has no arrow-key or chord handling. This was flagged in the 12-11 a11y audit (`work-A11Y.md:11-13`) and is still open.
- ⌘1–9 is taken by Rewrite's clipboard history, and ⌘1–3 by Day's sections.
- **Question:**
  - (a) ←/→ when the tab row has focus.
  - (b) ⌃1–5 from anywhere in the panel, added to Panel keys.
  - (c) Leave it as is.
- **Recommendation:** (b), plus (a) for Full Keyboard Access users. (b) doesn't collide with the existing chords.

**D5. Hiding in fullscreen drops finished and failed signals.**
- `Services/AttentionPolicy.swift:62` skips the glow, and the ear readout is suppressed too. Needs-you still breaks through, which is correct. A muted user learns nothing about a finished agent until they look.
- **Question:**
  - (a) Queue the done or failed ear and show it when fullscreen ends.
  - (b) Allow a dimmed edge glow.
  - (c) Keep today's behaviour.
- **Recommendation:** (a). Quiet during fullscreen, nothing lost.

**D6. A focus session that ends while the app is quit is dropped.** This is already on HANDOFF's "still to discuss" list.
- `Planner/FocusTimer.swift:264-279`: a run whose end time passed is deleted. The comment documents this.
- **Question:**
  - (a) Record it as completed when the app restores it.
  - (b) Record it with a "finished while closed" mark.
  - (c) Keep dropping it.
- **Recommendation:** (a). The user did the focus time, and Day's history should show it.

**D7. Should Music link to the missing permission?**
- This follows item 10.
- **Question:**
  - (a) Copy only.
  - (b) Add Day's "Open System Settings" action (`Planner/PlannerView.swift:141`) to the Music empty state.
- **Recommendation:** (b). The pattern already exists on Day.
