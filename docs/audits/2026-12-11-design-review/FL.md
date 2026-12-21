# FL · Fleet, session detail, approvals and Dispatch

Reviewer scope: the Fleet page below the tab row (flock strip, session list, session feed, permission request, usage footer, the other strips on Fleet), the session detail (hooked and hookless), and Dispatch's agent mode. I left out the music strip, the tab row and masthead placement, `QuietTabs` itself, and the mascot art.

Shots: `night/panel-fleet.png`, `night/panel-session.png`, `night/panel-dispatch.png`. Each is a 600pt crop at 2x, so 2px = 1pt. Every `file:line` below is relative to `lazynotch/lazynotch/`.

Pixel check on `panel-session.png`:
- I cropped and enlarged the request. The 2pt amber rule runs from near-black at its top to full amber about 16pt lower.
- The kicker "PERMISSION REQUEST · BASH" and the danger reason "Drops SQL table" sit inside that gradient. "Yes", lower down, renders at full strength.
- This is the feed's scroll-edge mask (FL1), not the intended look.

Left-edge check:
- The Fleet headline and footer start at 222px, which is 111pt.
- The Dispatch headline, prompt and chips start at 234px, which is 117pt.
- The 6pt gap is AskView's unscaled `.padding(.horizontal, 6)` added on top of `auxPageContent`'s 12pt (FL35 to FL37).

---

## 1. Nielsen scores (0 to 4)

| # | Heuristic | Score | Key issue | Findings that earn the next point |
|---|---|---|---|---|
| 1 | Visibility of system status | 2 | The creatures and the amber headline are excellent. But the most important words on the page are degraded: the needs-you caption truncates to "NEEDS Y…" and never shows the wait time; the danger reason on a permission request is faded by the scroll mask; ⌘↩ on a danger request does nothing visible; and the usage footer shows an empty bar. | FL1, FL2, FL21, FL31, FL47 → 3 |
| 2 | Match with the real world | 3 | Mostly plain language. A few leaks: "agy" (a process name), "#1" on every lone session, "cache warm 4:32", and "780m" instead of "13h". | FL4, FL5, FL16, FL28 → 4 |
| 3 | User control and freedom | 3 | Back, Esc and two-step allow are good. Exceptions: the trash on a row has no undo and suggests the agent will be killed, and a failed reply throws the typed text away. | FL10, FL47 → 4 |
| 4 | Consistency and standards | 2 | Too many local dialects. There are two naming schemes (strip vs list/headline), three key-hint looks, two caption styles in one strip, three body sizes in Dispatch, a 6pt extra inset on Dispatch, a round "checkbox", and a missing assistant bullet. | FL3, FL5, FL7, FL11, FL15, FL20, FL35, FL36, FL37, FL38, FL52 → 3 |
| 5 | Error prevention | 3 | Hold to allow and two-click allow are exemplary. Agent-supplied option labels go through Markdown, and the trash glyph is ambiguous. | FL10, FL25 → 4 |
| 6 | Recognition rather than recall | 3 | A danger request hides its only way to the terminal (⌘J). The pace tick, ⌘R and the `> agent` token are learn-by-accident. | FL22, FL33, FL45, FL49 → 4 |
| 7 | Flexibility and efficiency | 3 | Strong accelerators: ⇧⌘↩, ⌘↩, ⌘⌫, number keys, next-waiting, ⌘J, ⌘R. Most stay invisible unless "Show keys on request cards" is on, and creature selection has no focus mark. | FL17, FL22 → 4 |
| 8 | Aesthetic and minimalist design | 3 | The night field is calm, but: "needs you" is said three to four times on Fleet; three trash icons sit on a glance surface; the working line runs three animations at once; and filled red, lime and well capsules break the no-card rule. | FL2, FL10, FL50, FL58, FL61, FL63 → 4 |
| 9 | Recognise and recover from errors | 2 | The question card handles "Couldn't send" well. A failed reply is silent and loses the text, and an empty usage bar gives no reason. | FL31, FL47 → 3 |
| 10 | Help and documentation | 3 | Good empty state ("Set up hooks"), tooltips on most icons, and Dispatch's opens-note. But the disabled Start agent explains itself only in a tooltip, and the pace tick has no explanation. | FL33, FL43 → 4 |

