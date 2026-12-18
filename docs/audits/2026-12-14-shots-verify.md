# Shots verification — 2026-12-14 (fresh Fable pass over design/shots-0.20, 106 shots)

Verdict: **fix first.**

## Privacy
- PASS on identity (no names, employer, private URLs, meetings, screenshots; no "nihal").
- LEAK: `night/panel-settings-services.png` lists six real listening ports/processes — `ListeningPorts.scan()` (lsof) not gated by capture mode.
- LEAK-ish: all `*/panel-fleet.png` show `~/workspace/n…tchi/NotchShape.swift` — fixture path in `scripts/fire_state.sh` (working + done) names the real checkout.
- Real usage by design: all `*/panel-usage.png` show real Codex 30-day cost/tokens/model mix.
- `night/panel-clips.png` is the empty state "No screens yet" though the ClipStore capture sample exists.

## Items (review numbering)
| Item | Verdict | Evidence |
|---|---|---|
| 1 [B] right-ear stub | PARTLY | with a session, right ear 848..876.5 pt empty black in every idle-1 shot; no-session case not captured |
| 2 [A] failed readout | FIXED | collapsed-failed-1/3/5 identical (count ignored) |
| 3 [B] glow | PARTLY | step at 606 gone; amber leak cut at window bottom y=58 pt (3–9/255 step 619.5..863.5); falloff 33 pt left vs 23 right |
| 4 [C] music seam | FIXED | |
| 5 [D] task placeholder | FIXED | 5.2–6.6:1 |
| 6 [D] Dispatch folder picker | NOT FIXED | same 71 pt slot, "Choose fold…"; Profile 40 pt spare |
| 7 [C] usage footer | NOT VERIFIABLE | footer reads "Click to show Claude usage" |
| 9 [C] Lab legend | FIXED (weak) | only 3 items, +N path not exercised |
| 10 [D] gallery top fade | FIXED | |
| 11 [D] gallery rows | FIXED + regression | see R1 |
| 12 [C] Neo Mirai face | FIXED where visible | |
| 13 [D] ALL DAY baseline | PARTLY | 1 pt low (0.5 Fern) |
| 14 [C] fleet rows | PARTLY | gutter 13.5–28.5 pt; path cut mid-word; chip right edges ragged |
| 15 [C] session | FIXED | |
| 16 [C] music title face | FIXED | |
| 19 [C] header buttons | FIXED | |
| 20 [D] Focus axis | FIXED | |
| 20 [C] usage grid | FIXED | |
| 20 [C] provider tab row | PARTLY | underline 1 pt low |
| 20 [B] done gap | NOT VERIFIABLE | collapsed-done-* show no readout |
| 20 [D] dates / Clips caption | NOT VERIFIABLE | |

## Library
- Old miscaptures fixed. New: `mix-3/collapsed-waiting-1` blank; `night/collapsed-question-1/3` mid-transition (creature under notch); `night/collapsed-question-5` shows open panel cropped. Collapsed shots use fixed `sleep 1.2`.
- Usage tab is Codex not Claude; every shot caught at "Scanning usage…".

## New regressions
1. Gallery cards stretched in customized packs (mix-1/2/3): cards ~118 pt vs 102.5; row 3 names "Lab"/"Fern" cut by bottom fade. Equalise per row, not globally.
2. Busy count digit in guide words dim (1.8–7.1:1) in 20/23 panel shots — transition caught mid-flight or real; check live.
3. Flock-strip glow clipped in `night/panel-session.png` (hard edge x=567 pt, top y=97 pt).
4. "ANYTIME" kicker clipped by Day list bottom edge (~y 385 pt) in 8 packs.
