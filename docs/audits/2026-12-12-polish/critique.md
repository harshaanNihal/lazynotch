Method: design review only (detector not applicable, native platform)

# Notchfly night theme: design critique (build 0.17.2)

**Scope:** the 42 night shots in `design/shots-polish-before/night/`, read against the SwiftUI views, `DESIGN.md` (with its sidecar header) and the `NotchContentView.swift` surface brief. `design/ideas/` and `design/themes/` are earlier NotchDeck explorations; DESIGN.md is taken as the current direction. Mode: Operate. Polish only.

**Evidence notes:**
- The shots carry the capture machine's settings: the right ear slot is "Focus & next meeting" (`notchRightContent` = `agenda`), mascots are on in the notch, and live sessions inflate the roll-call counts.
- The `collapsed-error-*` shots show "done", because hook `PostToolUse` is always read as success (`Models/AgentObservation.swift:167-168`). The failed readout is unjudged: an evidence gap, not a UI defect.

## Rubric scores

Nielsen heuristics, 0-4: H1 status, H2 real-world match, H3 control, H4 consistency, H5 error prevention, H6 recognition, H7 efficiency, H8 minimalism, H9 error recovery, H10 help.

| Surface | H1 | H2 | H3 | H4 | H5 | H6 | H7 | H8 | H9 | H10 | Total |
|---|---|---|---|---|---|---|---|---|---|---|---|
| Collapsed notch, island, glow | 3 | 3 | 3 | 2 | 3 | 3 | 3 | 3 | 2* | 2 | **27** |
| Fleet | 4 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 3 | 2 | **30** |
| Session feed | 3 | 3 | 3 | 3 | 4 | 3 | 3 | 2 | 3 | 2 | **29** |
| Day (Today, Focus, Notes) | 2 | 3 | 3 | 2 | 3 | 3 | 3 | 2 | 3 | 2 | **26** |
| Music | 4 | 4 | 3 | 3 | 3 | 4 | 3 | 4 | 3 | 2 | **33** |
| Screens | 3 | 3 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | 3 | **29** |
| Rewrite and Dispatch | 3 | 3 | 3 | 3 | 3 | 2 | 3 | 2 | 3 | 3 | **28** |
| Settings | 3 | 2 | 3 | 2 | 3 | 2 | 3 | 3 | 3 | 3 | **27** |
| Usage | 4 | 3 | 3 | 2 | 3 | 3 | 3 | 3 | 3 | 2 | **29** |
| **Overall (mean)** | | | | | | | | | | | **29/40, Good** |

**Next point:** H4 to 3 with F3, F5, F6, F7, F9. Day H1 to 3 with F1, F2. H8 to 3 with F4, F8. Settings H2 and H6 to 3 with F11, F12. \*Collapsed H9 is provisional until a failed-state capture exists.

**Motion and states** were judged from code, not video: press, select and pop tokens, Reduce Motion and Still paths, and the shared focus ring are applied consistently in the views read. No motion defect was found; the state defects are F1, F2 and F7.

## Design specificity verdict

Specific and owned: the black band continuing the notch, creatures that carry state by glow, eyes and height, a serif masthead per page, and amber with one meaning. Settings (icon, label, chevron rows) is the most generic surface, acceptable for Operate.

## Overall impression

The flock, needs-you glow, Music and Usage feel finished. Drift, not bad decisions, holds the score down: three left edges, two competing serif headlines, focus clocks that disagree, and a closed-notch label leaking into the open panel. The biggest opportunity is one content edge and one headline per screen.

## What's working

- **Needs-you system:** headline, guide words, "!" badge and door glow all mean one thing; nothing else borrows amber (`panel-session.png`, `glow-needsyou.png`).
- **Permission request:** the command is the mono hero; a dangerous one needs "Hold to allow" and names its risk in red (`panel-session.png`).
- **Music:** one player over a living backdrop, serif title, tabular times (`panel-media.png`, `island.png`).

## Top problems

### F1 · P1 · The focus timer bleeds into the open panel and overlaps the gear

**Screenshot:** `panel-day-focus.png`, top right. The lime "12:39" sits on the gear button.

**Cause:** `CollapsedEarsRow` stays mounted while the panel is open (`NotchContentView.swift:545-548`). Its ring and sprite slots fade on `layout.isExpanded` (`Views/Ears/CollapsedEarsRow.swift:201-202`, `:271-272`), but the `.agenda` branch (`:150-157`) has no such gate, so `AgendaEar`'s label (`Views/AgendaEar.swift:104-141`) keeps drawing under `PanelHeaderBar`.

**Repro:** an ear slot set to "Focus & next meeting", plus a running, paused or just-finished Focus run or a meeting within 15 minutes. A left-slot agenda would sit under the bell and pin instead.

**Fix:** give the agenda branch the ring slot's opacity gate.

### F2 · P2 · Two focus clocks disagree by a second

**Screenshot:** `panel-day-focus.png` shows "12:39" in the ear and "12:40" on the dial.