**Total: 27 / 40.**

## 2. Design-specificity verdict

This is clearly authored for this product, not generic:
- The flock strip, the raised and bobbing needs-you creature, the time capsule whose length is time, the amber rule standing in for a card, and Hold to allow do not appear in any template.
- The session list, usage footer and Dispatch form are where it drifts toward generic dev-tool UI. There you find a trash icon per row, a Title Case "Claude Usage" progress bar, and a radio-looking checkbox under kicker-labelled dropdowns.
- The identity is strongest where state is carried by the creature, and weakest where text has to carry it. The type system (kicker, machine, headline) is sound, but it is applied with local exceptions (16pt row heads, 11pt body, mono prose), and those exceptions are what makes it feel less than architected.

## 3. Strengths to keep

1. **The permission request as a 2pt amber rule with a mono command hero.** It drops the card entirely and puts the command first.
   - Hold to allow (0.6s, read from the hardware so it fails closed), the two-click fallback for Reduce Motion and VoiceOver, and never promising ⌘↩ on danger add up to best-in-class approval safety (`QuestionPromptView.swift:535-571`).
   - Keep it exactly as is, and fix only its fade (FL1).
2. **The flock strip.**
   - Needs-you leads, is bigger, raised and badged. Names show only when there is more than one session. Paging pulls the last page back so it is always full, and an amber ring marks a hidden page that holds a needs-you creature (`FlockStrip.swift:405-420`).
   - The VoiceOver label carries mood, duration, helpers and plan step (`FlockStrip.swift:644-666`).
3. **Approve N read-only with ⇧⌘↩ in the masthead.** It is a real bulk action for the agent-heavy user, and it is absent when there is nothing to approve. Keep the behaviour; only align its key hint (FL20).

## 4. Top issues

1. **The danger reason on a permission request is faded out (FL1, P1).**
   - The pending card is inside the feed's ScrollView, so it is auto-scrolled and comes to rest under the 16pt top-edge mask.
   - On `panel-session.png` the amber rule visibly grades in from black, and "PERMISSION REQUEST · BASH" and "Drops SQL table" render at roughly half contrast. These are the safety-critical words on the most dangerous screen in the app.
   - Fix: pin the request below the scrolling feed.
2. **The needs-you caption truncates to "NEEDS Y…" and the wait time is never shown (FL2, FL3, P1).**
   - The strip's status line is an uppercase, tracked kicker. In a column of about 63pt of text (378pt ÷ 5 columns − 12pt padding), "NEEDS YOU" needs about 67pt.
   - So the one caption that matters is clipped in every multi-agent state, and the "· 3m" wait that the code computes (`FlockStrip.swift:469`) can never fit.
   - The amber name and the raised creature already say "needs you". The caption should carry the wait.
3. **Session naming is inconsistent (FL5, FL19).**
   - The strip says "lazynotch". The list and headline say "lazynotch #1" and "db-tools #1" even when no other session shares the name.
   - Meanwhile two different agents both read "lazynotch" in the strip, because the shared-name check ignores hookless agents.
4. **Text-carried state silently loses its intended ink (FL8, FL9).**
   - `panelMachineText()` sets its own `foregroundStyle`, so the `.foregroundColor` after it in `SessionRowView` is dead.
   - The needs-you ask is meant to be amber and the activity preview is meant to be dimmed. Both render in Mist Ink, so row 1's ask, row 2's path and row 3's "Read" all have the same weight.
5. **Dispatch drifts off the panel grid (FL35 to FL39, FL46).**
   - The page is inset 6pt more than every other page.
   - The checkbox is drawn as a circle (a 6pt radius on a 12pt square).
   - The dropdown chips are 22pt tall.
   - Body text cycles through 10, 11 and 12pt.

## 5. Persona red flags

**Alex, the impatient power user**
- ⌘↩ on a danger request does nothing visible. Only VoiceOver hears why (FL21).
- ⌘J, ⌘R and the number keys are invisible by default. Danger requests suppress even the hints line (FL22, FL49).
- Choosing a Dispatch folder needs a popover, while the profile uses a different menu control (FL42). The two side-by-side dropdowns behave differently.
- The working line shimmers, cycles a glyph at 6.7Hz and pulses dots at the same time, which is distracting at the edge of vision while working elsewhere (FL50).

