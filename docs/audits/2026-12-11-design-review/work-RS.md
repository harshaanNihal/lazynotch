# Approved work: RS (41 items)

Each item: the reviewer's finding, the fix, and the owner's decision note where one exists. Verify every cited line before changing it; if the code has moved, find the spot by meaning.

## RS1 · P2 · Polish
- What: `CommandHint` drops commands from the end until the 70-character, 12pt mono line fits. At panel width only `> agent <task> · > task <text>` shows, so `> focus` and `> open` are never advertised.
- Fix: Change the hint strings at AskAction.swift:151-152 to verbs only, "> agent  ·  > task  ·  > focus  ·  > open" (about 36 characters, fits at 12pt). Put the full syntax in a `.help` on the hint and keep it in the malformed-command note (AskStore.swift:166).
- Source: Ask/AskView.swift:706-711; Ask/AskAction.swift:151

## RS3 · P2 · Polish
- What: "Edit chips…" is a flow item after the chips. It is enabled while the chips are disabled, so it is the brightest thing in the chip block. In the shot it also wraps alone onto a second row, and with user chips it lands at an unpredictable spot mid-row.
- Fix: Move it out of `AskFlowLayout` to the trailing end of the source row (the `Paste clipboard` row, or the `Source` kicker row once loaded), as `PanelTextAction(title: "Edit chips…", role: .quiet, size: .small)`, so it never wraps and never outranks the actions.
- Source: Ask/AskView.swift:309-310

## RS4 · P2 · Polish
- What: "Paste clipboard", the page's only primary action in the empty state, is bare 12pt semibold text with no icon. Until hovered it reads as a section heading, not a control.
- Fix: Add the icon slot: `PanelTextAction(title: "Paste clipboard", icon: "doc.on.clipboard", action: store.loadClipboard)`. Role and ink are unchanged.
- Source: Ask/AskView.swift:240

## RS6 · P2 · Question
- What: The instruction field takes focus on appear. A user who presses ⌘V to "paste the text" puts the whole paragraph into the instruction. The chips stay disabled, and Return sends it as a question with no source.
- Fix: Owner: when the source is empty and no turns exist, should a paste into the empty field that has a newline or more than 200 characters become the source (`store.setSource`) and leave the field empty? Recommended: yes.
- Source: Ask/AskView.swift:54, 181-201

## RS7 · P2 · Polish
- What: `openAskWithClipboard` always calls `loadClipboard()`. `setSource` then calls `resetChat()` whenever the clipboard differs, so ⌥⌘R mid-conversation silently discards the thread. The ⌘1–9 path already guards against this (AskStore.swift:104); this one does not.
- Fix: In `openAskWithClipboard`, call `AskStore.shared.loadClipboard()` only when `AskStore.shared.turns.isEmpty && !AskStore.shared.isRunning`. Otherwise just `requestFocus()`.
- Source: Services/GlobalShortcutService.swift:88-90; Ask/AskStore.swift:95-97

## RS8 · P2 · Polish
- What: A failed run shows raw CLI output (stderr or stdout, truncated) or "claude exited with status N" as the entire red message. That is lowercase "claude", an exit code, and no next step.
- Fix: Render a fixed first line, "Claude couldn't finish this. Try again, or check Claude Code in a terminal.", at 12pt in the existing red. Under it, show the raw output with `.panelMachineText()`, `.lineLimit(3)`, selectable.
- Source: Ask/ClaudeAskRunner.swift:121-129; Ask/AskView.swift:503-511

## RS11 · P2 · Question
- What: The main tab "Rewrite" is selected and underlined, and directly below it the compact sub-switch "Rewrite" is also selected and underlined. Two stacked underlines carry the same word.
- Fix: Owner: rename the sub-switch items to "Text" and "Agent" (the headline already says "Rewrite the clipboard" / "Dispatch an agent"), or keep the names and accept the echo? Recommended: Text / Agent.
- Source: Ask/AskView.swift:97-105
- Owner decision note (overrides the Fix where they differ): Rename the inner switch to Text and Agent.

