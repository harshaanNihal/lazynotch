# 10. Notch and "Dynamic Island" apps (researched 2026-12-17)

Scope: general-purpose notch apps, then agent-aware notch apps. Claims are from product pages, READMEs and search result
summaries fetched on 2026-12-17. Sources are inline. Vendor pages are marketing, so praise from them is weak evidence. Real
complaints are scarce in the open: I found few Reddit threads and had to lean on App Store, Setapp, MacRumors, MacStories and
GitHub counts. Gaps are flagged. Alcove has no primary source in this pass (macupdate and macobserver fetches failed), so
its entry is thin.

## 1. The landscape in one paragraph

Two families. General notch apps (NotchNook, Boring Notch, Alcove, Atoll, NotchDrop, MediaMate, DynamicLake, MewNotch) compete
on media, shelf, HUD replacement and live activities. Agent notch apps (Claude Island/Vibe Notch, Vibe Island, CodeIsland,
Open Island, ClaudeNotch, Coucou, Pushary Isle, Agent Island, upstream lazyNotch) all converge on the same loop: hooks over a
Unix socket, a session list, approve/deny in the notch, jump to the terminal, usage quota, sounds. The agent family is crowded
(at least 10 products found) and has already commoditised the basic loop. Differentiation is now in approval ergonomics,
alert suppression, jump precision, remote/phone reach and agent coverage.

## 2. General notch apps

### Boring Notch (TheBoredTeam, GPL-3.0, ~11.6k stars, 283 open issues)
- Source: https://github.com/TheBoredTeam/boring.notch
- Does: music control centre with visualizer, calendar, file shelf with AirDrop, HUD replacement, hover-to-expand, mirror
  (camera). Roadmap lists charging/battery indicator, Bluetooth live activity, weather, customizable gestures, lock screen
  widgets, extension system, notifications.