**Sam, accessibility-dependent**
- The creature buttons, session rows, row trash, page dots and service lights use `.plain`. There is no keyboard focus mark even though arrow keys move the selection (FL12, FL17, FL64).
- Several hit targets are under 24pt: page dots 14×20 (FL18), Dispatch chips 22pt (FL39), signal dismiss 20pt (FL62), "Show both" about 23pt (FL60), service lights about 13pt (FL64).
- The danger reason is faded below 4.5:1 by the scroll mask (FL1).
- After ⇧⌘↩ approves N requests, nothing is announced (FL27).

**Agent-heavy dev glancing mid-task (from PRODUCT.md)**
- Glancing at five amber creatures, they cannot tell who has waited longest: every caption reads "NEEDS Y…" (FL2).
- The footer says "Session resets in 3h 38m · Antigravity session at 95%" beside a lime "16%". Which provider is at 16%? (FL28)
- "Read" under a resting agent reads like it is still reading (FL13).
- Three trash icons sit at 35% on every glance (FL10).

## 6. Findings

| ID | P | Kind | H | Shot | Source | What is wrong | Fix |
|---|---|---|---|---|---|---|---|
| FL1 | P1 | Polish | 1 | panel-session | Views/Fleet/SessionFeedView.swift:128 | The pending request is inside the feed ScrollView (`:109-113`) and auto-scrolls (`:253-258`) into the 16pt top fade. The kicker, the danger reason "Drops SQL table" and the top of the amber rule render at about half contrast. | Move `questionCard(questions)` and `waitingFooter` out of the ScrollView to directly after it (after `:162`), so the request is pinned and never masked. The feed above keeps its fade. |
| FL2 | P1 | Polish | 1 | panel-fleet, panel-session | Views/Fleet/FlockStrip.swift:586 | The needs-you caption truncates to "NEEDS Y…": about 63pt of text width (75.6pt column − 2×6pt padding at `:595`) against about 67pt for tracked uppercase "NEEDS YOU". The wait duration computed at `:469` is never visible. | When `showsNames && mood == .needsYou`, set the caption to the wait alone ("3m", or "now" under a minute), because the amber name and the raised creature already say needs you. Keep "needs you · 3m" for a lone creature, whose column is 96pt. |
| FL3 | P2 | Polish | 4 | panel-fleet | Views/Fleet/FlockStrip.swift:586 | The status line is `PanelKickerLine`: semibold, uppercase, tracked ("BUSY", "RESTING"). DESIGN.md's Caption role for "busy · 12m" is 400, 10pt, tabular and sentence case. The kicker style costs about 15% width in a 63pt column. | Use the Caption role: `.panelFont(size: 10)` plus `.monospacedDigit()`, sentence case, Mist Ink. Keep `PanelKickerLine` for kickers only. |
| FL4 | P2 | Polish | 2 | source | Views/Fleet/FlockStrip.swift:676 | The caption duration allows `[.minutes]` only, so a 13-hour session reads "780m" (DESIGN shows "13h"). | Use `allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 1`, matching `SessionFeedHeader` at `SessionFeedView.swift:286`. |
| FL5 | P2 | Polish | 4 | panel-fleet, panel-session | Services/SessionStore.swift:324 | `displaySessionLabel` always appends "#N", so lone sessions read "lazynotch #1" and "db-tools #1" in the list and headline while the strip says "lazynotch". | Number only when another session shares the name, the rule `shortLabel` already uses (`:331-336`), so the list, headline and strip agree. |
| FL6 | P3 | Polish | 8 | panel-session | Views/Fleet/SessionFeedView.swift:288 | The kicker "CLAUDE · DB-TOOLS · 0m" repeats the project, which the headline "db-tools" states directly below. This breaks the DESIGN Don't on eyebrows that restate the headline. | Build the head from `provider.displayName` only, giving "CLAUDE · 0m". Add `projectName` only when the headline is a custom session name that doesn't contain it. |
| FL7 | P2 | Polish | 4 | panel-fleet | Views/SessionRowView.swift:29 | The lead row's name is 16pt semibold and the others are 12pt. 16 is not a role in the type scale, and 12 is not the Title role. | Set every row name in the Title role, 13pt semibold. The lead row is already marked by its own NEEDS YOU line and ask. |
| FL8 | P2 | Question | 4 | panel-fleet | Views/SessionRowView.swift:57 | `.foregroundColor(PetMood.needsYou.inkColor)` comes after `.panelMachineText()`, whose inner `foregroundStyle` wins. The needs-you ask ("xcodebuild test -scheme lazynotch") renders in Mist Ink, not the amber the code intends. | Owner decides: either amber (move the colour inside by giving `panelMachineText` an ink parameter), or delete the dead modifier. Colour change, so this is a Question. |
| FL9 | P2 | Question | 4 | panel-fleet | Views/SessionRowView.swift:67 | Same override: the activity preview is meant to be `dimmedText` but renders Mist, so the prompt, preview and ask lines all carry equal weight. | Owner decides between Dusk Slate Text (as coded) and deleting the dead modifier. |
| FL10 | P2 | Polish | 5 | panel-fleet | Views/SessionRowView.swift:88 | A trash glyph sits on every row at 35% opacity (`:91`). It is constant noise on a glance surface, and "trash" suggests deleting or killing the agent when the action only dismisses it from Notchfly. There is no undo. | Opacity 0 unless the row is hovered or selected (keep the accessibility action at `:85`). Use the `xmark` symbol. Set the help text to "Dismiss from Notchfly (the agent keeps running)". |
| FL11 | P2 | Polish | 4 | panel-fleet | Views/SessionRowView.swift:100 | The row's 8pt horizontal padding pushes row content to 120pt while the strip, footer and headline start at 111pt. | Add `.padding(.horizontal, -8 * panelScale)` on the `SessionListView` VStack, so text aligns to the 12pt margin and the hover well bleeds into the gutter. This is the trick `ApproveAllSafeButton.swift:39` already uses. |
| FL12 | P3 | Polish | 4 | source | Views/SessionRowView.swift:82 | The row and trash buttons (`:95`) use `.plain`: no press squash and no keyboard focus underline. | `.buttonStyle(PressableButtonStyle())` on both. |
| FL13 | P3 | Polish | 1 | panel-fleet | Models/SessionData.swift:163 | The preview falls back to the bare tool name ("Read" under a resting agent), which reads as still in progress and names no target. | When `description` is nil, use "Last: \(tool)". Prefer the description, which already holds the path. |
| FL14 | P3 | Polish | 4 | source | Models/SessionData.swift:166 | The assistant-message preview is cut at 50 characters with no ellipsis, then set in SF Mono by `SessionRowView.swift:66`. That is prose in the machine role. | Append "…" when cut. In the row, set message previews at body-secondary 12pt rounded and keep mono for tool descriptions. |
| FL15 | P2 | Polish | 4 | panel-fleet | Views/Fleet/FlockStrip.swift:576 | Hookless columns show a lowercase 10pt regular caption with an icon ("⊘ agy") beside hooked columns in uppercase tracked kickers ("BUSY"). Two caption styles and two meanings (agent vs mood) share one baseline. | One Caption role for both (FL3). Hookless reads "<Agent> · <mood>", for example "Antigravity · busy". |
| FL16 | P3 | Polish | 2 | panel-fleet | Views/Fleet/FlockRoster.swift:176 | The caption falls back to `agent.kind`, the raw process name "agy". | Map it to the provider's display name ("Antigravity") before falling back to the raw kind. |
| FL17 | P3 | Polish | 4 | source | Views/Fleet/FlockStrip.swift:608 | The creature button uses `.plain`. Arrow keys can move the selection (`:393`), but there is no focus mark and no press feedback. | `.buttonStyle(PressableButtonStyle())`. Its focus underline sits under the name well. |
| FL18 | P3 | Polish | 4 | panel-fleet | Views/Fleet/FlockStrip.swift:135 | The page-dot hit area is 14×20pt, below the 24pt minimum. | Frame each dot button at 24×24pt and add `.padding(.horizontal, -5 * panelScale)` so the visual pitch stays 14pt, mirroring the vertical trick at `:145`. |
| FL19 | P3 | Polish | 4 | panel-fleet | Services/SessionStore.swift:333 | `shortLabel` checks only hooked sessions for a shared name, so the hooked "lazynotch" and the hookless "lazynotch" both read "lazynotch" in the strip. | Number the titles across all `FlockMember`s in `FlockRoster` (the same set `MonogramLabel.numbers` uses at `FlockStrip.swift:459`). |
| FL20 | P2 | Polish | 4 | panel-session | UI/QuestionOptionRow.swift:28 | There are three key-hint looks. Yes/No hints ("⌘⌫") are plain 10pt text, the hints line uses `KeyCap` (`QuestionPromptView.swift:193`), and Approve all uses its own tinted chip (`ApproveAllSafeButton.swift:17-28`). | Render the ⌘↩ and ⌘⌫ hints with `KeyCap`. Keep "Hold to allow" as text, since it is an instruction, not a key. |
| FL21 | P2 | Polish | 1 | source | UI/QuestionPromptView.swift:161 | ⌘↩ on a danger request posts only a VoiceOver announcement (`:162-164`). Sighted keyboard users see nothing happen. | Also shake the Yes row's "Hold to allow" hint (reuse `QuestionHintShake`) and arm the two-click path (`confirmTwice(index)`), so a second ⌘↩ within 3s allows. |
| FL22 | P2 | Polish | 6 | panel-session | UI/QuestionPromptView.swift:179 | `showsKeyHints` is false for danger requests and off by default otherwise. The riskiest request has no visible way to inspect the context in the terminal. | Add a quiet text action, `PanelTextAction("Open terminal", role: .quiet, size: .small)` with a `KeyCap("⌘J")`, as the third item on the options row of every permission request. |
| FL23 | P3 | Polish | 1 | source | UI/QuestionPromptView.swift:245 | The danger reason is `lineLimit(1)` with tail truncation, so a long reason loses its meaning. | `lineLimit(2)` with `.fixedSize(horizontal: false, vertical: true)`, aligned trailing under the kicker row. |
| FL24 | P3 | Polish | 4 | source | UI/QuestionPromptView.swift:360 | Option buttons use `.plain` with a 0.7-opacity press (`:482`), unlike every other action (`PressableButtonStyle`: 0.97 scale and focus underline). | `.buttonStyle(PressableButtonStyle())` and remove `.opacity(isPressed ? 0.7 : 1)`. |
| FL25 | P3 | Polish | 5 | source | UI/QuestionOptionRow.swift:26 | `LocalizedStringKey(title)` runs agent-supplied option labels through Markdown and catalogue lookup, so `*`, `_` and backticks in an option are restyled or dropped. | Pass the label as verbatim text (`Text(verbatim:)`). Add a `verbatim` initialiser to `PanelTextActionLabel`. |
| FL26 | P3 | Question | 4 | panel-session | UI/QuestionPromptView.swift:479 | "Yes" takes the needs-you amber on a danger request while its reason is Fault Red, so the allow action looks the same at every risk level. | Owner decides whether danger's Yes stays amber or takes another ink. No change without approval. |
| FL27 | P3 | Polish | 1 | source | Views/Components/ApproveAllSafeButton.swift:32 | Bulk approve gives a haptic only. VoiceOver hears nothing, and the button just disappears. | After approving, post `AccessibilityNotification.Announcement("Approved \(approved) read-only requests")`. |
| FL28 | P2 | Polish | 2 | panel-fleet | Views/SharedUsageBarState.swift:209 | The provider is named only when sessions mix providers. The footer reads "Session resets in 3h 38m • Antigravity session at 95%" with a lime "16%", which leaves no way to tell whose 16% it is. | Also name the provider whenever `tightestWindowNote` is shown: "Claude session resets in 3h 38m · Antigravity at 95%". |
| FL29 | P3 | Polish | 4 | panel-fleet | Views/UsageBarView.swift:225 | The note uses a "•" separator. Kickers, guide words and captions use " · ". | Use `" · \(statusMessage)"`, and the same at `:231`. |
| FL30 | P3 | Polish | 4 | panel-fleet | Views/UsageBarView.swift:226 | One line mixes 11pt medium (`:221`) and 10pt regular (`:226`, `:232`). | Set the note at 11pt medium like the reset label. |
| FL31 | P2 | Polish | 1 | panel-session | Views/UsageBarView.swift:286 | With no usage data, the footer shows the label "Claude Usage" over an empty track with no percentage and no reason. | When `usage == nil && !isLoading && error == nil`, hide the track and show "Claude usage shows after its first reply" at 11pt Mist. |
| FL32 | P3 | Polish | 4 | panel-session | Views/SharedUsageBarState.swift:53 | "\(provider) Usage" is Title Case. The rest of the panel uses sentence case. | `"\(provider.displayName) usage"`. Do the same for "Extra Usage" at `UsageBarView.swift:260`. |
| FL33 | P3 | Polish | 6 | panel-fleet | Views/UsageBarView.swift:298 | The pace tick (`:341-346`) has no visible meaning. The help text says only "Open usage". | Help text: `"Open usage · " + paceMarkAccessibilityValue` when a pace mark exists. |
| FL34 | P3 | Polish | 4 | source | Views/UsageBarView.swift:207 | Unscaled constants (`spacing: 6`, `.padding(.top, 5)` at `:289`, `.frame(height: 4)` at `:360`) don't follow `panelScale`, unlike the rest of the Fleet page. | Multiply each by `panelScale`. |
| FL35 | P2 | Polish | 4 | panel-dispatch | Ask/AskView.swift:109 | The masthead adds an unscaled 6pt inset on top of `auxPageContent`'s 12pt. The Dispatch headline starts at 117pt against 111pt on Fleet. | Remove `.padding(.horizontal, 6)`. Coordinate with RS, who shares this file. |
| FL36 | P2 | Polish | 4 | panel-dispatch | Ask/AskView.swift:204 | The prompt line carries the same extra 6pt inset. | Remove `.padding(.horizontal, 6)`. |
| FL37 | P2 | Polish | 4 | panel-dispatch | Ask/AskView.swift:73 | `DispatchControls` carries the same extra 6pt inset, so "Start agent" ends 6pt short of the right margin. | Remove `.padding(.horizontal, 6)`. |
| FL38 | P2 | Polish | 4 | panel-dispatch | Views/DispatchView.swift:138 | The checkbox has a 6pt radius on a 12pt square, which draws a circle. "Use a new git worktree" reads as a radio button. | `themedRadius(3 * panelScale)`. |
| FL39 | P2 | Polish | 4 | panel-dispatch | Views/DispatchView.swift:182 | The Folder and Profile chips are 22pt tall, below the 24pt minimum. | `.frame(height: 24 * panelScale)`. |
| FL40 | P3 | Question | 4 | source | Views/DispatchView.swift:58 | The worktree note promises the branch "notchdeck/<slug>" under the old product name, and hard-codes the prefix separately from `MergeGuard.swift:430`. | Polish: one `MergeGuard.branchPrefix` constant read by both. Question: whether to rename it to "notchfly/" (existing branches and muscle memory). |
| FL41 | P3 | Polish | 4 | source | Views/DispatchView.swift:44 | Prose notes ("This folder isn't in a git repository.") are set by `panelMachineText` in SF Mono. | Body-secondary 12pt rounded, Mist Ink. Keep mono only for the folder and branch tokens. |
| FL42 | P3 | Polish | 4 | source | Views/DispatchView.swift:18 | Profile is a `Menu`. Folder, beside it, is a popover of 24pt rows (`:209`). Two dropdown behaviours sit side by side. | Show the Profile choices in the same popover with `FolderRow`-style 24pt rows. |
| FL43 | P3 | Polish | 10 | panel-dispatch | Views/DispatchView.swift:85 | "Start agent" is dimmed. The reason (choose a folder) appears only in a tooltip until the user types. | When `directory == nil`, show "Choose a folder" in the status line regardless of task text. Keep the opens-note beneath it. |
| FL44 | P3 | Polish | 8 | panel-dispatch | Views/DispatchStore.swift:29 | The opens-note wraps and leaves "the task." orphaned on line 2. | Copy: "Opens a Herdr tab in the folder and starts Claude with your task." (and the same for tmux at `:30`). It fits one line at 10pt. |
| FL45 | P3 | Polish | 6 | panel-dispatch | Ask/AskView.swift:215 | The lime `> agent` token is a hidden button back to Rewrite. It duplicates the Rewrite/Dispatch switch beside the headline. | Make the token plain text. The switch is the one control. |
| FL46 | P3 | Polish | 4 | panel-dispatch | Views/DispatchView.swift:38 | Body text in Dispatch uses three sizes: the prompt at 12pt (`AskView.swift:185`), the toggle and status at 11pt (`:38`, `:75`, `:87`), and the note at 10pt (`:91`). | Set the toggle and status lines at 12pt (body-secondary). Keep 10pt only for the opens-note caption. |
| FL47 | P2 | Polish | 9 | source | Views/AgentReplyField.swift:40 | The field clears before delivery. `TerminalBackends.reply` (`Services/TerminalBackends.swift:433-448`) drops failures silently, so a failed reply loses the typed text with no message. | Make `reply` return success. Clear only on success. On failure keep the text and show "Couldn't send. Open the terminal (⌘J)." at 10pt Mist under the field, the copy from `QuestionPromptView.swift:111`. |
| FL48 | P3 | Polish | 4 | source | Views/AgentReplyField.swift:13 | The placeholder uses `TextField(prompt:)`, which AppKit paints in its own grey (as `AskView.swift:188` notes). That breaks the Night Ink rule. | Use the overlay placeholder pattern from `AskView.swift:189-198`. |
| FL49 | P3 | Polish | 6 | source | Views/AgentReplyField.swift:13 | ⌘R focuses this field (`NotchPanel.swift:196`), but nothing says so. | When `AppSettings.showKeysOnRequestCards()` is on, show a trailing `KeyCap("⌘R")` while the field is empty. |
| FL50 | P3 | Polish | 8 | source | UI/WorkingIndicatorView.swift:17 | Three motions run on one line: the glyph cycles every 0.15s (`:18`), the dots every 0.4s, and a shimmer sweeps every 3.5s (`:46`). That is busy for a "quiet until it matters" surface. | Keep the shimmer. Hold the glyph on "✳" and the dots on "…". |
| FL51 | P3 | Polish | 4 | source | UI/WorkingIndicatorView.swift:40 | `HStack(spacing: 3)` and `.frame(width: 14)` (`:44`) are unscaled, and the glyph is 14pt bold, which is off the type scale. | `3 * panelScale` and `14 * panelScale`, glyph at 12pt semibold to match the text. |
| FL52 | P2 | Polish | 4 | source | UI/AssistantTextRowView.swift:58 | The slate bullet is drawn only on Neo Mirai. In every other pack, assistant text starts 13pt left of the tool names (bullet 5pt + 8pt gap), although DESIGN says "Assistant messages keep a slate circle". | Draw the 5pt `NightPalette.slate` circle in all packs, with the same 8pt gap as `ActivityRowView.swift:24`. |
| FL53 | P3 | Polish | 4 | source | UI/ActivityRowView.swift:69 | The tool name is an uppercase 10pt kicker. DESIGN's Feed Rows specify the Title role (600, 13pt) for tool names, and Body Secondary for "Failed" (`:83`). | Either set `.panelFont(size: 13, weight: .semibold)` for the name and 12pt for "Failed", or update DESIGN.md. Pick one; the two disagree today. |
| FL54 | P3 | Polish | 4 | source | UI/ActivityRowView.swift:38 | The description indent `5 + 8 * panelScale` mixes an unscaled and a scaled value, so it drifts off the tool name when the panel is enlarged. | `(5 + 8) * panelScale`. |
| FL55 | P3 | Polish | 6 | source | UI/UserPromptBubbleView.swift:90 | The prompt expands on tap with no affordance. Assistant rows show a rotating chevron (`AssistantTextRowView.swift:80`). | Show the same 12pt Mist chevron trailing when the prompt is truncated. |
| FL56 | P3 | Question | 2 | source | Views/Fleet/SessionFeedView.swift:350 | The header ticks "cache warm 4:32" every second (jargon), and turns lime under 60s (`:352`), so the alive colour is used as a warning. | Owner decides whether this should stay. If it stays: show it only under 60s as "Cache cools in 0:42" in Mist. |
| FL57 | P3 | Polish | 4 | source | Views/HooklessAgentDetailView.swift:74 | The hookless header kicker is the raw kind ("AGY") with no time. The uptime moves to the meta row in SF Mono (`:93`). The hooked header puts both in one `PanelKickerLine`. | Use `PanelKickerLine(head: displayName, detail: " · " + uptime)` like `SessionFeedView.swift:288`, and drop the mono uptime. |
| FL58 | P2 | Question | 8 | source | Views/Fleet/CollisionBanner.swift:56 | The collision banner is a 12% red-filled rounded rectangle: a card between panel content, against the DESIGN Don't. | Proposal: drop the fill and keep the red link glyph and text on the ground. It removes a colour fill, so the owner decides. |
| FL59 | P3 | Polish | 4 | source | Views/Fleet/CollisionBanner.swift:19 | `HStack(spacing: 6)` is unscaled. | `6 * panelScale`. |
| FL60 | P3 | Polish | 4 | source | Views/Fleet/CollisionBanner.swift:37 | "Show both" is `.tiny` (10pt). A 13pt line plus 10pt of widened hit area gives about 23pt, below 24. | `size: .small` (11pt), which reaches 24pt or more. |
| FL61 | P3 | Question | 8 | source | Services/SignalStore.swift:94 | Signal pills are well-filled capsules with a coloured status dot (`:81`). That is a card plus a dot, against two DESIGN rules. | Proposal: plain text rows with the link glyph, no fill. Fill removal, so the owner decides. |
| FL62 | P3 | Polish | 4 | source | Services/SignalStore.swift:87 | The dismiss target is 20×20pt. | `.frame(width: 24 * panelScale, height: 24 * panelScale)`. |
| FL63 | P3 | Question | 8 | source | Services/QuietFocus.swift:136 | The Quiet Focus pill is a well-filled capsule. DESIGN describes it as a line ("Focus · 3 finished"). | Proposal: drop the fill and keep the text and resting creatures. Owner decides. |
| FL64 | P3 | Polish | 4 | source | Views/LocalServiceLightsView.swift:35 | Service lights use `.plain` with about a 13pt-tall hit area and no focus mark. | `.frame(minHeight: 24 * panelScale)` on the label and `PressableButtonStyle()`. |
| FL65 | P3 | Polish | 4 | source | Views/LocalServiceLightsView.swift:19 | `.padding(.horizontal, 12)` and `.padding(.bottom, 4)` are unscaled, unlike the siblings in `ExpandedPanelView`. | Use the `* panelScale` forms. |

