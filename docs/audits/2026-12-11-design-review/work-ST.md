# Approved work: ST (72 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## NF-11 · P1 · Question
- What: `lazyNotchApp.swift` ships an empty `Settings` scene (`EmptyView()`)
- Fix: Either render `PanelSettingsView` inside a proper Settings scene (or remove the empty `Settings` scene and handle `Cmd+,` in `NotchPanel.performKeyEquivalent` to expand the panel and set `showingPanelSettings = true`). - **Suggested command:** `/impeccable polish` 
- Source: `lazynotch/lazynotch/lazyNotchApp.swift:22-26`, `lazynotch/lazynotch/NotchPanel.swift:146-205`
- Owner decision note (overrides the Fix where they differ): Cmd+, opens the panel's Settings instead of an empty window.

## ST2 · P2 · Polish
- What: The Codex step is `isDone: false`, so it reads "To do" for ever, even after Codex events arrive.
- Fix: `isDone: setup.isAwake(.codex)` (`Services/SetupState.swift:27`).
- Source: `Views/SetupView.swift:332`

## ST3 · P2 · Polish
- What: The hook preview is a horizontal-only `ScrollView` capped at `maxHeight: 110`. The multi-line Claude JSON is clipped vertically with no way to scroll, so the user can't read all of what they are consenting to.
- Fix: `ScrollView([.horizontal, .vertical])` at line 262.
- Source: `Views/SetupView.swift:262-267`

## ST4 · P2 · Polish
- What: Connect stays live when no agent CLI is found or every switch is off. Step 1 then shows "Done" over an empty flock.
- Fix: Add `.disabled` to Connect when no provider switch is on. When nothing is detected, show "Continue" (`.alive`), which calls `skipSetup()`, in its place.
- Source: `Views/SetupView.swift:152-157, 301-306, 325`

## ST5 · P2 · Polish
- What: Five section switches follow the agent list with no heading, indented under step 1, so they read as more agents to connect.
- Fix: Add `SettingsKicker("Sections")` and a 12pt Mist line "Choose what the panel shows. Change it later in Settings › General." above line 277.
- Source: `Views/SetupView.swift:86-87, 274-286`

## ST6 · P2 · Polish
- What: "Skip for now" turns off every hook, and Setup never returns (only `NOTCHDECK_SETUP=1` reopens it). Nothing says where to connect later.
- Fix: Add a 10pt `dimmedText` line under the footer buttons: "Connect agents later in Settings › Status › Providers."
- Source: `Views/SetupView.swift:308-313, 474-480`; `AppDelegate.swift:29-32`

## ST11 · P2 · Polish
- What: The Theme page's kicker says "NOTCHFLY", but it is pushed from Appearance and Back returns there. The breadcrumb names the wrong parent.
- Fix: `case .themes: "Appearance"`, split out of the `.general, .appearance, .alerts` case.
- Source: `Views/PanelSettingsView.swift:163`

## ST15 · P2 · Polish
- What: The Claude account page (from Providers › chevron) has no headline and no kicker; it opens straight onto Name, Colour and Folder rows.
- Fix: `.claudeAccount(id)` → title = the account's name; group = "Providers".
- Source: `Views/PanelSettingsView.swift:156, 165`

