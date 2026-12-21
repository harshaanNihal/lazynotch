# Approved work: FL (63 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## NF-12 · P1 · Polish
- What: `FlockStrip` `PageDots` hit targets are 14pt x 20pt (`< 24pt`) and omit focus rings
- Fix: Increase each dot button's hit target to at least `24 x 24` (`pitch` or `.widenHitArea(h: 5, v: 2)`) and apply `PressableButtonStyle()`. - **Suggested command:** `/impeccable layout` 
- Source: `lazynotch/lazynotch/Views/Fleet/FlockStrip.swift:123-138`

## FL3 · P2 · Polish
- What: The status line is `PanelKickerLine`: semibold, uppercase, tracked ("BUSY", "RESTING"). DESIGN.md's Caption role for "busy · 12m" is 400, 10pt, tabular and sentence case. The kicker style costs about 15% width in a 63pt column.
- Fix: Use the Caption role: `.panelFont(size: 10)` plus `.monospacedDigit()`, sentence case, Mist Ink. Keep `PanelKickerLine` for kickers only.
- Source: Views/Fleet/FlockStrip.swift:586

## FL4 · P2 · Polish
- What: The caption duration allows `[.minutes]` only, so a 13-hour session reads "780m" (DESIGN shows "13h").
- Fix: Use `allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 1`, matching `SessionFeedHeader` at `SessionFeedView.swift:286`.
- Source: Views/Fleet/FlockStrip.swift:676

## FL5 · P2 · Polish
- What: `displaySessionLabel` always appends "#N", so lone sessions read "lazynotch #1" and "db-tools #1" in the list and headline while the strip says "lazynotch".
- Fix: Number only when another session shares the name, the rule `shortLabel` already uses (`:331-336`), so the list, headline and strip agree.
- Source: Services/SessionStore.swift:324

## FL7 · P2 · Polish
- What: The lead row's name is 16pt semibold and the others are 12pt. 16 is not a role in the type scale, and 12 is not the Title role.
- Fix: Set every row name in the Title role, 13pt semibold. The lead row is already marked by its own NEEDS YOU line and ask.
- Source: Views/SessionRowView.swift:29

## FL8 · P2 · Question
- What: `.foregroundColor(PetMood.needsYou.inkColor)` comes after `.panelMachineText()`, whose inner `foregroundStyle` wins. The needs-you ask ("xcodebuild test -scheme lazynotch") renders in Mist Ink, not the amber the code intends.
- Fix: Owner decides: either amber (move the colour inside by giving `panelMachineText` an ink parameter), or delete the dead modifier. Colour change, so this is a Question.
- Source: Views/SessionRowView.swift:57
- Owner decision note (overrides the Fix where they differ): The ask line is needs-you, so amber is the honest colour.

## FL9 · P2 · Question
- What: Same override: the activity preview is meant to be `dimmedText` but renders Mist, so the prompt, preview and ask lines all carry equal weight.
- Fix: Owner decides between Dusk Slate Text (as coded) and deleting the dead modifier.
- Source: Views/SessionRowView.swift:67
- Owner decision note (overrides the Fix where they differ): Use dimmed, as written in the code.

## FL10 · P2 · Polish
- What: A trash glyph sits on every row at 35% opacity (`:91`). It is constant noise on a glance surface, and "trash" suggests deleting or killing the agent when the action only dismisses it from Notchfly. There is no undo.
- Fix: Opacity 0 unless the row is hovered or selected (keep the accessibility action at `:85`). Use the `xmark` symbol. Set the help text to "Dismiss from Notchfly (the agent keeps running)".
- Source: Views/SessionRowView.swift:88

## FL11 · P2 · Polish
- What: The row's 8pt horizontal padding pushes row content to 120pt while the strip, footer and headline start at 111pt.
- Fix: Add `.padding(.horizontal, -8 * panelScale)` on the `SessionListView` VStack, so text aligns to the 12pt margin and the hover well bleeds into the gutter. This is the trick `ApproveAllSafeButton.swift:39` already uses.
- Source: Views/SessionRowView.swift:100

## FL15 · P2 · Polish
- What: Hookless columns show a lowercase 10pt regular caption with an icon ("⊘ agy") beside hooked columns in uppercase tracked kickers ("BUSY"). Two caption styles and two meanings (agent vs mood) share one baseline.
- Fix: One Caption role for both (FL3). Hookless reads "<Agent> · <mood>", for example "Antigravity · busy".
- Source: Views/Fleet/FlockStrip.swift:576