## RS29 · P2 · Polish
- What: "Send to agent" discards `ScreenHandoff.give`'s result (`_ =`). Success and failure look the same: no overlay, no announcement. Copy, by contrast, shows "Copied".
- Fix: Use the result. On true, show the existing tile overlay with "Sent to \(member.title)" (generalise `showCopiedFeedback` to take its text) and post an announcement. On false, show "Couldn't send".
- Source: Clips/ClipsView.swift:221, 285

## RS30 · P2 · Polish
- What: Grid tiles keep an invisible actions line (`opacity 0`). The caption-to-next-tile gap is about 31pt (385px → 448px), against a 4pt tile-to-caption gap and an 8pt gutter, so the rows float apart unevenly.
- Fix: Put `kicker` and `actions` in one `ZStack(alignment: .leading)`: kicker when `!isActive`, actions when `isActive`. The tile is then one line tall and the row gap is the grid's 12pt.
- Source: Clips/ClipsView.swift:254-262

## RS32 · P2 · Polish
- What: The third row of tiles is sliced flat mid-image by the scroll edge (at 828px), captionless, with about 21pt of empty panel below it. That breaks "no truncation or clipping".
- Fix: Add a 16pt bottom fade mask to the `ScrollView`, the same pattern as the top fade at UsageDetailView.swift:501 (`LinearGradient [.black, .clear]` at the bottom).
- Source: Clips/ClipsView.swift:34

## RS2 · P3 · Polish
- What: The usage note shown after a malformed `>` command lists task, focus and open but omits `> agent`, even when Dispatch is available.
- Fix: Build the note from `RewriteCommand.hint(canDispatch:)` (AskAction.swift:149), so the note and the footer always list the same commands.
- Source: Ask/AskStore.swift:166

## RS5 · P3 · Question
- What: DESIGN.md defines `alive` as "the page's main action", but the empty page's main action uses `normal`.
- Fix: Owner: should "Paste clipboard" take `role: .alive` (Firefly Lime) while no source is loaded?
- Source: Ask/AskView.swift:240

## RS9 · P3 · Polish
- What: "Paste clipboard" with an image or file on the clipboard returns silently. Nothing changes and nothing says why.
- Fix: When `string(forType:)` is nil, set `commandNote = "The clipboard has no text."` and post the same `AccessibilityNotification.Announcement`.
- Source: Ask/AskStore.swift:85-87

## RS10 · P3 · Polish
- What: A source over 20,000 characters is cut silently. The kicker then reads "20,000 characters" as if that were the whole text.
- Fix: When truncated, set the kicker detail to " · 20,000 of 54,312 characters" (keep the original count in the store).
- Source: Ask/AskStore.swift:94; Ask/AskView.swift:247

## RS12 · P3 · Polish
- What: Both mastheads use `HStack(alignment: .bottom)`, which aligns the switch's underline padding with the headline's descender. The text baselines of "Rewrite / Dispatch" and "Grid / List" sit about 3pt above the headline baseline (measured: about 173px vs 178px).
- Fix: `.bottom` → `.lastTextBaseline` in both mastheads.
- Source: Ask/AskView.swift:92; Clips/ClipsView.swift:99

## RS13 · P3 · Polish
- What: The page's leading edge (headline, chips, tiles at 234px = 117pt) sits 4pt left of the tab row's text edge ("Fleet" at 242px = 121pt). The trailing switch ends about 5pt short of the row's trailing text. The page and the row above it don't share a grid line.
- Fix: `.padding(.horizontal, 6)` → `10` on both mastheads and their content (AskView 109/204/241/275/312, ClipsView 42/116/128), so both edges land on the tab row's text edges. Coordinate with the shell padding at ExpandedPanelView.swift:583 if the tab row moves instead.
- Source: Ask/AskView.swift:109; Clips/ClipsView.swift:116

## RS14 · P3 · Polish
- What: The "RECENT CLIPBOARD" kicker carries no data. DESIGN.md Do: "keep a kicker only when it carries data".
- Fix: `PanelKickerLine(head: "Recent clipboard", detail: " · ⌘1–\(history.entries.count)")`, so it carries the shortcut range.
- Source: Ask/AskView.swift:382

