# Product

<!-- impeccable:product-schema 1 -->

## Platform

macos (native SwiftUI, AppKit panel anchored to the MacBook notch; not iOS, not web)

## Users
One person: the owner, a developer who runs many coding agents in parallel (Claude Code across several profiles, Antigravity, the Herdr terminal multiplexer) and keeps their day in macOS Calendar and Reminders. The notch is glanced at constantly while working in other apps, and opened for a few seconds at a time.

## Product Purpose
A personal command surface in the notch. It shows what the agent fleet is doing and what it needs, holds today's plan and focus, and rewrites clipboard text on demand. Success: the owner rarely has to switch to a terminal to know whether an agent is blocked, and never loses track of the day.

## Positioning
Built for one person's setup, not a general notch utility: hooked directly into the owner's agent CLIs and profiles, scoped to their personal Claude profile only, with sections the owner turns on and off.

## Operating Context
- Lives in the ~185pt-wide MacBook notch. The closed state has only small side ears; the expanded panel drops down below it.
- Agent events arrive via hooks -> Unix socket -> state machine. One entry per live agent session.
- Calendar/Reminders through EventKit; Rewrite runs `claude -p --model haiku` sandboxed in a clean environment.
- Local, ad-hoc signed builds via `scripts/build-local.sh --install`; TCC prompts recur after each rebuild.

## Capabilities and Constraints
- Sections (confirmed, 2026-12-02): **Agent fleet** (sessions, activity, permission requests, usage/cost), **Day & focus** (calendar, reminders, focus timer, notes), **Rewrite** (formerly "Ask"/writing helper: clipboard rewrite chips + custom instruction, global shortcut Opt-Cmd-R).
- Sections must be **customizable**: each can be enabled or disabled in Settings; disabled sections disappear from the panel.
- Markets/Project A integration was not selected.
- Bundle identifier stays `com.ruban.notchi` (preferences and hook scoping depend on it).
- Must never touch the work Claude profile `~/.claude`.
- No auto-update (Sparkle disabled); no App Store.

## Brand Commitments
- Name must contain the word "notch" so it is findable. Working name: **NotchDeck** (sections are cards dealt into the deck).
- The upstream pixel mascots and grass island are retired: the owner chose to replace them with an identity of their own.

## Evidence on Hand
- Real data only: live agent sessions, real calendar/reminders, real usage numbers. No fabricated stats in the UI.

## Product Principles
1. Glanceable first: the closed notch must answer "does anything need me?" without opening.
2. One person's tool: favour the owner's actual workflow over general-purpose options.
3. Sections are optional: nothing in the panel the owner hasn't chosen to keep.
4. Quiet until it matters: attention is spent only on blocked agents, permission requests, and imminent events.