**Cause:** the ear and the island truncate (`Views/AgendaEar.swift:149-151`, `Views/Island/ClosedNotchMode.swift:57-58`). The Focus page rounds up (`Planner/PlannerFocusView.swift:444-445`).

### F3 · P2 · The pages have three left edges

| Inset | Where it appears | Set in |
|---|---|---|
| 12pt | Fleet headline, feed, Settings | `Views/ExpandedPanelView.swift:235` |
| 18pt | Day, Music, Usage | `Planner/PlannerView.swift:18` (6pt, not scaled by `panelScale`); `Views/Music/MusicView.swift:61`; `Views/ExpandedPanelView.swift:544` |
| 22pt | Screens, Rewrite and the top tab labels | `Clips/ClipsView.swift:184`; `Ask/AskView.swift:111`; `Views/Components/QuietTabs.swift:88` |

See `panel-fleet.png`, `panel-day-today.png`, `panel-clips.png`. DESIGN.md lists this as a known gap.

### F4 · P2 · The session view stacks two equal serif headlines

**Screenshot:** `panel-session.png`. "5 agents need you" and the session name are both 20pt New York, one above the other.

Both use the headline role (`Views/Fleet/FleetMasthead.swift:17`, `Views/Fleet/SessionFeedView.swift:282`).

### F5 · P2 · The most urgent usage fact is the quietest text in the footer

**Screenshot:** `panel-fleet.png`. The "…weekly at 92%" note trails the reset text in Dusk Slate Text at medium weight (`Views/UsageBarView.swift:237-240`). The same window is red on the Usage page and in the closed ring. It passes contrast, so this is hierarchy, not accessibility. Fix by order and weight first.

### F6 · P2 · Usage stacks two underlined tab rows

**Screenshot:** `panel-usage.png`. The provider tabs (`Views/UsageDetailView.swift:879`) sit above the range tabs (`Views/Cost/CostDashboardView.swift:121`). This breaks DESIGN's "One row" rule.

### F8 · P2 · An empty Day says "nothing" twice over a near-empty panel

**Screenshot:** `panel-day-today.png`: "Nothing scheduled", then "Nothing due", then about 60% empty panel (`Planner/PlannerTodayView.swift:93`, `:166-168`).

### Smaller problems

| ID | Severity | Screenshot | Problem | Where |
|---|---|---|---|---|
| F7 | P3 | `collapsed-idle-3.png`, `collapsed-working-5.png` | The first roll-call dot touches the mascot's side. Only with "Use in the notch" on (off by default). Likely cause: the 12pt offset assumes a 15pt-wide creature; mascot width not verified. | `Views/Signatures/RollCallDots.swift:16` |
| F9 | P3 | `panel-settings-alerts.png` | The Edge glow child switches are not indented. Mascot children are indented. | `Views/EdgeGlow/EdgeGlowSettingsView.swift:27-41`, compared with `Mascots/MascotSettingsView.swift:22` |
| F10 | P3 | `panel-clips.png` | The date kicker is mixed case ("FRIDAY · 11 Dec") and indented 10pt past the tiles; the last row's captions clip under the fade. | `Clips/ClipsView.swift:111-117` |
| F11 | P3 | `panel-settings-appearance.png` | The hint under the "Use in the notch" switch describes the Off state while the switch is On. | `Mascots/MascotSettingsView.swift:19` |
| F12 | P3 | `panel-settings.png` | Providers, the row Setup sends people to ("Settings › Providers", `Views/SetupView.swift:353`), sits in the Connections group below the fold. | `Views/PanelSettingsView.swift:238-244` |
| F13 | P3 | `panel-day-notes.png` | The Notes masthead has an empty kicker slot, so the section switch floats on its own row. | `Planner/PlannerView.swift:44-45` |
| F14 | P3 | `panel-rewrite.png` | "⌘1" appears twice, in the kicker and in the key chip. | `Ask/AskView.swift:378` |
| F15 | P3 | `panel-usage.png` | The cost disclaimer sits under the bottom fade. | `Views/Cost/CostDashboardView.swift:71` |
| F16 | P3 | `panel-session.png` | "Claude usage shows after its first reply" reads like an error. | `Views/UsageBarView.swift:256` |

## Cognitive load and journey

Moderate: two of eight checklist items fail, **minimal choices** on Rewrite (over 10 options) and **single focus** on the session view (F4). The peak is the needs-you moment; the valleys are the empty Day and Approval history.

## Persona red flags

- **Alex (power user):** Rewrite's `>` prefixes must be recalled outside Rewrite.
- **Sam (accessibility):** shared focus ring, mood by shape as well as colour, no contrast failure in the night shots. The Usage legend separates models by orange shade only.
- **New agent developer:** Setup points to "Settings › Providers", which is below the fold on the index (F12).

## Colour items needing the owner's OK

1. **F5 (optional, not an accessibility fix):** set the note in Fault Red at 90% or more, under the existing `usageCriticalPercent` rule. The safe fix is order and weight.
2. **Usage legend:** series differ by orange shade only. The Provider Brand Rule blocks recolouring, so propose a non-colour cue (labels in bar order) instead.

Questions skipped: delegated run.