## RS15 · P3 · Polish
- What: The Source kicker is hand-built: a kicker, then a separate 10pt regular, untracked count. It doesn't match `PanelKickerLine` (semibold, 0.9pt tracking), so one line has two type styles.
- Fix: Replace with `PanelKickerLine(head: "Source", detail: " · \(count) characters")`.
- Source: Ask/AskView.swift:245-249

## RS16 · P3 · Polish
- What: Clear source is an icon-only 9pt ✕. DESIGN.md: "Every action in the panel is `PanelTextAction`."
- Fix: `PanelTextAction(title: "Clear", role: .quiet, size: .small, action: store.clearSource)`, keeping the existing `.help`.
- Source: Ask/AskView.swift:251-257

## RS17 · P3 · Polish
- What: The history shortcut "⌘1" is loose 12pt mono text beside an 11pt entry. Elsewhere shortcuts are `KeyCap` chips (QuestionPromptView.swift:193).
- Fix: `KeyCap(text: "⌘\(number)")` in place of the `Text`.
- Source: Ask/AskView.swift:408-410

## RS18 · P3 · Question
- What: A history row's only hover cue is Mist → Moon ink. DESIGN.md lists Night Well for "hover rows", and the text actions underline.
- Fix: Owner: add the `well` fill (6pt continuous corners) to history rows on hover, matching `PanelTextAction(hover: .well)`?
- Source: Ask/AskView.swift:414, 424

## RS19 · P3 · Polish
- What: A one-line history entry is an 11pt line plus 4pt + 4pt padding, about 22pt tall, under the 24pt target.
- Fix: `.padding(.vertical, 4 * panelScale)` → `5 * panelScale`.
- Source: Ask/AskView.swift:413-420

## RS20 · P3 · Polish
- What: The chip-name field is 22pt tall, under the 24pt target.
- Fix: `height: 22 * panelScale` → `24 * panelScale`.
- Source: Ask/AskView.swift:634

## RS21 · P3 · Question
- What: Two text inputs on one page are styled differently. The chip-name field sits on a Night Well fill; the main composer has no fill at all.
- Fix: Owner: which is canonical for panel inputs, welled or bare? Apply the chosen style to both.
- Source: Ask/AskView.swift:635 vs 181-206
- Owner decision note (overrides the Fix where they differ): Use the welled style for every panel input.

## RS22 · P3 · Polish
- What: "Paste or pick some text first." comes after "Edit chips…" and right above the history kicker, two rows away from the action it points to.
- Fix: Render it as a trailing 10pt caption on the "Paste clipboard" row ("to use the chips"), and drop the separate line.
- Source: Ask/AskView.swift:313-318

## RS23 · P3 · Polish
- What: "Copy" becomes "Copied" in place, so the label widens and pushes "Changes" right for 1.5s.
- Fix: Stack both titles in a `ZStack` with the inactive one `.hidden()`, so the slot keeps the width of "Copied".
- Source: Ask/AskView.swift:577

## RS24 · P3 · Polish
- What: ⇧⌘C copies the latest reply but is shown nowhere.
- Fix: Give Copy a trailing `KeyCap(text: "⇧⌘C")` when `AppSettings.showKeysOnRequestCards()` is on (the same gate as QuestionPromptView.swift:178).
- Source: NotchPanel.swift:153-158; Ask/AskView.swift:577

## RS25 · P3 · Polish
- What: "Save as chip" uses `size: .tiny` (10pt). With the 5pt vertical widening it is about 23pt, under 24pt.
- Fix: `size: .tiny` → `.small`.
- Source: Ask/AskView.swift:620

## RS26 · P3 · Polish
- What: User chip titles go through `LocalizedStringKey(title)`, so a title such as `**Bold**` or `` `code` `` is rendered as Markdown. This contradicts the comment "shown as written".
- Fix: Pass `LocalizedStringKey("\(title)")`. An interpolated string is inserted verbatim, without Markdown parsing.
- Source: Ask/AskView.swift:328-330