## FL20 · P2 · Polish
- What: There are three key-hint looks. Yes/No hints ("⌘⌫") are plain 10pt text, the hints line uses `KeyCap` (`QuestionPromptView.swift:193`), and Approve all uses its own tinted chip (`ApproveAllSafeButton.swift:17-28`).
- Fix: Render the ⌘↩ and ⌘⌫ hints with `KeyCap`. Keep "Hold to allow" as text, since it is an instruction, not a key.
- Source: UI/QuestionOptionRow.swift:28

## FL21 · P2 · Polish
- What: ⌘↩ on a danger request posts only a VoiceOver announcement (`:162-164`). Sighted keyboard users see nothing happen.
- Fix: Also shake the Yes row's "Hold to allow" hint (reuse `QuestionHintShake`) and arm the two-click path (`confirmTwice(index)`), so a second ⌘↩ within 3s allows.
- Source: UI/QuestionPromptView.swift:161

## FL22 · P2 · Polish
- What: `showsKeyHints` is false for danger requests and off by default otherwise. The riskiest request has no visible way to inspect the context in the terminal.
- Fix: Add a quiet text action, `PanelTextAction("Open terminal", role: .quiet, size: .small)` with a `KeyCap("⌘J")`, as the third item on the options row of every permission request.
- Source: UI/QuestionPromptView.swift:179

## FL28 · P2 · Polish
- What: The provider is named only when sessions mix providers. The footer reads "Session resets in 3h 38m • Antigravity session at 95%" with a lime "16%", which leaves no way to tell whose 16% it is.
- Fix: Also name the provider whenever `tightestWindowNote` is shown: "Claude session resets in 3h 38m · Antigravity at 95%".
- Source: Views/SharedUsageBarState.swift:209

## FL31 · P2 · Polish
- What: With no usage data, the footer shows the label "Claude Usage" over an empty track with no percentage and no reason.
- Fix: When `usage == nil && !isLoading && error == nil`, hide the track and show "Claude usage shows after its first reply" at 11pt Mist.
- Source: Views/UsageBarView.swift:286

## FL35 · P2 · Polish
- What: The masthead adds an unscaled 6pt inset on top of `auxPageContent`'s 12pt. The Dispatch headline starts at 117pt against 111pt on Fleet.
- Fix: Remove `.padding(.horizontal, 6)`. Coordinate with RS, who shares this file.
- Source: Ask/AskView.swift:109

## FL36 · P2 · Polish
- What: The prompt line carries the same extra 6pt inset.
- Fix: Remove `.padding(.horizontal, 6)`.
- Source: Ask/AskView.swift:204

## FL37 · P2 · Polish
- What: `DispatchControls` carries the same extra 6pt inset, so "Start agent" ends 6pt short of the right margin.
- Fix: Remove `.padding(.horizontal, 6)`.
- Source: Ask/AskView.swift:73

## FL38 · P2 · Polish
- What: The checkbox has a 6pt radius on a 12pt square, which draws a circle. "Use a new git worktree" reads as a radio button.
- Fix: `themedRadius(3 * panelScale)`.
- Source: Views/DispatchView.swift:138

## FL39 · P2 · Polish
- What: The Folder and Profile chips are 22pt tall, below the 24pt minimum.
- Fix: `.frame(height: 24 * panelScale)`.
- Source: Views/DispatchView.swift:182

## FL47 · P2 · Polish
- What: The field clears before delivery. `TerminalBackends.reply` (`Services/TerminalBackends.swift:433-448`) drops failures silently, so a failed reply loses the typed text with no message.
- Fix: Make `reply` return success. Clear only on success. On failure keep the text and show "Couldn't send. Open the terminal (⌘J)." at 10pt Mist under the field, the copy from `QuestionPromptView.swift:111`.
- Source: Views/AgentReplyField.swift:40

## FL52 · P2 · Polish
- What: The slate bullet is drawn only on Neo Mirai. In every other pack, assistant text starts 13pt left of the tool names (bullet 5pt + 8pt gap), although DESIGN says "Assistant messages keep a slate circle".
- Fix: Draw the 5pt `NightPalette.slate` circle in all packs, with the same 8pt gap as `ActivityRowView.swift:24`.
- Source: UI/AssistantTextRowView.swift:58

