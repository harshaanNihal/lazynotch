# ST · Settings and first run: design review

**Scope:** the Settings index and its pages (General, Appearance, Alerts, Local services, Approvals, What Notchfly touches, the Claude account page and the inline Providers list), plus where Theme sits in Settings navigation and first-run Setup.

**Capture gaps:**
- `night/setup.png` holds no Notchfly panel, only a browser window, so the capture failed. Every Setup finding below comes from source (`Shot: source`).
- `night/panel-settings-privacy.png` was captured over a different desktop, but the panel itself rendered correctly.
- Shots are 1200px for 600pt (2x), so pixel offsets below are halved into points. Every source path is relative to `/Users/you/workspace/lazynotch/lazynotch/lazynotch/`.

---

## 1. Nielsen scores (Settings and Setup only)

| # | Heuristic | Score | Key issue | Findings that earn the next point |
|---|-----------|-------|-----------|-----------------------------------|
| 1 | Visibility of system status | 2 | Setup's Codex step never turns Done. The hook preview you consent to is clipped. The Claude account page has no title. Rows are sliced at the scroll edges. | ST2, ST3, ST15, ST17, ST18 → 3 |
| 2 | Match with the real world | 3 | Labels that describe the app instead of the user's task: the "Notchfly" group, the "Status" group, "request cards", and an "Approvals" page that is really a log. "Needs review" next to "Allowed" reads as a contradiction. | ST38, ST12, ST20, ST50, ST41 → 4 |
| 3 | User control and freedom | 2 | Esc from any depth closes the whole panel and forgets the page. There is no Back key. After "Skip for now", Setup never comes back and doesn't say where to go instead. | ST16, ST6 → 3 |
| 4 | Consistency and standards | 2 | Segmented controls, hints and child rows sit on three different indents. The same switch has two names on two pages. Reconnect is the only pill. The two Preview actions use different roles. | ST24, ST28, ST31, ST67, ST25, ST27 → 3 |
| 5 | Error prevention | 3 | Good confirmations for Remove all hooks and Uninstall, plus a shortcut-conflict check. But Connect works with nothing selected, and the destructive action is the first thing on the Privacy page. | ST4, ST34 → 4 |
| 6 | Recognition rather than recall | 3 | Live previews are excellent, but the notch preview sits far from the notch settings, and Sections is buried in a 20-row General page. | ST55, ST54 → 4 |
| 7 | Flexibility and efficiency | 2 | The shortcut recorders are solid. Setup has no Return default, Back has no key, and Codex users get no one-click path in Setup. | ST1, ST16, ST10 → 3 |
| 8 | Aesthetic and minimalist design | 3 | The calm night kit is kept. Noise comes from an unlabelled tab-row preview in Privacy, sentence-length titles, a red action at the top, and hard-cut scroll edges. | ST30, ST33, ST17, ST18 → 4 |
| 9 | Error recognition and recovery | 3 | The Codex readiness messages name the cause and the next step. The Terminal-launch failure offers a fallback. Hook health uses a pill where a text action belongs. | ST67, ST2 → 4 |
| 10 | Help and documentation | 3 | Inline hints, the Privacy ledger and the panel-keys list are good. Skip gives no pointer, and the "Main usage bar" setting is unexplained. | ST6, ST57 → 4 |

**Total: 26 / 40.** Cognitive load: 3 of 8 checklist items fail (chunking on General and Privacy, minimal choices on the expanded edge glow, working memory where the preview is scrolled away from its settings). That is a moderate load.

## 2. Design-specificity verdict

Settings is clearly authored for this product, not a stock preferences sheet:
- The "What Notchfly touches" ledger shows live receipts: counts in memory, the last contact per host, and the exact files written.
- A closed-notch preview and a section-deck preview show where each change lands.
- Setup shows the literal JSON it will write, then wakes a creature when a real test event arrives through the socket.

These are product-specific ideas, and they fit the "quiet until it matters" principle. Where it slips into generic, and sometimes sloppy, territory is the craft layer: three indent systems, hard-clipped scroll edges, a red pill, and duplicated switches with different names. The identity is right; the grid is not yet strict enough for the "Apple menu-bar extra" bar.

## 3. Strengths to keep