## RS27 · P3 · Polish
- What: Chip labels are `.fixedSize()` and the flow layout places an oversized item at x = 0 regardless. A long user title runs past the panel's right edge.
- Fix: Cap titles at 24 characters with "…" in `AskChip`, and in `addUserChip` (AskStore.swift:181) trim the saved title to the same limit.
- Source: Ask/AskView.swift:357-358; Views/Components/PanelTextAction.swift:102-103

## RS28 · P3 · Question
- What: The command hint is machine text in `dimmedText`. DESIGN.md's machine role is Mist Ink (`panelMachineText()`).
- Fix: Owner: should the hint use `panelMachineText()` (Mist Ink), or stay dimmed as a footer?
- Source: Ask/AskView.swift:716-717

## RS31 · P3 · Polish
- What: The column gutter is 8pt; DESIGN.md says "3 columns of flexible items at 12pt spacing". The measured gutter is about 8.5pt (17px).
- Fix: `spacing: 8 * panelScale` → `12 * panelScale` on the `GridItem`.
- Source: Clips/ClipsView.swift:38

## RS33 · P3 · Polish
- What: In Grid the hover actions are "Send to agent" plus "Copy". Copy duplicates the tile's own click action, and the pair (about 114pt) nearly fills a 117pt column, so a longer localisation overflows.
- Fix: Show only "Send to agent" in the grid layout (`if layout == .list` around the Copy action).
- Source: Clips/ClipsView.swift:265-279

## RS34 · P3 · Polish
- What: Every caption carries weekday, time and age ("FRI · 17:48 · 24m"). For today's captures the weekday repeats the headline's "today".
- Fix: For today: `head: time`, `detail: " · \(age)"`. For earlier days, keep `weekday · time`.
- Source: Clips/ClipsView.swift:173-178

## RS35 · P3 · Polish
- What: The headline counts today ("4 screens today") but the grid runs on into Thursday's captures with no break.
- Fix: Wrap the clips in `Section`s by day inside the `LazyVGrid`/`LazyVStack`, with header `PanelKickerLine(head: weekday, detail: " · \(date)")` for days other than today.
- Source: Clips/ClipsView.swift:37-41, 101

## RS36 · P3 · Question
- What: A dark capture (THU · 00:18) on the night field, plus the 12% ground veil, reads as an empty slot. Borders are banned, so the tile has no edge.
- Fix: Owner: skip the veil for thumbnails whose mean luminance is under 20%, or accept the blend?
- Source: Clips/ClipsView.swift:325-327

## RS37 · P3 · Polish
- What: A focused tile draws a 1pt outline. Keyboard focus elsewhere is a 2pt mark (`PressableButtonStyle`).
- Fix: `lineWidth: 1` → `2`. Leave the ink as it is (any ink change is an owner call).
- Source: Clips/ClipsView.swift:333-334

## RS38 · P3 · Question
- What: "Hide from Screens" removes the tile at once, with no undo and no way to unhide in this session.
- Fix: Owner: should a hide offer a 4s "Undo" text action in the masthead's trailing slot?
- Source: Clips/ClipStore.swift:140-143; Clips/ClipsView.swift:209

## RS39 · P3 · Polish
- What: A focused tile handles Return (copy) and Space (Quick Look) only. Hide has no key.
- Fix: Add `.onKeyPress(.delete) { onRemove(); return .handled }` once RS38's undo exists.
- Source: Clips/ClipsView.swift:199-201

## RS41 · P3 · Polish
- What: Horizontal insets are a literal `6`, while vertical spacing is `* panelScale`. At the 1.125 panel size the rhythm skews.
- Fix: `6` → `6 * panelScale` (or `10 * panelScale` with RS13).
- Source: Ask/AskView.swift:109, 204, 241; Clips/ClipsView.swift:42, 116, 128

## RS42 · P3 · Polish
- What: Once captures exist, the page never says that a click copies and a drag hands over. That lives only in the empty state and a hover tooltip.
- Fix: Under the masthead, show a 10pt Mist caption "Click to copy · drag onto an agent or into a terminal" until the first copy or drag, tracked with one `@AppStorage` bool.
- Source: Clips/ClipsView.swift:355