## FL58 · P2 · Question
- What: The collision banner is a 12% red-filled rounded rectangle: a card between panel content, against the DESIGN Don't.
- Fix: Proposal: drop the fill and keep the red link glyph and text on the ground. It removes a colour fill, so the owner decides.
- Source: Views/Fleet/CollisionBanner.swift:56

## FL6 · P3 · Polish
- What: The kicker "CLAUDE · DB-TOOLS · 0m" repeats the project, which the headline "db-tools" states directly below. This breaks the DESIGN Don't on eyebrows that restate the headline.
- Fix: Build the head from `provider.displayName` only, giving "CLAUDE · 0m". Add `projectName` only when the headline is a custom session name that doesn't contain it.
- Source: Views/Fleet/SessionFeedView.swift:288

## FL12 · P3 · Polish
- What: The row and trash buttons (`:95`) use `.plain`: no press squash and no keyboard focus underline.
- Fix: `.buttonStyle(PressableButtonStyle())` on both.
- Source: Views/SessionRowView.swift:82

## FL13 · P3 · Polish
- What: The preview falls back to the bare tool name ("Read" under a resting agent), which reads as still in progress and names no target.
- Fix: When `description` is nil, use "Last: \(tool)". Prefer the description, which already holds the path.
- Source: Models/SessionData.swift:163

## FL14 · P3 · Polish
- What: The assistant-message preview is cut at 50 characters with no ellipsis, then set in SF Mono by `SessionRowView.swift:66`. That is prose in the machine role.
- Fix: Append "…" when cut. In the row, set message previews at body-secondary 12pt rounded and keep mono for tool descriptions.
- Source: Models/SessionData.swift:166

## FL16 · P3 · Polish
- What: The caption falls back to `agent.kind`, the raw process name "agy".
- Fix: Map it to the provider's display name ("Antigravity") before falling back to the raw kind.
- Source: Views/Fleet/FlockRoster.swift:176

## FL17 · P3 · Polish
- What: The creature button uses `.plain`. Arrow keys can move the selection (`:393`), but there is no focus mark and no press feedback.
- Fix: `.buttonStyle(PressableButtonStyle())`. Its focus underline sits under the name well.
- Source: Views/Fleet/FlockStrip.swift:608

## FL18 · P3 · Polish
- What: The page-dot hit area is 14×20pt, below the 24pt minimum.
- Fix: Frame each dot button at 24×24pt and add `.padding(.horizontal, -5 * panelScale)` so the visual pitch stays 14pt, mirroring the vertical trick at `:145`.
- Source: Views/Fleet/FlockStrip.swift:135

## FL19 · P3 · Polish
- What: `shortLabel` checks only hooked sessions for a shared name, so the hooked "lazynotch" and the hookless "lazynotch" both read "lazynotch" in the strip.
- Fix: Number the titles across all `FlockMember`s in `FlockRoster` (the same set `MonogramLabel.numbers` uses at `FlockStrip.swift:459`).
- Source: Services/SessionStore.swift:333

## FL23 · P3 · Polish
- What: The danger reason is `lineLimit(1)` with tail truncation, so a long reason loses its meaning.
- Fix: `lineLimit(2)` with `.fixedSize(horizontal: false, vertical: true)`, aligned trailing under the kicker row.
- Source: UI/QuestionPromptView.swift:245

## FL24 · P3 · Polish
- What: Option buttons use `.plain` with a 0.7-opacity press (`:482`), unlike every other action (`PressableButtonStyle`: 0.97 scale and focus underline).
- Fix: `.buttonStyle(PressableButtonStyle())` and remove `.opacity(isPressed ? 0.7 : 1)`.
- Source: UI/QuestionPromptView.swift:360

## FL25 · P3 · Polish
- What: `LocalizedStringKey(title)` runs agent-supplied option labels through Markdown and catalogue lookup, so `*`, `_` and backticks in an option are restyled or dropped.
- Fix: Pass the label as verbatim text (`Text(verbatim:)`). Add a `verbatim` initialiser to `PanelTextActionLabel`.
- Source: UI/QuestionOptionRow.swift:26

## FL27 · P3 · Polish
- What: Bulk approve gives a haptic only. VoiceOver hears nothing, and the button just disappears.
- Fix: After approving, post `AccessibilityNotification.Announcement("Approved \(approved) read-only requests")`.
- Source: Views/Components/ApproveAllSafeButton.swift:32

## FL29 · P3 · Polish
- What: The note uses a "•" separator. Kickers, guide words and captions use " · ".
- Fix: Use `" · \(statusMessage)"`, and the same at `:231`.
- Source: Views/UsageBarView.swift:225

