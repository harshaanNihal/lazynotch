# Product

<!-- impeccable:product-schema 1 -->

## Platform

macos (native SwiftUI, AppKit panel anchored to the MacBook notch; not iOS, not web)

## Users
Developers on notched MacBooks who run several coding agents at once (Claude Code, Codex, Devin; optionally inside the Herdr terminal multiplexer, which also surfaces agents like Antigravity) and keep their day in macOS Calendar and Reminders. The notch is glanced at constantly while working in other apps, and opened for a few seconds at a time. It started as one developer's personal fork and is planned to ship to others (2026-12-02), so nothing may assume one person's setup.

## Product Purpose
A personal command surface in the notch. It shows what the agent fleet is doing and what it needs, holds today's plan and focus, and rewrites clipboard text on demand. Success: the user rarely has to switch to a terminal to know whether an agent is blocked, and never loses track of the day.

## Positioning
An agent-first notch: hooked directly into the user's agent CLIs and Claude profiles (with per-profile "Never touch"), Herdr-aware when Herdr is present, with optional sections the user turns on and off. Not a general media/clipboard notch utility.

## Operating Context
- Lives in the ~185pt-wide MacBook notch. The closed state has only small side ears; the expanded panel drops down below it.
- Agent events arrive via hooks -> Unix socket -> state machine. One entry per live agent session.
- Calendar/Reminders through EventKit; Rewrite runs `claude -p --model haiku` sandboxed in a clean environment.
- Local builds via `scripts/build-local.sh --install`, signed with a self-signed "NotchDeck Local Dev" identity so permissions survive rebuilds (ad-hoc fallback resets them).

## Capabilities and Constraints
- Sections: **Fleet** (agents as creatures, activity, permission requests, usage/cost, signals, local service lights), **Day** (calendar, reminders, focus timer, notes), **Rewrite** (clipboard rewrite chips incl. user chips, clipboard history, `>` commands; Opt-Cmd-R), **Dispatch** (start a Claude agent in a Herdr tab; only with Herdr).
- Sections must be **customizable**: each can be enabled or disabled in Settings; disabled sections disappear from the panel.
- Bundle identifier stays `com.ruban.notchi` (preferences and hook scoping depend on it).
- Profiles marked "Never touch" never get hooks, Rewrite or Dispatch. (The original owner's `~/.claude` work profile is one.)
- Shipping requires its own bundle ID, Developer ID signing and notarization, and GPL-3.0 compliance (the upstream license).
- No auto-update: Sparkle is removed (it carried upstream Notchi's signing key). Shipping needs its own feed and key, or a store; no App Store yet.

## Brand Commitments
- Name must contain the word "notch" so it is findable. Working name: **NotchDeck** (sections are cards dealt into the deck).
- The upstream pixel mascots and grass island are retired: the owner chose to replace them with an identity of their own.

## Evidence on Hand
- Real data only: live agent sessions, real calendar/reminders, real usage numbers. No fabricated stats in the UI.

## Product Principles
1. Glanceable first: the closed notch must answer "does anything need me?" without opening.
2. General by default: anything specific to one setup (ports, profiles, tools) is a user setting, never hard-coded.
3. Sections are optional: nothing in the panel the owner hasn't chosen to keep.
4. Quiet until it matters: attention is spent only on blocked agents, permission requests, and imminent events.