1. **The Privacy ledger with receipts** (`PrivacySettingsView.swift:122-128, 330-345`): "1 in memory", per-host last-contact times, and confirmation before every write. It is rare honesty. Keep it exactly as a ledger.
2. **Previews in context**:
   - `ClosedNotchPreview` reuses the real ear pieces.
   - `SectionDeckPreview` in General > Sections deals tabs in and out.
   - The edge glow previews on every change, debounced (`EdgeGlowSettingsView.swift:154`).

   Settings show their result, not just their value.
3. **Setup that proves itself**: the agent rows show "Show changes" with the exact fragment, and the test fires the installed hook and waits for the event (`SetupView.swift:489-518`). The connected flock wakes per provider. Keep the shared kit (`SettingsRowView`, `SettingsToggleRow`, `SegmentedChoice`), which also centralises VoiceOver values.

## 4. Top issues

1. **No single grid.** Look at the left edges of General, Appearance, Alerts, Privacy and Approvals:
   - Segmented choices start at the row edge almost everywhere, but at the title column in General's Keyboard focus (+28pt).
   - Hints sit at the title column (`SettingsHint`), at the row edge (`SegmentedChoice` hint, edge glow hints), or under the chevron.
   - Child rows indent 12pt (mascots) or 0pt (Remind after, double-tap key).
   - Privacy's "Adds hooks to" title is about 4.5pt left of every other title.
   - The second line of an Approvals row ignores the chevron.

   Fix: one rule. Everything under a row's title, including controls, hints and children, aligns to `SettingsRowView.titleInset`. (ST24 to ST29)
2. **Scroll edges slice content.** The index cuts the Usage row through its glyphs above the footer. Appearance, Alerts and Privacy each cut a row in half at the bottom, and content slides under the headline with a hard edge. Usage detail already solved this with a gradient mask (`UsageDetailView.swift:500-507`); reuse it. (ST17, ST18)
3. **Location and escape.**
   - The Theme page says "NOTCHFLY" above its title, but it lives under Appearance.
   - The Claude account page has no title at all.
   - Esc from three levels deep closes the panel and resets the path.
   - Nothing on the keyboard goes Back. (ST11, ST15, ST16)
4. **First run for Codex users is weaker than Settings.**
   - Setup's Codex step is one sentence with no Open in Terminal, Copy or Check again, though Settings has all three.
   - The step is hard-coded "To do".
   - The hook-preview box clips its JSON vertically.
   - Connect succeeds with nothing selected and marks step 1 Done.
   - The five section switches sit unlabelled under the agent list. (ST1 to ST5)
5. **The Privacy page argues with itself.**
   - Four switches duplicate General > Sections under different names.
   - The titles are 2 to 3 line sentences.
   - An unlabelled tab-row preview floats mid-list.
   - The red "Remove all hooks" is the first control on the page. (ST30, ST31, ST33, ST34)

## 5. Persona red flags

**Jordan, confused first-timer (Setup, then Settings)**
- Below the agent list are five switches ("Day · calendar & focus", …) with no heading, indented as part of "1 Connect your agents". Jordan reads them as more agents (ST5).
- With no agent CLI installed, Connect still works and step 1 says "Done" over an empty flock (ST4).
- The Codex step says "Open Codex in Terminal, approve all 3 Notchfly hooks…", with no button and no completion (ST1, ST2).
- "Skip for now" switches every hook off and never says where to come back; Setup never reappears (ST6).
- In Settings every group is labelled "NOTCHFLY", which tells Jordan nothing (ST12). On Approvals, "Needs review · Allowed" looks like an unresolved request (ST38).