## FL30 · P3 · Polish
- What: One line mixes 11pt medium (`:221`) and 10pt regular (`:226`, `:232`).
- Fix: Set the note at 11pt medium like the reset label.
- Source: Views/UsageBarView.swift:226

## FL32 · P3 · Polish
- What: "\(provider) Usage" is Title Case. The rest of the panel uses sentence case.
- Fix: `"\(provider.displayName) usage"`. Do the same for "Extra Usage" at `UsageBarView.swift:260`.
- Source: Views/SharedUsageBarState.swift:53

## FL33 · P3 · Polish
- What: The pace tick (`:341-346`) has no visible meaning. The help text says only "Open usage".
- Fix: Help text: `"Open usage · " + paceMarkAccessibilityValue` when a pace mark exists.
- Source: Views/UsageBarView.swift:298

## FL34 · P3 · Polish
- What: Unscaled constants (`spacing: 6`, `.padding(.top, 5)` at `:289`, `.frame(height: 4)` at `:360`) don't follow `panelScale`, unlike the rest of the Fleet page.
- Fix: Multiply each by `panelScale`.
- Source: Views/UsageBarView.swift:207

## FL40 · P3 · Question
- What: The worktree note promises the branch "notchdeck/<slug>" under the old product name, and hard-codes the prefix separately from `MergeGuard.swift:430`.
- Fix: Polish: one `MergeGuard.branchPrefix` constant read by both. Question: whether to rename it to "notchfly/" (existing branches and muscle memory).
- Source: Views/DispatchView.swift:58
- Owner decision note (overrides the Fix where they differ): Use one constant, and keep the existing notchdeck/ prefix so current branches still match.

## FL41 · P3 · Polish
- What: Prose notes ("This folder isn't in a git repository.") are set by `panelMachineText` in SF Mono.
- Fix: Body-secondary 12pt rounded, Mist Ink. Keep mono only for the folder and branch tokens.
- Source: Views/DispatchView.swift:44

## FL42 · P3 · Polish
- What: Profile is a `Menu`. Folder, beside it, is a popover of 24pt rows (`:209`). Two dropdown behaviours sit side by side.
- Fix: Show the Profile choices in the same popover with `FolderRow`-style 24pt rows.
- Source: Views/DispatchView.swift:18

## FL43 · P3 · Polish
- What: "Start agent" is dimmed. The reason (choose a folder) appears only in a tooltip until the user types.
- Fix: When `directory == nil`, show "Choose a folder" in the status line regardless of task text. Keep the opens-note beneath it.
- Source: Views/DispatchView.swift:85

## FL44 · P3 · Polish
- What: The opens-note wraps and leaves "the task." orphaned on line 2.
- Fix: Copy: "Opens a Herdr tab in the folder and starts Claude with your task." (and the same for tmux at `:30`). It fits one line at 10pt.
- Source: Views/DispatchStore.swift:29

## FL45 · P3 · Polish
- What: The lime `> agent` token is a hidden button back to Rewrite. It duplicates the Rewrite/Dispatch switch beside the headline.
- Fix: Make the token plain text. The switch is the one control.
- Source: Ask/AskView.swift:215

## FL46 · P3 · Polish
- What: Body text in Dispatch uses three sizes: the prompt at 12pt (`AskView.swift:185`), the toggle and status at 11pt (`:38`, `:75`, `:87`), and the note at 10pt (`:91`).
- Fix: Set the toggle and status lines at 12pt (body-secondary). Keep 10pt only for the opens-note caption.
- Source: Views/DispatchView.swift:38

## FL48 · P3 · Polish
- What: The placeholder uses `TextField(prompt:)`, which AppKit paints in its own grey (as `AskView.swift:188` notes). That breaks the Night Ink rule.
- Fix: Use the overlay placeholder pattern from `AskView.swift:189-198`.
- Source: Views/AgentReplyField.swift:13

## FL49 · P3 · Polish
- What: ⌘R focuses this field (`NotchPanel.swift:196`), but nothing says so.
- Fix: When `AppSettings.showKeysOnRequestCards()` is on, show a trailing `KeyCap("⌘R")` while the field is empty.
- Source: Views/AgentReplyField.swift:13