- Complaints: unsigned build with Gatekeeper workaround that "doesn't work for all users"; issue backlog of 283 open issues;
  a 2.8 RC changelog mentions a high-CPU fix (https://mac.softpedia.com/progChangelog/Boring-Notch-Changelog-143461.html).
  Display-follows-active-screen was a requested setting that shipped in 2.8 RCs.
- Pattern: hover expand, gesture control, extension system as the long-term plan.

### NotchNook (Lo Bear, commercial, $3/mo or $25 once, also Setapp)
- Source: https://www.macstories.net/reviews/notchnook-and-mediamate-two-apps-to-add-a-dynamic-island-to-the-mac/
- Does: media player with album art and waveform beside the notch, Calendar, Shortcuts, Mirror (webcam), drag-to-notch Tray
  and AirDrop zone.
- Praise: file tray and productivity focus.
- Complaints (MacStories): notch look persists on external displays, Calendar showed no events, Mirror works only with the
  built-in camera, Now Playing preview covers fullscreen video. App Store reviewer: no updates and heavy battery use. A
  MacRumors user suspected battery drain (https://forums.macrumors.com/threads/notchnook.2463695/). Digital Trends found the
  number of permission prompts off-putting. Setapp reviewer: welcome message stuck on screen
  (https://setapp.com/apps/notchnook/customer-reviews).
- Lesson: battery, permission count, fullscreen behaviour and external displays are the recurring complaint set.

### Alcove (commercial, one-time purchase)
- Source: search summary only, https://alternativeto.net/software/alcove/?p=2 and the casknews comparison. Treated as low
  confidence.
- Positioned as the style and animation choice; some reviewers call it less functional than NotchNook. Pitched as a faster,
  more frequently updated alternative by one NotchNook defector. Atoll credits Alcove for lock screen widget inspiration.

### Atoll (Ebullioscopic, GPL-3.0, ~5.5k stars, built on Boring Notch)
- Source: https://github.com/Ebullioscopic/Atoll
- Does: live activities in the closed notch (running timer), timer presets on hover, media, HUDs, AirDrop, shelf, calendar,
  lock screen windows and widgets (SkyLightWindow), a terminal tab (SwiftTerm), battery HUD, CPU temp, LLM usage tracking
  (OpenUsage), weather, minimalistic mode, guided onboarding.
- Pattern: closed-notch live activity, hover for detail. It already shows LLM usage and a terminal in the notch, which is
  closest to Notchfly among general apps.

### NotchDrop (Lakr233, MIT, ~2.1k stars)
- Source: https://github.com/Lakr233/NotchDrop
- Does: file drop shelf in the notch, AirDrop launch, one-click open, files kept 1 day by default (configurable), Option-click
  x to delete (guards accidental delete). Privacy-focused, local.
- Pattern: shelf with expiry. Safe-delete modifier key.

### MediaMate (commercial, ~$9, Gumroad)
- Source: MacStories link above.
- Does: replaces volume/brightness HUD with iOS-style, mouse-interactive indicators, "Notch" style that expands on key press,
  per-display styles, app exclusions, Focus Filter support.
- Praise: "set up once and forget", stable, smooth animation. This is the quiet-until-it-matters bar.

### DynamicLake, MewNotch, others
- DynamicLake: system controls (volume, brightness, keyboard backlight); not a direct notch-expansion competitor (search
  summary, no primary fetched).
- MewNotch (https://raw.githubusercontent.com/monuk7735/mew-notch/main/README.md): hover delay 0.1 s to 2.0 s to stop
  accidental expansion (changelog via https://mac.softpedia.com/progChangelog/MewNotch-Changelog-143527.html). Borrowed its
  shelf from NotchDrop.
- A Product Hunt commenter notes always-running notch apps have a reputation for quiet battery drain on M-series Macs; one
  vendor (Notchy) markets ~0% idle CPU. Vendor claim, unverified.

## 3. Agent-aware notch apps

| Product | Agents | Licence / price | Notable |
|---|---|---|---|
| Claude Island / Vibe Notch (farouqaldori) | Claude Code | Apache-2.0, ~2.5k stars | origin of the genre; hooks over Unix socket, approvals, markdown chat history. Maintainer returned in 2026 after a 4-month break, v1.3 April 2026. https://github.com/farouqaldori/claude-island |
| Vibe Island (commercial) | 30 agents listed | $19.99 once, 1 yr updates, 2-day trial | https://vibeisland.app/ |
| CodeIsland (wxtsky) | 30+ | MIT, ~2.6k stars | https://github.com/wxtsky/CodeIsland |
| Open Island (Octane0411) | 16 | GPL-3.0, free | https://raw.githubusercontent.com/Octane0411/open-vibe-island/main/README.md |
| ClaudeNotch | Claude Code | free non-commercial | https://rawsun007.github.io/claude-notch/compare/ |
| Coucou | Claude Code, Gemini CLI, Antigravity | MIT | https://alphasignal.ai/news/coucou-puts-claude-code-agent-approvals-inside-your-mac-s-notch (2026-10-01) |
| Pushary Isle | Claude Code, Codex, Cursor, Gemini, VS Code, OpenCode, Hermes | from $9.99/mo, account needed | https://pushary.com/ar/mac-notch-app |
| Agent Island | Codex, Claude Code, Gemini CLI, Cursor Agent | $19.99 once, 7-day trial, also Mac App Store build | https://dev.to/lzwglory/i-built-a-macos-notch-workspace-for-local-ai-coding-agents-9h8 |
| lazyNotch upstream (sk-ruban) | Claude Code, Codex | GPL-3.0, ~1.1k stars | https://github.com/sk-ruban/notchi |

### Vibe Island (the commercial benchmark)
- Features: unified session panel, GUI approve (Cmd+Y / Cmd+N), answer agent questions by clicking options, precise terminal
  jump incl. split panes and tmux across 20+ terminals and IDEs, plan review with Markdown rendering before approval, 8-bit
  synthesized sound alerts with custom packs, remaining-quota display on the collapsed island or menu bar, SSH remote
  monitoring, floating bar on notch-less/external displays, zero-config hook install, claims <100 MB RAM.
- Business model: free mode keeps current session, notifications and usage; multi-session, approvals, questions, jump and
  shortcuts are paid. This tells us what people pay for: approvals and jump.
- Praise: onboarding, sounds and retro style, responsive developer (vendor-curated testimonials, so weak). No complaints on
  the page; I did not find independent critique.

### CodeIsland
- Per-session live status, current tool, latest reply, task progress bar, git branch, usage. Approve/deny/always-allow, answer
  questions. Click-to-jump to terminal tab, IDE window or tmux/zellij/Herdr pane (note: Herdr is already named, same as
  Notchfly). Global shortcuts, quiet hours, sound cues, "smart suppress" (skips alerts for the session you are already
  looking at). Optional iPhone/Apple Watch companion, ESP32 desk buddy, push to Bark/ntfy/Slack/Telegram. Pixel mascots per
  tool animated by agent state.
- Smart suppress granularity varies by terminal: workspace-level for cmux, session-level iTerm2, window-level Ghostty,
  tab-level Terminal.app (https://dev.to/krisying/i-turned-my-macbooks-notch-into-a-control-center-for-ai-coding-agents-2o57).
- Limits: Codex ignores hooks until the user trusts them once with /hooks; kitty needs remote-control config; per-terminal
  feature unevenness; some agents read-only.

### Open Island
- Local-first, no server/telemetry/account. Live session rows, auto-discovery from local transcripts, notification mode with
  auto-height panels, sounds with mute, usage tracking for Claude Code and Codex, in-app hook installer, Sparkle updates.
  Hooks fail open (agents keep running if the app is closed), a good safety principle.
- Limits it documents: Codex file edits may bypass PreToolUse so file-edit approval is not guaranteed; Claude Desktop sessions
  do not update the 5h/7d panel on their own.

### ClaudeNotch
- Beyond plain approve/deny: inline diff of file edits, "Allow All (N)" batch approve, extra guardrail for destructive
  commands (Touch ID or hold-to-confirm), "waiting for input" notification, tappable AskUserQuestion options, activity
  history, live cost and context per session. It is a layer over official hooks, so if it is not running, Claude Code shows
  its normal prompts.

### Pushary Isle
- Same question goes to Mac and phone; answering on one closes it on the others. Global shortcuts Ctrl+Cmd+Y/N, Cmd+1..9
  pick option. Permission policies and decision history. Cost: account required and agent questions, commands, file paths and
  text go to Pushary servers. This is the privacy trade-off Notchfly should not copy by default.

### Coucou
- Per-agent coloured pills, live file read/edit/command activity, drag-and-drop attachments, drag a mascot onto a window to
  add it as context, built-in Claude chat panel, optional service pills (Stripe, Vercel, GitHub, n8n...). Keys in Keychain.
  The service pills and chat panel are the scope-creep example to avoid.

### Upstream lazyNotch
- Reacts to thinking/working/permission/compaction/error/completion with sprite animations, optional prompt-sentiment
  emotions (needs the user's own API key, sends prompts to a provider), expandable session time and quota, 30-day cost and
  token dashboard, per-session mascots and mini mascots for subagents, sound effects that mute when terminal is focused,
  localised. Notchfly derives from this, so it has the creature layer already.

## 4. What users praise and complain about (synthesis)

Praise
1. Not leaving flow: approving or answering without switching to the terminal (every agent app's headline).
2. Zero-config hook install and onboarding (Vibe Island, Open Island).
3. Sounds and personality (Vibe Island 8-bit packs, CodeIsland/lazyNotch mascots).
4. "Set and forget" polish (MediaMate).
5. Precise jump-back, including tmux/Herdr panes.

Complaints and failure modes
1. Battery and CPU of always-on notch apps (NotchNook App Store/MacRumors, Boring Notch CPU fix).
2. Too many permission prompts at install (Digital Trends on NotchNook). Accessibility-based approvals (Claude Pulse needs
   Accessibility and Automation) are heavier than hooks.
3. Notch look forced on external displays and covering fullscreen content (MacStories).
4. Accidental hover opening (MewNotch added a delay slider).
5. Stale maintenance and update gaps (NotchNook reviewer; Claude Island maintainer's 4-month break).
6. Agent coverage unevenness: Codex hook trust step, Codex file edits bypass PreToolUse, read-only agents, per-terminal
   feature matrices. Silent no-op is the worst failure: user thinks approvals are covered.
7. Alert noise: pop-ups for a session you are already viewing (the reason CodeIsland built smart suppress).
8. Unsigned builds and Gatekeeper friction (Boring Notch, NotchDrop).
9. Cloud dependency for remote approvals (Pushary account and data flow).

## 5. Interaction patterns catalogue

- Hover to expand, with tunable delay; click to pin. (Boring Notch, MewNotch.)
- Closed-notch live activity: timer, now-playing waveform, agent state glyph. (Atoll, NotchNook.)
- Auto-expanding notification panel with auto height for a permission/question card; auto-collapse after answer.
  (Open Island.)
- Keyboard-first approve: Cmd+Y/N (Vibe Island), global Ctrl+Cmd+Y/N and Cmd+1..9 for options (Pushary).
- Hold-to-confirm or Touch ID for destructive commands (ClaudeNotch).
- Drag to notch: file shelf with expiry and AirDrop (NotchDrop, NotchNook). Drag a file or screenshot onto an agent row to
  send it as context (Coucou).
- HUD replacement on volume/brightness keys (MediaMate, Boring Notch). Not relevant to agents.
- Gesture: swipe to dismiss or switch (Boring Notch roadmap).
- Lock screen widgets and floating bar on external displays (Atoll, Vibe Island).
- Sound packs and per-event sounds, muted when terminal focused (Vibe Island, lazyNotch).
- Quiet hours and smart suppress (CodeIsland).
- Phone and watch relay (CodeIsland, Pushary).

## 6. Where Notchfly stands

I did not re-read PRODUCT.md for this pass; the brief says Fleet already has permission requests, usage/cost, creatures and
Dispatch for Herdr/tmux. So parity items below are checks, not new builds. Notchfly's real differentiators versus the field:
Day/Music/Screens/Dispatch beyond monitoring, and Herdr-awareness (only CodeIsland also names Herdr).

## 7. Ranked candidate features for Notchfly

Format: name; source products; problem; fit; effort; risks.

1. **Smart alert suppression (do not pop for the session you are looking at)**
   - Sources: CodeIsland (https://dev.to/krisying/i-turned-my-macbooks-notch-into-a-control-center-for-ai-coding-agents-2o57),
     lazyNotch sound muting when terminal focused.
   - Problem: alert noise is the quickest way to make a quiet notch app annoying.
   - Fit: high. Directly serves "quiet until it matters".
   - Effort: S to M. Frontmost-app and window title or pane id check; Herdr/tmux pane focus is the precise case.
   - Risks: needs Accessibility or AppleScript for window-level precision; degrade gracefully to app-level.

2. **Approval ergonomics bundle: keyboard approve/deny, option keys 1..9, batch "Allow all (N)", hold-to-confirm for destructive**
   - Sources: Vibe Island (Cmd+Y/N), Pushary Isle (global shortcuts, Cmd+1..9), ClaudeNotch (batch, Touch ID/hold).
   - Problem: with several agents, permission requests stack up; mouse-only approval is slow, one-tap batch is risky.
   - Fit: high. The paid core of Vibe Island is exactly approvals and jump.
   - Effort: S for shortcuts (note the project already has a Cmd+Return answer), M for batch and hold-to-confirm.
   - Risks: accidental approval of destructive commands; global hotkeys conflict (memory says hotkeys were turned off by
     decision, so keep opt-in and notch-scoped).

3. **Plan and diff preview inside the approval card**
   - Sources: Vibe Island (plan review with Markdown), ClaudeNotch (inline diff), Claude Island (markdown chat).
   - Problem: approving blind is unsafe; people hop to the terminal just to read.
   - Fit: med-high. Fits the drop-down panel; keep it to a compact, scrollable preview.
   - Effort: M.
   - Risks: panel height; syntax rendering cost; secrets visible on screen sharing.

4. **Honest per-agent capability indicator ("approvals work / observe only / needs /hooks trust")**
   - Sources: failure modes in Open Island, CodeIsland, lazyNotch README (Codex hook trust, PreToolUse bypass, read-only agents).
   - Problem: silent coverage gaps make users believe approvals are handled when they are not.
   - Fit: high. Trust and clarity; cheap differentiator because competitors only document it in READMEs.
   - Effort: S.
   - Risks: needs ongoing upkeep as Codex hooks change.

5. **Fail-open hooks and a "hooks health" check**
   - Sources: Open Island (fail open), ClaudeNotch (falls back to normal prompts), CodeIsland setup friction.
   - Problem: a crashed notch app must never block an agent; users need to know when hooks are not firing.
   - Fit: high. Safety principle.
   - Effort: S to M.
   - Risks: low.

6. **Precise jump-back to the exact Herdr/tmux pane or IDE window**
   - Sources: Vibe Island (20+ terminals, split panes), CodeIsland (tmux/zellij/Herdr), Open Island.
   - Problem: finding which pane an agent is blocked in.
   - Fit: high; Notchfly is already Herdr-aware, so likely partly built. Audit against these products' terminal matrix.
   - Effort: S (audit) to M (more terminals).
   - Risks: AppleScript/Accessibility permission per terminal.

7. **Closed-notch glanceable state with one attention glyph and optional collapsed quota readout**
   - Sources: Atoll live activities, Vibe Island collapsed usage, Agent Island commenter ("blocked, waiting, running, done,
     failed matters more than UI polish").
   - Problem: glance should answer "does anything need me" in under a second within 185 pt.
   - Fit: high. Likely exists; verify that the five states are distinct without relying on colour alone.
   - Effort: S.
   - Risks: do not add more clutter to the closed state; no colour changes without asking (project rule).

8. **Battery and idle-CPU budget as a visible product promise**
   - Sources: NotchNook battery complaints, Boring Notch CPU fix, Product Hunt comment, Vibe Island "<100 MB".
   - Problem: the top real complaint about the category.
   - Fit: high. Cheap to measure, strong trust signal.
   - Effort: S to M (profile, pause animation when idle or on fullscreen/battery saver).
   - Risks: creature animation costs; need a low-power mode that freezes sprites.

9. **Behaviour around fullscreen, external displays and hover**
   - Sources: MacStories on NotchNook, MewNotch hover delay, Vibe Island floating bar, Boring Notch follow-active-display.
   - Problem: accidental open, covering fullscreen video, forced notch look on non-notch displays.
   - Fit: med-high. Cheap polish that avoids the known complaints.
   - Effort: S.
   - Risks: a floating bar for notch-less screens is a design addition; defer unless users ask.

10. **Per-event sound packs (muted when terminal focused)**
    - Sources: Vibe Island, lazyNotch, CodeIsland quiet hours.
    - Problem: eyes-off awareness when an agent finishes or blocks.
    - Fit: med. lazyNotch base already has sounds; add per-event and quiet hours.
    - Effort: S.
    - Risks: sound is polarising, keep default quiet.

11. **Quiet hours / Focus-aware suppression**
    - Sources: CodeIsland quiet hours, MediaMate Focus Filter.
    - Fit: med. Notchfly already has a Focus section; reuse it.
    - Effort: S.
    - Risks: low.

12. **Shelf for agent context: drag a file or screenshot onto an agent row to send it as context**
    - Sources: Coucou (drag onto a window), NotchDrop (shelf with expiry, Option-click delete), NotchNook tray.
    - Problem: handing an agent a file or image. Overlaps Screens.
    - Fit: med. Reuse Screens flow; do not build a general file shelf or AirDrop.
    - Effort: M.
    - Risks: sending file contents to an agent is user-initiated, so fine; keep expiry and safe-delete modifier if a shelf
      is kept at all.

13. **Opt-in relay of attention events to phone (ntfy/Bark local push), no account**
    - Sources: CodeIsland (ntfy/Bark/Telegram), Pushary Isle (cloud, account).
    - Problem: stepping away while agents block.
    - Fit: med-low as a default, med as opt-in. Answering remotely is a bigger step with data leaving the Mac.
    - Effort: M for notify-only; L for two-way.
    - Risks: privacy (commands and paths in pushes), so default off and notify-only without content.

14. **SSH remote monitoring**
    - Sources: Vibe Island.
    - Problem: agents running on remote boxes.
    - Fit: med for the target user (agent-heavy devs), but heavy.
    - Effort: L.
    - Risks: credentials, hooks on remote hosts, scope creep.

15. **Activity history and per-session cost/context**
    - Sources: ClaudeNotch, CodeIsland, lazyNotch (30-day cost).
    - Fit: med; Notchfly already has usage/cost. Only add per-session context fill if missing.
    - Effort: S to M.
    - Risks: low.

## 8. Do not copy

- Built-in chat panel and service pills (Stripe, Vercel, n8n): Coucou. Turns Notchfly into a launcher/chatbot, against the
  product principles.
- Cloud account for approvals: Pushary. Conflicts with local-first.
- HUD replacement, mirror/camera, weather, Bluetooth, battery HUD, CPU temp, terminal tab (Boring Notch, Atoll, NotchNook):
  general notch features unrelated to agents; they are also where the battery and permission complaints come from.
- Sentiment analysis that sends prompts to a provider (upstream lazyNotch): keep opt-in or off.
- Lock screen widgets: large effort, private APIs (SkyLight), little agent value.

## 9. Gaps in this research

- No independent Reddit or HN threads on the agent notch apps surfaced; the evidence is READMEs, product pages and dev.to
  posts written by the authors. Treat praise as unverified.
- Alcove, DynamicLake and TheNotch were not read from primary sources.
- GitHub issue lists for Claude Island, CodeIsland and Boring Notch were not opened; only counts and README caveats were used.
- Star and price figures are from the 2026-12-17 fetches and may change.