## ST16 · P2 · Polish
- What: Esc at any settings depth collapses the panel and resets `settingsPath`. No key goes Back one level.
- Fix: In `keyDown`, map ⌘[ (`kVK_ANSI_LeftBracket` + `.command`) to `goBack()` (`NotchContentView.swift:872`). Whether Esc should pop one level inside Settings is a question for the owner, because the panel-keys list documents Esc as "Close the panel" (`SettingsGeneralView.swift:272`).
- Source: `NotchPanel.swift:109-111`; `NotchContentView.swift:654-656`

## ST17 · P2 · Polish
- What: The index `ScrollView` hard-clips above the footer, cutting the Usage row through its glyphs.
- Fix: Reuse the `UsageDetailView.swift:500-507` mask on the `ScrollView`: a 10pt top gradient, solid middle and 12pt bottom gradient.
- Source: `Views/PanelSettingsView.swift:194-213`

## NF-17 · P2 · Polish
- What: Generic VoiceOver labels on per-item `SoundPickerView` Rename/Delete buttons and missing selection trait on `QuestionPromptView` options
- Fix: Use `"Rename \(sound.displayName)"`, `"Delete \(sound.displayName)"`, and `"Add custom notification sound"` in `SoundPickerView`; add `.accessibilityAddTraits(answers.selectedOption(for: clampedIndex) == index ? .isSelected : [])` in `QuestionPromptView`. - **Suggested command:** `/impeccable clarify` 
- Source: `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:71-86,149,176`, `lazynotch/lazynotch/UI/QuestionPromptView.swift:339-367`

## ST18 · P2 · Polish
- What: Sub-page scroll views slice rows at the bottom (the Claude mascot row, a switch, the screenshot-folder row), and content passes under the headline on a hard edge.
- Fix: Add the same top and bottom gradient mask to the `ScrollView` at line 137, plus `.contentMargins(.bottom, 12 * scale)`.
- Source: `Views/PanelSettingsView.swift:137-142`

## ST19 · P2 · Question
- What: Providers is the only group that expands inline. It unfolds accounts, health rows, a three-step Codex block and Copy diagnostics into the index, which stops being navigation.
- Fix: Owner: make Providers a pushed screen like the others (and the natural home for a "Run setup again" action)?
- Source: `Views/PanelSettingsView.swift:224-251, 276-312`
- Owner decision note (overrides the Fix where they differ): Providers becomes a pushed screen, which is also the home for 'Run setup again'.

## NF-21 · P2 · Polish
- What: `PanelSettingsView` `Providers` / `Settings` navigation lacks standard macOS Settings window & keyboard conventions
- Fix: Support `Esc` and `Cmd+[` to pop `settingsPath`, and `Cmd+W` to collapse `NotchPanel`. - **Suggested command:** `/impeccable polish` 
- Source: `lazynotch/lazynotch/Views/PanelSettingsView.swift:122-145,226-260`, `lazynotch/lazynotch/Views/Shortcuts` (`NotchPanel.swift:109-112`)

## NF-23 · P2 · Polish
- What: `PanelSettingsView.hooksProviderList` uses static `SettingsLayout.scale` instead of `@Environment(\.panelScale)` in several rows
- Fix: Read `@Environment(\.panelScale)` in `HookHealthRow`, `HookDiagnosticsCopyButton`, `PanelSettingsView`, and `PrivacySettingsView` instead of `SettingsLayout.scale`. - **Suggested command:** `/impeccable adapt` 
- Source: `lazynotch/lazynotch/Views/HookHealthRow.swift:15,46,48,86`, `lazynotch/lazynotch/Views/PanelSettingsView.swift:390,434`, `lazynotch/lazynotch/Views/PrivacySettingsView.swift:364`

## ST24 · P2 · Polish
- What: Keyboard focus's segments start at the title column (+28pt). Panel size, Main usage bar, Notchless, Retire sleeping, Remind after and every edge glow choice start at the row edge.
- Fix: In `SettingsChoiceRow` (line 333), add `.padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale:))`. Build General `:96-108` and EdgeGlow `:71-86` from `SettingsChoiceRow`.
- Source: `Views/SettingsGeneralView.swift:108` vs `Views/SettingsRowViews.swift:330-334`

## NF-24 · P2 · Polish
- What: `SoundPickerView` inline rename and `ShortcutRecorderView` first-responder assignment use `DispatchQueue.main.async` / `opacity(0.01)` helper NSView
- Fix: Post an `AccessibilityNotification.Announcement` when recording begins/cancels/captures, and resign/cancel recording in `CaptureView.resignFirstResponder()`. - **Suggested command:** `/impeccable harden`
- Source: `lazynotch/lazynotch/Views/Components/ShortcutRecorderView.swift:54-63,120,151-154`, `lazynotch/lazynotch/Views/Components/SoundPickerView.swift:234-236`

## ST28 · P2 · Polish
- What: "Adds hooks to" is a system `Label`, so its title sits about 4.5pt left of every other row title, and the hook paths start at the row edge.
- Fix: `SettingsRowView(icon: "link", title: "Adds hooks to") { … }`, and add `.padding(.leading, titleInset)` to the paths `VStack` at line 212.
- Source: `Views/PrivacySettingsView.swift:179-188, 212-219`

## ST30 · P2 · Polish
- What: `SectionDeckPreview` sits unlabelled between the Codex quota row and the clipboard row and reads as a stray tab bar. (Placement only; the tab row itself is out of scope.)
- Fix: Add `SettingsHint("Panel tabs with these reads on")` directly above line 120, so it reads as a preview of the switches below it.
- Source: `Views/PrivacySettingsView.swift:120`

## ST31 · P2 · Polish
- What: The same four preferences (`showRewrite`, `showClips`, `showDay`, `showHooklessAgents`) are switches on two pages under different names ("Rewrite section" against "Reads the clipboard every second…").
- Fix: Give both pages one title per preference. Privacy: "Clipboard · Rewrite section", "Screenshots · Screens section", "Calendar · Day section", "Agent processes", with the reading detail moved to `hint:`.
- Source: `Views/PrivacySettingsView.swift:251, 255, 259, 263` vs `Views/SettingsGeneralView.swift:117-138`

## ST33 · P2 · Polish
- What: Switch titles are 2 to 3 line sentences in 12pt primary ink. Label and explanation merge, and the row rhythm breaks.
- Fix: Short title + `hint:` (`SettingsRowViews.swift:151`). Example: "Show Claude account" + "Asks Anthropic's profile endpoint who is signed in, only while on."
- Source: `Views/PrivacySettingsView.swift:240, 251, 255, 259, 263, 270, 277, 281`

## ST34 · P2 · Polish
- What: "Remove all hooks" in Fault Red is the first and loudest control on the page, beside an information heading.
- Fix: Move it to the end, above "Uninstall Notchfly…" (line 163-165), as a second `.destructive` text action, and keep its confirmation.
- Source: `Views/PrivacySettingsView.swift:179-194`

## ST38 · P2 · Polish
- What: The risk label "Needs review" next to "Allowed" reads as an unresolved request. The live Permission Request shows nothing for review (DESIGN.md).
- Fix: For `.review`, render neither the label nor the "·" (lines 143-149). Keep "Read-only" and "Danger".
- Source: `Views/ApprovalsSettingsView.swift:143-149, 194-195`

## ST55 · P2 · Polish
- What: The closed-notch preview is at the top, but the settings it reflects (Notch left/right, Now Playing and Focus in the notch, notchless shape, ears when idle) are below or at the bottom. It has scrolled away when you change them.
- Fix: Move `ClosedNotchPreview()` under `SettingsKicker("Notch")` (line 41), and move `NotchlessShapeSettingsView` (line 29) and "Show ears when no agent is running" (line 35) into that group.
- Source: `Views/SettingsAppearanceView.swift:13, 29, 35, 41-47`

## ST67 · P2 · Question
- What: "Reconnect" is a filled red pill, the only one in Settings. DESIGN.md says every action is a `PanelTextAction`.
- Fix: Owner: switch it to `PanelTextAction(title: "Reconnect", role: .destructive, size: .tiny)`, which turns the red fill into red text?
- Source: `Views/HookHealthRow.swift:31-38`
- Owner decision note (overrides the Fix where they differ): This is the only filled pill left in Settings.

## ST7 · P3 · Polish
- What: Before Connect only "1 Connect your agents" shows, so the user can't tell how long Setup is.
- Fix: Below step 1, list steps 2 and 3 (the Codex approval when Codex is on, then "Check the connection") as titles in `dimmedText` with "To do".
- Source: `Views/SetupView.swift:83-90, 323`

## ST8 · P3 · Polish
- What: The headline ends with a period; every other `PanelHeadline` is a bare phrase ("Settings", "Nothing scheduled").
- Fix: "Watch your agents from the notch"
- Source: `Views/SetupView.swift:102`

## ST9 · P3 · Polish
- What: "Show changes" uses `.buttonStyle(.plain)`: no press squash and no keyboard-focus underline.
- Fix: `PanelTextAction(title: "Show changes", icon: "chevron.right", role: .quiet, size: .tiny)`, or `PressableButtonStyle()`.
- Source: `Views/SetupView.swift:220-235`

## ST10 · P3 · Polish
- What: Connect and Done have no Return key.
- Fix: Add `.keyboardShortcut(.defaultAction)` to the Connect and Done actions.
- Source: `Views/SetupView.swift:301-306, 372-377`

## ST12 · P3 · Polish
- What: The group name "Notchfly" names the app, not a place; every setting is Notchfly's.
- Fix: Rename the group to "App" on both lines.
- Source: `Views/PanelSettingsView.swift:163, 198`

## ST13 · P3 · Polish
- What: The index headline sits about 15pt higher than every sub-page headline, because sub-pages add a kicker line, so the title jumps on every push and pop.
- Fix: On the index, give `PanelHeadline("Settings")` `.padding(.top, 4 * panelScale)` plus the kicker line height (10pt kicker + 2pt gap, scaled).
- Source: `Views/PanelSettingsView.swift:196-197` vs `:124-131`

## ST14 · P3 · Polish
- What: The index headline scrolls away with the list; sub-pages pin theirs outside the `ScrollView` (`:124-131`).
- Fix: Move `PanelHeadline("Settings")` above the `ScrollView` at line 194.
- Source: `Views/PanelSettingsView.swift:194-197`

## ST20 · P3 · Polish
- What: The "Status" kicker heads Providers and Usage, which are connections you set up, not status.
- Fix: Rename the kicker "Connections".
- Source: `Views/PanelSettingsView.swift:206`

## ST21 · P3 · Polish
- What: When live quota is already on, clicking Usage re-polls silently with no visible response.
- Fix: When `AppSettings.isUsageEnabled`, render the row without the `Button` (status only).
- Source: `Views/PanelSettingsView.swift:253-259, 472-478`

## ST22 · P3 · Polish
- What: Rows are about 23.5pt tall, under the 24pt target: the index rows repeat every 31.5pt (63px between General, Appearance and Alerts), minus the 8pt section spacing.
- Fix: `rowVerticalPadding` 4 → 5 (×scale).
- Source: `Views/SettingsLayout.swift:11`; `Views/SettingsRowViews.swift:75`

## ST23 · P3 · Polish
- What: Navigation and switch rows have no hover state. `PressableButtonStyle` gives only press and focus, unlike `PanelTextAction`'s underline or well.
- Fix: Add `onHover` to `SettingsNavigationRow` and `SettingsToggleRow`. On hover, paint a `TerminalColors.hoverBackground` well, 6pt `themedRadius`, with 8pt side padding (`well` hover, DESIGN.md Text Action).
- Source: `Views/SettingsRowViews.swift:345-370`; `Theme/Motion.swift:31-53`

## ST25 · P3 · Polish
- What: A segmented hint ("Automatic picks Standard on this screen.") sits at the row edge, while a `SettingsHint` ("Skips the glow and sound…") sits 28pt in at the title.
- Fix: Covered by ST24's inset. Until then, add `.padding(.leading, titleInset)` to the hint at line 54.
- Source: `Views/Components/SegmentedChoice.swift:53-55` vs `Views/SettingsRowViews.swift:140`

## NF-25 · P3 · Polish
- What: Icon set drift: 3 custom template SVGs instead of SF Symbols
- Fix: Replace `GitBranch` with SF Symbol `arrow.triangle.branch` (matching Settings), and consider `cpu` / `sparkles` / `terminal` or `arrow.triangle.pull` where available on target macOS versions. - **Suggested command:** `/impeccable polish` 
- Source: `lazynotch/lazynotch/Views/PanelSettingsView.swift:227` (`Image("ProvidersBot")`), `lazynotch/lazynotch/Views/Components/GitBranchLabel.swift:31` (`Image("GitBranch")`), `lazynotch/lazynotch/Views/Components/GitPullRequestLabel.swift:15` (`Image("GitPullRequest")`)

## ST26 · P3 · Polish
- What: The "Where" toggles, "Pick one or more.", the preset grid and "Needs you and failures keep their own colours." all sit at the row edge: a third alignment.
- Fix: Replace the two `Text` hints with `SettingsHint(…)`, and add `.padding(.leading, titleInset)` to the `HStack` at 95 and the `LazyVGrid` at 121.
- Source: `Views/EdgeGlow/EdgeGlowSettingsView.swift:95, 109, 121, 147`

## ST27 · P3 · Polish
- What: Children of a parent switch are indented 12pt (mascot slots), 0pt (Remind after) and 0pt (double-tap key).
- Fix: One rule: children indent to `titleInset` (28pt). Change Mascot `:29` from `12 * panelScale` to `titleInset`, and add the same leading padding at Alerts `:22` and General `:79`.
- Source: `Mascots/MascotSettingsView.swift:29`; `Views/SettingsAlertsView.swift:22-26`; `Views/SettingsGeneralView.swift:79-87`

## ST29 · P3 · Polish
- What: The chevron pushes the command 14pt right, while the "Needs review · you · time" line starts at the edge.
- Fix: `.padding(.leading, 14 * panelScale)` on the `HStack` at line 142, to match the measured 14pt (28px) offset of the command text.
- Source: `Views/ApprovalsSettingsView.swift:123-129, 142`

## ST32 · P3 · Polish
- What: Live Claude quota is "Usage · Set up/Connected" on the index and "Reads your Claude Code login from the Keychain · On" in Privacy, so the link between them is invisible.
- Fix: Rename the index row "Live Claude quota", and give the Privacy row the hint "Also under Status › Live Claude quota."
- Source: `Views/PanelSettingsView.swift:254` vs `Views/PrivacySettingsView.swift:236`

## ST35 · P3 · Polish
- What: "On" and "Off" words beside switches appear only on this page.
- Fix: Drop `showsStateText`. The switch shows the state, and VoiceOver gets it from `SettingsRowViews.swift:178`.
- Source: `Views/PrivacySettingsView.swift:236-281` (`showsStateText: true`); `Views/SettingsRowViews.swift:167-171`

## ST36 · P3 · Question
- What: The ledger and the uninstall copy show three product names (lazyNotch, NotchDeck, `.notchdeck`) and a bundle-ID note to a production user.
- Fix: Owner: migrate the folders to Notchfly names, or keep the true legacy paths with one "older names" line?
- Source: `Views/PrivacySettingsView.swift:305-308, 383, 395, 444`
- Owner decision note (overrides the Fix where they differ): Keep the true paths, with one 'older names' line.

## ST37 · P3 · Question
- What: "Notchfly data removed" is set in alive lime, which means "alive or running" everywhere else.
- Fix: Owner: keep the lime, or set it in primary ink?
- Source: `Views/PrivacySettingsView.swift:413-415`
- Owner decision note (overrides the Fix where they differ): Use primary ink, because lime means alive.

## ST39 · P3 · Polish
- What: The command summary ("Bash: xcodebuild test …") is in rounded 11 medium, not the machine role used for commands everywhere else.
- Fix: Set the part after "Tool: " with `.panelFont(size: 11, design: .monospaced)`, and keep "Bash:" rounded.
- Source: `Views/ApprovalsSettingsView.swift:129-130`

## ST40 · P3 · Polish
- What: A record that isn't from today shows only the weekday ("Fri, 11:43:12"). A week-old Friday reads as this Friday, and the seconds add noise.
- Fix: Within 6 days use the template `"EEE jj:mm"`. Beyond that use `"d MMM jj:mm"`. For today use `.short`.
- Source: `Views/ApprovalsSettingsView.swift:97-106`

## ST41 · P3 · Polish
- What: "Approvals" suggests approval rules; the page is a decision log.
- Fix: Rename it "Approval history" in both places.
- Source: `Views/PanelSettingsView.swift:154, 204`

## ST42 · P3 · Polish
- What: The actor label "via Approve every read-only request" is long and crowds the timestamp.
- Fix: "via Approve all read-only".
- Source: `Views/ApprovalsSettingsView.swift:219`

## ST43 · P3 · Polish
- What: The port suggestions are regular 12pt semibold text actions, the heaviest text on the page, above the description and the form.
- Fix: `size: .small` on the `PanelTextAction`.
- Source: `Views/LocalServicesSettingsView.swift:63`

## ST44 · P3 · Polish
- What: The empty-state line is 12pt, larger than the 11pt description above it.
- Fix: `.panelFont(size: 11)`.
- Source: `Views/LocalServicesSettingsView.swift:22-23` vs `:14-15`

## ST45 · P3 · Polish
- What: The Name field uses a fixed `maxWidth: 110` that doesn't scale with Large panels.
- Fix: `110 * panelScale`.
- Source: `Views/LocalServicesSettingsView.swift:76`

## ST46 · P3 · Question
- What: Suggestions vanish after the first service is added, and they list non-servers (Google Chrome, Cursor Helper).
- Fix: Owner: keep suggestions while unwatched ports remain, and hide GUI-app ports?
- Source: `Views/LocalServicesSettingsView.swift:21, 27, 64`

## ST47 · P3 · Polish
- What: General has two "Keyboard shortcuts": the kicker at the top and a collapsible list at the bottom.
- Fix: Rename the list (line 279) "Panel keys".
- Source: `Views/SettingsGeneralView.swift:32, 279`

## ST48 · P3 · Polish
- What: Keyboard focus is built from a plain `SettingsRowView` and a `compact` `SegmentedChoice`. It lacks the header trait VoiceOver gets elsewhere, and its segments use the 10pt, 22pt "secondary row" size.
- Fix: `SettingsChoiceRow(title: "Keyboard focus when the panel opens", …, hint: keyboardFocusHint)`, `compact: false`.
- Source: `Views/SettingsGeneralView.swift:96-108`

## ST49 · P3 · Polish
- What: "Show agents without hooks" sits under the Sections kicker but is not a section.
- Fix: Move it into Panel, after "Expand on hover" (line 112).
- Source: `Views/SettingsGeneralView.swift:135`

## ST50 · P3 · Polish
- What: "Show keys on request cards": the design has no cards (Permission Request variant A).
- Fix: "Show key hints on permission requests".
- Source: `Views/SettingsGeneralView.swift:75`

## ST51 · P3 · Polish
- What: The Reset shortcut target is 20 × 20pt.
- Fix: `.frame(width: 24 * panelScale, height: 24 * panelScale)`.
- Source: `Views/Components/ShortcutRecorderView.swift:29`

## ST52 · P3 · Polish
- What: The recorder chip is 10pt text with 4pt vertical padding, about 20pt tall.
- Fix: `.frame(minHeight: 24 * panelScale)` on the label.
- Source: `Views/Components/ShortcutRecorderView.swift:39-43`

## ST53 · P3 · Polish
- What: The panel-keys list writes "⌘ ↩", "⇧ ⌘ ↩" with spaces; the recorders write "⌥⌘N".
- Fix: Drop the spaces: "⌘↩", "⌘⌫", "⇧⌘↩", "⌘J", "⌘R", "⇧⌘C".
- Source: `Views/SettingsGeneralView.swift:262-272`

## ST54 · P3 · Question
- What: Sections (product principle 3) is the third group of a page of about 20 rows, below the fold.
- Fix: Owner: give Sections its own row on the index?
- Source: `Views/SettingsGeneralView.swift:114-138`

## ST56 · P3 · Polish
- What: The sample project is named "lazynotch", the old repo name.
- Fix: `name: "my-app"`.
- Source: `Views/Settings/ClosedNotchPreview.swift:17`

## ST57 · P3 · Polish
- What: "Main usage bar" doesn't say which bar it means (it is the panel footer, `PanelUsageFooter.swift:47`).
- Fix: `hint: "The usage bar at the foot of the panel."`
- Source: `Views/SettingsAppearanceView.swift:78`

## ST58 · P3 · Polish
- What: Mixed case in one picker: "Latest agent" against "Usage Ring", "Usage Line", "Focus & Next Meeting".
- Fix: Sentence case: "Usage ring", "Usage line", "Focus & next meeting".
- Source: `Models/NotchSlotContent.swift:17-20`

## ST59 · P3 · Polish
- What: All four agent rows carry the same pawprint icon, which adds noise and no information.
- Fix: Pass the slot's current choice preview (its 15pt mascot, already drawn by `MascotView`) as the icon, or leave the column empty.
- Source: `Mascots/MascotSettingsView.swift:20`

## ST60 · P3 · Polish
- What: "Preview as" shows even with Edge glow off, and sits above the triggers and style it previews.
- Fix: Move `previewRow` inside `if enabled`, after Screens (line 51).
- Source: `Views/EdgeGlow/EdgeGlowSettingsView.swift:27`

## ST61 · P3 · Question
- What: The two Preview actions on one page use different roles (normal and quiet).
- Fix: Owner: use one role for both (`.quiet` would turn Edge glow's Preview from Moon Ink to Mist Ink)?
- Source: `Views/EdgeGlow/EdgeGlowSettingsView.swift:72` vs `Views/SettingsAlertsView.swift:38`
- Owner decision note (overrides the Fix where they differ): Use Quiet for both.

## ST62 · P3 · Polish
- What: `bell.badge` stands for the Alerts page, the Next-agent shortcut and the wait reminder.
- Fix: Use `hourglass` for "Remind me once…" (Alerts line 20).
- Source: `Views/SettingsAlertsView.swift:20`; `Views/SettingsGeneralView.swift:57`; `Views/PanelSettingsView.swift:201`

## ST63 · P3 · Polish
- What: "Reconnect" is 22pt tall (`minHeight: 22`) on `.buttonStyle(.plain)`: under the 24pt target, with no press squash and no keyboard-focus underline.
- Fix: `.frame(minHeight: 24 * SettingsLayout.scale)` and `.buttonStyle(PressableButtonStyle())`.
- Source: `Views/HookHealthRow.swift:32-42`

## ST64 · P3 · Question
- What: Three actions of equal weight ("Open in Terminal", "Copy command", "Check again") and no primary.
- Fix: Owner: make "Open in Terminal" the primary (`.alive`) and the other two `.quiet`? This recolours all three.
- Source: `Views/CodexHookSetupView.swift:51-64`

## ST65 · P3 · Polish
- What: The folder path is 10pt monospaced inline, not the machine role.
- Fix: `.panelMachineText()`.
- Source: `Views/ClaudeAccountSettingsView.swift:44-45`

## ST66 · P3 · Question
- What: A new install starts with Day, Rewrite and Dispatch off. PRODUCT.md positions the panel as holding "today's plan", but a first-run user sees Fleet and Music only unless they spot the unlabelled switches (ST5).
- Fix: Owner: turn Day on by default for new installs?
- Source: `Services/SetupState.swift:83-86`
- Owner decision note (overrides the Fix where they differ): Day on for new installs, matching PRODUCT.md.