## FL50 · P3 · Polish
- What: Three motions run on one line: the glyph cycles every 0.15s (`:18`), the dots every 0.4s, and a shimmer sweeps every 3.5s (`:46`). That is busy for a "quiet until it matters" surface.
- Fix: Keep the shimmer. Hold the glyph on "✳" and the dots on "…".
- Source: UI/WorkingIndicatorView.swift:17

## FL51 · P3 · Polish
- What: `HStack(spacing: 3)` and `.frame(width: 14)` (`:44`) are unscaled, and the glyph is 14pt bold, which is off the type scale.
- Fix: `3 * panelScale` and `14 * panelScale`, glyph at 12pt semibold to match the text.
- Source: UI/WorkingIndicatorView.swift:40

## FL53 · P3 · Polish
- What: The tool name is an uppercase 10pt kicker. DESIGN's Feed Rows specify the Title role (600, 13pt) for tool names, and Body Secondary for "Failed" (`:83`).
- Fix: Either set `.panelFont(size: 13, weight: .semibold)` for the name and 12pt for "Failed", or update DESIGN.md. Pick one; the two disagree today.
- Source: UI/ActivityRowView.swift:69

## FL54 · P3 · Polish
- What: The description indent `5 + 8 * panelScale` mixes an unscaled and a scaled value, so it drifts off the tool name when the panel is enlarged.
- Fix: `(5 + 8) * panelScale`.
- Source: UI/ActivityRowView.swift:38

## FL55 · P3 · Polish
- What: The prompt expands on tap with no affordance. Assistant rows show a rotating chevron (`AssistantTextRowView.swift:80`).
- Fix: Show the same 12pt Mist chevron trailing when the prompt is truncated.
- Source: UI/UserPromptBubbleView.swift:90

## FL56 · P3 · Question
- What: The header ticks "cache warm 4:32" every second (jargon), and turns lime under 60s (`:352`), so the alive colour is used as a warning.
- Fix: Owner decides whether this should stay. If it stays: show it only under 60s as "Cache cools in 0:42" in Mist.
- Source: Views/Fleet/SessionFeedView.swift:350
- Owner decision note (overrides the Fix where they differ): Show it only in the last minute, as 'Cache cools in 0:42', in Mist Ink.

## FL57 · P3 · Polish
- What: The hookless header kicker is the raw kind ("AGY") with no time. The uptime moves to the meta row in SF Mono (`:93`). The hooked header puts both in one `PanelKickerLine`.
- Fix: Use `PanelKickerLine(head: displayName, detail: " · " + uptime)` like `SessionFeedView.swift:288`, and drop the mono uptime.
- Source: Views/HooklessAgentDetailView.swift:74

## FL59 · P3 · Polish
- What: `HStack(spacing: 6)` is unscaled.
- Fix: `6 * panelScale`.
- Source: Views/Fleet/CollisionBanner.swift:19

## FL60 · P3 · Polish
- What: "Show both" is `.tiny` (10pt). A 13pt line plus 10pt of widened hit area gives about 23pt, below 24.
- Fix: `size: .small` (11pt), which reaches 24pt or more.
- Source: Views/Fleet/CollisionBanner.swift:37

## FL61 · P3 · Question
- What: Signal pills are well-filled capsules with a coloured status dot (`:81`). That is a card plus a dot, against two DESIGN rules.
- Fix: Proposal: plain text rows with the link glyph, no fill. Fill removal, so the owner decides.
- Source: Services/SignalStore.swift:94

## FL62 · P3 · Polish
- What: The dismiss target is 20×20pt.
- Fix: `.frame(width: 24 * panelScale, height: 24 * panelScale)`.
- Source: Services/SignalStore.swift:87

## FL63 · P3 · Question
- What: The Quiet Focus pill is a well-filled capsule. DESIGN describes it as a line ("Focus · 3 finished").
- Fix: Proposal: drop the fill and keep the text and resting creatures. Owner decides.
- Source: Services/QuietFocus.swift:136

## FL64 · P3 · Polish
- What: Service lights use `.plain` with about a 13pt-tall hit area and no focus mark.
- Fix: `.frame(minHeight: 24 * panelScale)` on the label and `PressableButtonStyle()`.
- Source: Views/LocalServiceLightsView.swift:35

## FL65 · P3 · Polish
- What: `.padding(.horizontal, 12)` and `.padding(.bottom, 4)` are unscaled, unlike the siblings in `ExpandedPanelView`.
- Fix: Use the `* panelScale` forms.
- Source: Views/LocalServiceLightsView.swift:19

