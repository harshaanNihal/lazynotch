# Owner decisions: polish round, 2026-12-12

These answer the decision items in `gaps.md` (D1–D7) and `polish-backlog.md`. Every worker in this round follows them.

## Gaps
- **D1, app entry.** Relaunching the app from Finder or Spotlight opens the panel. Settings gets an optional menu-bar item, off by default. The menu offers Open panel, Settings and Quit.
- **D2, Fleet repair.**
  - When hooks are broken, the Fleet empty state shows the hook-health reason and a Reconnect action that opens Settings › Providers.
  - A hook-broken banner also appears above live sessions.
- **D3, usage repair.** The usage detail page reuses the footer's recovery button (Retry/Reconnect) and shows "updated X ago".
- **D4, page shortcuts.**
  - ⌃1–5 jumps to Fleet, Day, Music, Screens or Rewrite from anywhere in the open panel.
  - ←/→ moves along the page tab row while it has keyboard focus.
  - ⌘1–9 (Rewrite) and ⌘1–3 (Day) keep their current meaning.
- **D5, fullscreen.** With "Hide in fullscreen" on, a finish or failure held during fullscreen gets its glow and ear once fullscreen ends. Show only the latest one per session.
- **D6, focus sessions.** A focus session that ends while the app is quit is recorded as completed, not dropped.
- **D7, Music.** When Music can't read the player because Automation is denied, show an "Open System Settings" action, the same pattern as Day.

## Polish backlog
- **#5, left edge:** one shared content inset of 22pt (`PanelMetrics.contentInset`, scaled by `panelScale`). Apply it on every page. Record it in DESIGN.md.
- **#4:** the session name is set in serif semibold 16pt. The Fleet headline stays the only 20pt line.
- **#6:** the Usage range becomes a compact segmented control, with the same order and labels.
- **#7:** an empty Day drops "Nothing due" when the headline is `.clear` or `.finished`.
- **#8:** in the Settings index, the Connections group (Providers) moves directly under App.
- **#15:** the Notes kicker shows the word count, for example "128 words", in the same kicker style as Today's date.
- **#3:** the usage footer's urgent note goes first, in semibold, with **no colour change**.
- **#16:** the duplicate "⌘1" hint in Rewrite is dropped. This is a safe fix.
- **#14:** the roll-call dots clearing the mascot is a safe fix. The width query stays inside `Mascots/`.

## Standing rules
- Polish, not redesign.
- No colour changes. Claude orange is off-limits.
- Keep every feature.
- The app is for a general audience.
- Mascot code stays in `Mascots/` plus the one GlowPet hook.