**Alex, impatient power user**
- Esc on Settings > Appearance > Theme closes the panel and loses the place. ⌘[ does nothing (ST16).
- Setup has no Return to Connect or Done (ST10).
- Providers expands inline into accounts, health rows and a three-step Codex block on the index, rather than pushing a page (ST19).
- General has "Keyboard shortcuts" twice, and the reference list writes "⌘ ↩" while the recorders write "⌥⌘N" (ST47, ST53).
- The shortcut reset target is 20pt (ST51).

**Agent-heavy dev glancing mid-task (PRODUCT.md)**
- They open Settings to silence a noisy alert. With edge glow on, Alerts grows to more than 15 controls, and the "Preview as" row sits above the triggers it previews (ST60).
- If they press Esc to get back to work, the next visit starts again at the index (ST16).
- A broken hook shows a filled red "Reconnect" pill. It is the loudest element in Settings, styled unlike every other action (ST67).

## 6. Findings

| ID | P | Kind | H | Shot | Source | What is wrong | Fix |
|----|---|------|---|------|--------|---------------|-----|
| ST1 | P1 | Polish | 7 | source | `Views/SetupView.swift:331-339` | Setup's "Approve Codex hooks" step is one sentence plus a mono string. "Open in Terminal", "Copy command" and "Check again" exist only in Settings (`Views/CodexHookSetupView.swift:49-66`), so a first-run Codex user must leave the panel and type commands by hand. | Replace lines 333-338 with `CodexHookSetupView(setup:isChecking:hasSession:recheck:)`, fed by the same `CodexHookStatusService.check` task that `PanelSettingsView.swift:584-605` runs. |
| ST2 | P2 | Polish | 1 | source | `Views/SetupView.swift:332` | The Codex step is `isDone: false`, so it reads "To do" for ever, even after Codex events arrive. | `isDone: setup.isAwake(.codex)` (`Services/SetupState.swift:27`). |
| ST3 | P2 | Polish | 1 | source | `Views/SetupView.swift:262-267` | The hook preview is a horizontal-only `ScrollView` capped at `maxHeight: 110`. The multi-line Claude JSON is clipped vertically with no way to scroll, so the user can't read all of what they are consenting to. | `ScrollView([.horizontal, .vertical])` at line 262. |
| ST4 | P2 | Polish | 5 | source | `Views/SetupView.swift:152-157, 301-306, 325` | Connect stays live when no agent CLI is found or every switch is off. Step 1 then shows "Done" over an empty flock. | Add `.disabled` to Connect when no provider switch is on. When nothing is detected, show "Continue" (`.alive`), which calls `skipSetup()`, in its place. |
| ST5 | P2 | Polish | 2 | source | `Views/SetupView.swift:86-87, 274-286` | Five section switches follow the agent list with no heading, indented under step 1, so they read as more agents to connect. | Add `SettingsKicker("Sections")` and a 12pt Mist line "Choose what the panel shows. Change it later in Settings › General." above line 277. |
| ST6 | P2 | Polish | 3 | source | `Views/SetupView.swift:308-313, 474-480`; `AppDelegate.swift:29-32` | "Skip for now" turns off every hook, and Setup never returns (only `NOTCHDECK_SETUP=1` reopens it). Nothing says where to connect later. | Add a 10pt `dimmedText` line under the footer buttons: "Connect agents later in Settings › Status › Providers." |
| ST7 | P3 | Polish | 1 | source | `Views/SetupView.swift:83-90, 323` | Before Connect only "1 Connect your agents" shows, so the user can't tell how long Setup is. | Below step 1, list steps 2 and 3 (the Codex approval when Codex is on, then "Check the connection") as titles in `dimmedText` with "To do". |
| ST8 | P3 | Polish | 4 | source | `Views/SetupView.swift:102` | The headline ends with a period; every other `PanelHeadline` is a bare phrase ("Settings", "Nothing scheduled"). | "Watch your agents from the notch" |
| ST9 | P3 | Polish | 7 | source | `Views/SetupView.swift:220-235` | "Show changes" uses `.buttonStyle(.plain)`: no press squash and no keyboard-focus underline. | `PanelTextAction(title: "Show changes", icon: "chevron.right", role: .quiet, size: .tiny)`, or `PressableButtonStyle()`. |
| ST10 | P3 | Polish | 7 | source | `Views/SetupView.swift:301-306, 372-377` | Connect and Done have no Return key. | Add `.keyboardShortcut(.defaultAction)` to the Connect and Done actions. |
| ST11 | P2 | Polish | 1 | panel-settings-themes.png | `Views/PanelSettingsView.swift:163` | The Theme page's kicker says "NOTCHFLY", but it is pushed from Appearance and Back returns there. The breadcrumb names the wrong parent. | `case .themes: "Appearance"`, split out of the `.general, .appearance, .alerts` case. |
| ST12 | P3 | Polish | 2 | panel-settings.png | `Views/PanelSettingsView.swift:163, 198` | The group name "Notchfly" names the app, not a place; every setting is Notchfly's. | Rename the group to "App" on both lines. |
| ST13 | P3 | Polish | 4 | panel-settings.png, panel-settings-general.png | `Views/PanelSettingsView.swift:196-197` vs `:124-131` | The index headline sits about 15pt higher than every sub-page headline, because sub-pages add a kicker line, so the title jumps on every push and pop. | On the index, give `PanelHeadline("Settings")` `.padding(.top, 4 * panelScale)` plus the kicker line height (10pt kicker + 2pt gap, scaled). |
| ST14 | P3 | Polish | 4 | panel-settings.png | `Views/PanelSettingsView.swift:194-197` | The index headline scrolls away with the list; sub-pages pin theirs outside the `ScrollView` (`:124-131`). | Move `PanelHeadline("Settings")` above the `ScrollView` at line 194. |
| ST15 | P2 | Polish | 1 | source | `Views/PanelSettingsView.swift:156, 165` | The Claude account page (from Providers › chevron) has no headline and no kicker; it opens straight onto Name, Colour and Folder rows. | `.claudeAccount(id)` → title = the account's name; group = "Providers". |
| ST16 | P2 | Polish | 3 | source | `NotchPanel.swift:109-111`; `NotchContentView.swift:654-656` | Esc at any settings depth collapses the panel and resets `settingsPath`. No key goes Back one level. | In `keyDown`, map ⌘[ (`kVK_ANSI_LeftBracket` + `.command`) to `goBack()` (`NotchContentView.swift:872`). Whether Esc should pop one level inside Settings is a question for the owner, because the panel-keys list documents Esc as "Close the panel" (`SettingsGeneralView.swift:272`). |
| ST17 | P2 | Polish | 8 | panel-settings.png | `Views/PanelSettingsView.swift:194-213` | The index `ScrollView` hard-clips above the footer, cutting the Usage row through its glyphs. | Reuse the `UsageDetailView.swift:500-507` mask on the `ScrollView`: a 10pt top gradient, solid middle and 12pt bottom gradient. |
| ST18 | P2 | Polish | 8 | panel-settings-appearance.png, panel-settings-alerts.png, panel-settings-privacy.png | `Views/PanelSettingsView.swift:137-142` | Sub-page scroll views slice rows at the bottom (the Claude mascot row, a switch, the screenshot-folder row), and content passes under the headline on a hard edge. | Add the same top and bottom gradient mask to the `ScrollView` at line 137, plus `.contentMargins(.bottom, 12 * scale)`. |
| ST19 | P2 | Question | 8 | panel-settings.png | `Views/PanelSettingsView.swift:224-251, 276-312` | Providers is the only group that expands inline. It unfolds accounts, health rows, a three-step Codex block and Copy diagnostics into the index, which stops being navigation. | Owner: make Providers a pushed screen like the others (and the natural home for a "Run setup again" action)? |
| ST20 | P3 | Polish | 2 | panel-settings.png | `Views/PanelSettingsView.swift:206` | The "Status" kicker heads Providers and Usage, which are connections you set up, not status. | Rename the kicker "Connections". |
| ST21 | P3 | Polish | 1 | panel-settings.png | `Views/PanelSettingsView.swift:253-259, 472-478` | When live quota is already on, clicking Usage re-polls silently with no visible response. | When `AppSettings.isUsageEnabled`, render the row without the `Button` (status only). |
| ST22 | P3 | Polish | 1 | panel-settings.png | `Views/SettingsLayout.swift:11`; `Views/SettingsRowViews.swift:75` | Rows are about 23.5pt tall, under the 24pt target: the index rows repeat every 31.5pt (63px between General, Appearance and Alerts), minus the 8pt section spacing. | `rowVerticalPadding` 4 → 5 (×scale). |
| ST23 | P3 | Polish | 1 | panel-settings.png | `Views/SettingsRowViews.swift:345-370`; `Theme/Motion.swift:31-53` | Navigation and switch rows have no hover state. `PressableButtonStyle` gives only press and focus, unlike `PanelTextAction`'s underline or well. | Add `onHover` to `SettingsNavigationRow` and `SettingsToggleRow`. On hover, paint a `TerminalColors.hoverBackground` well, 6pt `themedRadius`, with 8pt side padding (`well` hover, DESIGN.md Text Action). |
| ST24 | P2 | Polish | 4 | panel-settings-general.png, panel-settings-appearance.png | `Views/SettingsGeneralView.swift:108` vs `Views/SettingsRowViews.swift:330-334` | Keyboard focus's segments start at the title column (+28pt). Panel size, Main usage bar, Notchless, Retire sleeping, Remind after and every edge glow choice start at the row edge. | In `SettingsChoiceRow` (line 333), add `.padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale:))`. Build General `:96-108` and EdgeGlow `:71-86` from `SettingsChoiceRow`. |
| ST25 | P3 | Polish | 4 | panel-settings-appearance.png, panel-settings-alerts.png | `Views/Components/SegmentedChoice.swift:53-55` vs `Views/SettingsRowViews.swift:140` | A segmented hint ("Automatic picks Standard on this screen.") sits at the row edge, while a `SettingsHint` ("Skips the glow and sound…") sits 28pt in at the title. | Covered by ST24's inset. Until then, add `.padding(.leading, titleInset)` to the hint at line 54. |
| ST26 | P3 | Polish | 4 | source | `Views/EdgeGlow/EdgeGlowSettingsView.swift:95, 109, 121, 147` | The "Where" toggles, "Pick one or more.", the preset grid and "Needs you and failures keep their own colours." all sit at the row edge: a third alignment. | Replace the two `Text` hints with `SettingsHint(…)`, and add `.padding(.leading, titleInset)` to the `HStack` at 95 and the `LazyVGrid` at 121. |
| ST27 | P3 | Polish | 4 | panel-settings-appearance.png | `Mascots/MascotSettingsView.swift:29`; `Views/SettingsAlertsView.swift:22-26`; `Views/SettingsGeneralView.swift:79-87` | Children of a parent switch are indented 12pt (mascot slots), 0pt (Remind after) and 0pt (double-tap key). | One rule: children indent to `titleInset` (28pt). Change Mascot `:29` from `12 * panelScale` to `titleInset`, and add the same leading padding at Alerts `:22` and General `:79`. |
| ST28 | P2 | Polish | 4 | panel-settings-privacy.png | `Views/PrivacySettingsView.swift:179-188, 212-219` | "Adds hooks to" is a system `Label`, so its title sits about 4.5pt left of every other row title, and the hook paths start at the row edge. | `SettingsRowView(icon: "link", title: "Adds hooks to") { … }`, and add `.padding(.leading, titleInset)` to the paths `VStack` at line 212. |
| ST29 | P3 | Polish | 4 | panel-settings-approvals.png | `Views/ApprovalsSettingsView.swift:123-129, 142` | The chevron pushes the command 14pt right, while the "Needs review · you · time" line starts at the edge. | `.padding(.leading, 14 * panelScale)` on the `HStack` at line 142, to match the measured 14pt (28px) offset of the command text. |
| ST30 | P2 | Polish | 8 | panel-settings-privacy.png | `Views/PrivacySettingsView.swift:120` | `SectionDeckPreview` sits unlabelled between the Codex quota row and the clipboard row and reads as a stray tab bar. (Placement only; the tab row itself is out of scope.) | Add `SettingsHint("Panel tabs with these reads on")` directly above line 120, so it reads as a preview of the switches below it. |
| ST31 | P2 | Polish | 4 | panel-settings-privacy.png, panel-settings-general.png | `Views/PrivacySettingsView.swift:251, 255, 259, 263` vs `Views/SettingsGeneralView.swift:117-138` | The same four preferences (`showRewrite`, `showClips`, `showDay`, `showHooklessAgents`) are switches on two pages under different names ("Rewrite section" against "Reads the clipboard every second…"). | Give both pages one title per preference. Privacy: "Clipboard · Rewrite section", "Screenshots · Screens section", "Calendar · Day section", "Agent processes", with the reading detail moved to `hint:`. |
| ST32 | P3 | Polish | 4 | panel-settings.png, panel-settings-privacy.png | `Views/PanelSettingsView.swift:254` vs `Views/PrivacySettingsView.swift:236` | Live Claude quota is "Usage · Set up/Connected" on the index and "Reads your Claude Code login from the Keychain · On" in Privacy, so the link between them is invisible. | Rename the index row "Live Claude quota", and give the Privacy row the hint "Also under Status › Live Claude quota." |
| ST33 | P2 | Polish | 8 | panel-settings-privacy.png | `Views/PrivacySettingsView.swift:240, 251, 255, 259, 263, 270, 277, 281` | Switch titles are 2 to 3 line sentences in 12pt primary ink. Label and explanation merge, and the row rhythm breaks. | Short title + `hint:` (`SettingsRowViews.swift:151`). Example: "Show Claude account" + "Asks Anthropic's profile endpoint who is signed in, only while on." |
| ST34 | P2 | Polish | 5 | panel-settings-privacy.png | `Views/PrivacySettingsView.swift:179-194` | "Remove all hooks" in Fault Red is the first and loudest control on the page, beside an information heading. | Move it to the end, above "Uninstall Notchfly…" (line 163-165), as a second `.destructive` text action, and keep its confirmation. |
| ST35 | P3 | Polish | 4 | panel-settings-privacy.png | `Views/PrivacySettingsView.swift:236-281` (`showsStateText: true`); `Views/SettingsRowViews.swift:167-171` | "On" and "Off" words beside switches appear only on this page. | Drop `showsStateText`. The switch shows the state, and VoiceOver gets it from `SettingsRowViews.swift:178`. |
| ST36 | P3 | Question | 2 | source | `Views/PrivacySettingsView.swift:305-308, 383, 395, 444` | The ledger and the uninstall copy show three product names (lazyNotch, NotchDeck, `.notchdeck`) and a bundle-ID note to a production user. | Owner: migrate the folders to Notchfly names, or keep the true legacy paths with one "older names" line? |
| ST37 | P3 | Question | 4 | source | `Views/PrivacySettingsView.swift:413-415` | "Notchfly data removed" is set in alive lime, which means "alive or running" everywhere else. | Owner: keep the lime, or set it in primary ink? |
| ST38 | P2 | Polish | 2 | panel-settings-approvals.png | `Views/ApprovalsSettingsView.swift:143-149, 194-195` | The risk label "Needs review" next to "Allowed" reads as an unresolved request. The live Permission Request shows nothing for review (DESIGN.md). | For `.review`, render neither the label nor the "·" (lines 143-149). Keep "Read-only" and "Danger". |
| ST39 | P3 | Polish | 4 | panel-settings-approvals.png | `Views/ApprovalsSettingsView.swift:129-130` | The command summary ("Bash: xcodebuild test …") is in rounded 11 medium, not the machine role used for commands everywhere else. | Set the part after "Tool: " with `.panelFont(size: 11, design: .monospaced)`, and keep "Bash:" rounded. |
| ST40 | P3 | Polish | 1 | panel-settings-approvals.png | `Views/ApprovalsSettingsView.swift:97-106` | A record that isn't from today shows only the weekday ("Fri, 11:43:12"). A week-old Friday reads as this Friday, and the seconds add noise. | Within 6 days use the template `"EEE jj:mm"`. Beyond that use `"d MMM jj:mm"`. For today use `.short`. |
| ST41 | P3 | Polish | 2 | panel-settings.png, panel-settings-approvals.png | `Views/PanelSettingsView.swift:154, 204` | "Approvals" suggests approval rules; the page is a decision log. | Rename it "Approval history" in both places. |
| ST42 | P3 | Polish | 8 | source | `Views/ApprovalsSettingsView.swift:219` | The actor label "via Approve every read-only request" is long and crowds the timestamp. | "via Approve all read-only". |
| ST43 | P3 | Polish | 8 | panel-settings-services.png | `Views/LocalServicesSettingsView.swift:63` | The port suggestions are regular 12pt semibold text actions, the heaviest text on the page, above the description and the form. | `size: .small` on the `PanelTextAction`. |
| ST44 | P3 | Polish | 4 | panel-settings-services.png | `Views/LocalServicesSettingsView.swift:22-23` vs `:14-15` | The empty-state line is 12pt, larger than the 11pt description above it. | `.panelFont(size: 11)`. |
| ST45 | P3 | Polish | 4 | source | `Views/LocalServicesSettingsView.swift:76` | The Name field uses a fixed `maxWidth: 110` that doesn't scale with Large panels. | `110 * panelScale`. |
| ST46 | P3 | Question | 6 | panel-settings-services.png | `Views/LocalServicesSettingsView.swift:21, 27, 64` | Suggestions vanish after the first service is added, and they list non-servers (Google Chrome, Cursor Helper). | Owner: keep suggestions while unwatched ports remain, and hide GUI-app ports? |
| ST47 | P3 | Polish | 4 | panel-settings-general.png | `Views/SettingsGeneralView.swift:32, 279` | General has two "Keyboard shortcuts": the kicker at the top and a collapsible list at the bottom. | Rename the list (line 279) "Panel keys". |
| ST48 | P3 | Polish | 7 | panel-settings-general.png | `Views/SettingsGeneralView.swift:96-108` | Keyboard focus is built from a plain `SettingsRowView` and a `compact` `SegmentedChoice`. It lacks the header trait VoiceOver gets elsewhere, and its segments use the 10pt, 22pt "secondary row" size. | `SettingsChoiceRow(title: "Keyboard focus when the panel opens", …, hint: keyboardFocusHint)`, `compact: false`. |
| ST49 | P3 | Polish | 2 | source | `Views/SettingsGeneralView.swift:135` | "Show agents without hooks" sits under the Sections kicker but is not a section. | Move it into Panel, after "Expand on hover" (line 112). |
| ST50 | P3 | Polish | 2 | panel-settings-general.png | `Views/SettingsGeneralView.swift:75` | "Show keys on request cards": the design has no cards (Permission Request variant A). | "Show key hints on permission requests". |
| ST51 | P3 | Polish | 1 | source | `Views/Components/ShortcutRecorderView.swift:29` | The Reset shortcut target is 20 × 20pt. | `.frame(width: 24 * panelScale, height: 24 * panelScale)`. |
| ST52 | P3 | Polish | 1 | panel-settings-general.png | `Views/Components/ShortcutRecorderView.swift:39-43` | The recorder chip is 10pt text with 4pt vertical padding, about 20pt tall. | `.frame(minHeight: 24 * panelScale)` on the label. |
| ST53 | P3 | Polish | 4 | panel-settings-general.png | `Views/SettingsGeneralView.swift:262-272` | The panel-keys list writes "⌘ ↩", "⇧ ⌘ ↩" with spaces; the recorders write "⌥⌘N". | Drop the spaces: "⌘↩", "⌘⌫", "⇧⌘↩", "⌘J", "⌘R", "⇧⌘C". |
| ST54 | P3 | Question | 6 | panel-settings-general.png | `Views/SettingsGeneralView.swift:114-138` | Sections (product principle 3) is the third group of a page of about 20 rows, below the fold. | Owner: give Sections its own row on the index? |
| ST55 | P2 | Polish | 6 | panel-settings-appearance.png | `Views/SettingsAppearanceView.swift:13, 29, 35, 41-47` | The closed-notch preview is at the top, but the settings it reflects (Notch left/right, Now Playing and Focus in the notch, notchless shape, ears when idle) are below or at the bottom. It has scrolled away when you change them. | Move `ClosedNotchPreview()` under `SettingsKicker("Notch")` (line 41), and move `NotchlessShapeSettingsView` (line 29) and "Show ears when no agent is running" (line 35) into that group. |
| ST56 | P3 | Polish | 2 | panel-settings-appearance.png | `Views/Settings/ClosedNotchPreview.swift:17` | The sample project is named "lazynotch", the old repo name. | `name: "my-app"`. |
| ST57 | P3 | Polish | 10 | panel-settings-appearance.png | `Views/SettingsAppearanceView.swift:78` | "Main usage bar" doesn't say which bar it means (it is the panel footer, `PanelUsageFooter.swift:47`). | `hint: "The usage bar at the foot of the panel."` |
| ST58 | P3 | Polish | 4 | source | `Models/NotchSlotContent.swift:17-20` | Mixed case in one picker: "Latest agent" against "Usage Ring", "Usage Line", "Focus & Next Meeting". | Sentence case: "Usage ring", "Usage line", "Focus & next meeting". |
| ST59 | P3 | Polish | 8 | panel-settings-appearance.png | `Mascots/MascotSettingsView.swift:20` | All four agent rows carry the same pawprint icon, which adds noise and no information. | Pass the slot's current choice preview (its 15pt mascot, already drawn by `MascotView`) as the icon, or leave the column empty. |
| ST60 | P3 | Polish | 6 | panel-settings-alerts.png | `Views/EdgeGlow/EdgeGlowSettingsView.swift:27` | "Preview as" shows even with Edge glow off, and sits above the triggers and style it previews. | Move `previewRow` inside `if enabled`, after Screens (line 51). |
| ST61 | P3 | Question | 4 | panel-settings-alerts.png | `Views/EdgeGlow/EdgeGlowSettingsView.swift:72` vs `Views/SettingsAlertsView.swift:38` | The two Preview actions on one page use different roles (normal and quiet). | Owner: use one role for both (`.quiet` would turn Edge glow's Preview from Moon Ink to Mist Ink)? |
| ST62 | P3 | Polish | 6 | panel-settings-alerts.png | `Views/SettingsAlertsView.swift:20`; `Views/SettingsGeneralView.swift:57`; `Views/PanelSettingsView.swift:201` | `bell.badge` stands for the Alerts page, the Next-agent shortcut and the wait reminder. | Use `hourglass` for "Remind me once…" (Alerts line 20). |
| ST63 | P3 | Polish | 7 | source | `Views/HookHealthRow.swift:32-42` | "Reconnect" is 22pt tall (`minHeight: 22`) on `.buttonStyle(.plain)`: under the 24pt target, with no press squash and no keyboard-focus underline. | `.frame(minHeight: 24 * SettingsLayout.scale)` and `.buttonStyle(PressableButtonStyle())`. |
| ST67 | P2 | Question | 4 | source | `Views/HookHealthRow.swift:31-38` | "Reconnect" is a filled red pill, the only one in Settings. DESIGN.md says every action is a `PanelTextAction`. | Owner: switch it to `PanelTextAction(title: "Reconnect", role: .destructive, size: .tiny)`, which turns the red fill into red text? |
| ST64 | P3 | Question | 8 | source | `Views/CodexHookSetupView.swift:51-64` | Three actions of equal weight ("Open in Terminal", "Copy command", "Check again") and no primary. | Owner: make "Open in Terminal" the primary (`.alive`) and the other two `.quiet`? This recolours all three. |
| ST65 | P3 | Polish | 4 | source | `Views/ClaudeAccountSettingsView.swift:44-45` | The folder path is 10pt monospaced inline, not the machine role. | `.panelMachineText()`. |
| ST66 | P3 | Question | 2 | source | `Services/SetupState.swift:83-86` | A new install starts with Day, Rewrite and Dispatch off. PRODUCT.md positions the panel as holding "today's plan", but a first-run user sees Fleet and Music only unless they spot the unlabelled switches (ST5). | Owner: turn Day on by default for new installs? |

**Count:** P0 0 · P1 1 · P2 20 · P3 46 (67 findings).

## 7. Provocative questions

1. Should "What Notchfly touches" be a read-only ledger whose rows link to the one place each switch lives, instead of a second set of switches?
2. If Providers became a pushed page, could it also host "Run setup again", so Setup stops being a one-shot door?
3. Settings has more live previews than most apps. Should each preview sit inside the group it previews (notch with Notch, deck with Sections, glow with Glow), so nothing important ever scrolls away from its control?
4. General runs to about 20 rows and Privacy to about 25. Would grouping by the moment of use ("while an agent needs me", "what the notch shows", "what Notchfly may read") beat grouping by component?

## Out of scope, noticed
- DESIGN.md's Settings Map says "Settings is a sidebar"; the build is a pushed list (doc drift).
- `ToggleSwitch`, the picker dots and the status inks go through `NightPalette`, which resolves via `ThemeStore` (`Theme/NightPalette.swift:5-13`), so there is no hard-coded night here. TH can confirm per pack.
- The header back, pin and close buttons render as filled circular wells on every page (header owner).
- Theme gallery cards and Customize: TH.