## 7. Provocative questions

1. **Does Fleet need both the strip and the session list?**
   - With two or more sessions, Fleet shows every agent twice: the strip names and moods, and then a list of the same names, moods and previews.
   - What if the strip were the only index, and the space below always showed the selected (or leading needs-you) agent's feed?
2. **Should the needs-you caption become a clock?**
   - The amber name, the raised and bobbing creature, and the headline already say "needs you".
   - If the caption read only the wait ("4m") and turned into the sort key, the eye would find the longest-blocked agent at a glance.
3. **Is Dispatch a page or a sentence?**
   - Half the Dispatch panel is empty. The task lives on one line, and folder and profile are two chips.
   - Should Dispatch fill that space with the agents it started (hatched creatures, with their launch lines), so the page also answers "did my last dispatch land?"
4. **Should a danger request ever look like a safe one?**
   - Today read-only, review and danger requests share the same amber Yes and the same layout. Only a 10pt label in the corner differs.
   - Should danger change the hero itself, for example by underlining the destructive token in the command, rather than adding a label?

## Out of scope, noticed
- The header buttons (bell, pin, gear, close, back) sit in filled circular wells, and the close button's well is lighter than the others. That reads as chrome wells against "no wells". Owner: the shared header.
- The comment at `NotchPanel.swift:162` says "two or more read-only requests", but the condition fires for one or more.
- `panel-dispatch.png`: the main tab reads "Rewrite" while the page headline says "Dispatch an agent". Owner: tab row and RS.
