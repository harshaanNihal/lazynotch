# Product

<!-- impeccable:product-schema 1 -->

## Platform

macos (native SwiftUI, AppKit panel anchored to the MacBook notch; not iOS, not web)

## Users
Developers on notched MacBooks who run several coding agents at once (Claude Code, Codex, Devin; optionally inside the Herdr terminal multiplexer, which also surfaces agents like Antigravity) and keep their day in macOS Calendar and Reminders. The notch is glanced at constantly while working in other apps, and opened for a few seconds at a time. lazyNotch is a production product for any such developer (decided 2026-12-04): the UI is general, never tuned to one person's taste or setup. Personalisation is a two-layer theme (a pack, then per-element Customize) and which sections are on.

## Product Purpose
A command surface in the notch for agent-heavy developers. It shows what the agent fleet is doing and what it needs, holds today's plan and focus, keeps your music in reach, and rewrites clipboard text on demand. Success: the user rarely has to switch to a terminal to know whether an agent is blocked, and never loses track of the day.

## Positioning
An agent-first notch: hooked directly into the user's agent CLIs and Claude profiles (with per-profile "Never touch"), Herdr-aware when Herdr is present, with optional sections the user turns on and off. Music is off on a new install; switched on, the notch keeps your music in view alongside your agents. It is still not a general clipboard utility: Screens exists so a screenshot can be handed to an agent.

## Operating Context
- Lives in the ~185pt-wide MacBook notch. The closed state has only small side ears; the expanded panel drops down below it.
- Agent events arrive via hooks -> Unix socket -> state machine. One entry per live agent session.
- Calendar/Reminders through EventKit; Rewrite runs `claude -p --model haiku` sandboxed in a clean environment.
- Local builds via `scripts/build-local.sh --install`, signed with a self-signed "lazyNotch" identity (or the older "Notchfly Local Dev" or "NotchDeck Local Dev") so permissions survive rebuilds (ad-hoc fallback resets them).

## Capabilities and Constraints
- Sections: **Fleet** (agents as creatures, activity, permission requests, usage/cost, signals, local service lights), **Day** (calendar, reminders, focus timer, notes), **Music** (system-wide Now Playing for Apple Music, Spotify and any app such as a browser, with artwork, scrubber and Prev / Play-Pause / Next from the notch; off on a new install, switched on in Settings > Extensions), **Screens** (recent screenshots; click to copy, drag into a terminal or onto a creature on the Fleet tab to type its path into that agent's prompt), **Rewrite** (clipboard rewrite chips incl. user chips, clipboard history, `>` commands; Opt-Cmd-R), **Dispatch** (start a Claude agent in a Herdr tab or a tmux window; only with Herdr or tmux). Rewrite and Dispatch share one tab and one prompt line: it rewrites by default, and `> agent` or the Agent chip makes it start an agent, with folder and profile as chips under the line. The line sits right under the headline in both modes, so switching never moves it. Each keeps its own toggle; the tab shows while either is on.
- Claude Code permission prompts answered from the notch are remembered: when you have allowed the same project-local rule three or more times, never denied it, and it is nothing dangerous, the card says "Allowed N times from the notch" under Don't ask again, and Approvals settings lists the rules asked most often. Codex and file edits get no hint.
- Sections must be **customizable**: each can be enabled or disabled in Settings; disabled sections disappear from the panel.
- Bundle identifier: `com.lazynotch.app` (preferences, the Keychain service and hook scoping depend on it).
- Profiles marked "Never touch" never get hooks, Rewrite or Dispatch. (On the maintainer's machine, `~/.claude` is one; this is a setting, not a hard-coded rule.)
- The public download is signed with a self-signed certificate and is not notarized (there is no paid Apple account), so it is installed with `site/install.sh`, and shipping it requires GPL-3.0 compliance (the upstream license).
- No auto-update: Sparkle is removed (it carried the original project's signing key). There is no update check unless you switch it on (Settings > General > Tell me about new versions, off by default): it asks GitHub once a day for the latest release number and downloads nothing. Shipping updates needs its own feed and key, or a store; no App Store yet.

## Brand Commitments
- Name must contain the word "notch" so it is findable. Name: **lazyNotch**. Formerly NotchDeck, then Notchfly (renamed 2026-12-10 and 2026-12-22).
- The grass island is retired; the identity is the night field with glowing creatures. The upstream pixel mascots return as optional mascots, a part of the theme (DESIGN.md), isolated in `Extensions/Mascots/`.
- Theming is one system with two ways in, Settings > Appearance > Theme > Presets and Mix your own. A preset is a whole look: twenty packs (Night, Daylight, Minimal Mono, Neo Mirai, Lab, Fern, Velvet, Linen, Phosphor, Constellation, Sticker, Volt Brutal, Volt Paper, Swiss Signal, Swiss Carbon, Prism, Quartz, Omarchy, Clawdius, Clawdius Light) and whatever the user saves. Mix your own swaps one part at a time: window, background, mascots, font, feel and colours. Every pack is always available; none is an extension. Match system appearance swaps a pack for its dark or light twin (Night and Daylight, Velvet and Linen, Volt Brutal and Volt Paper, Swiss Carbon and Swiss Signal, Prism and Quartz, Clawdius and Clawdius Light), and Save as preset keeps a mix, mascots included, as the first card in the gallery. Every pack obeys the theme contract in DESIGN.md. Amber, the needs-you colour, is reserved and never offered as an accent.

## Evidence on Hand
- Real data only: live agent sessions, real calendar/reminders, real usage numbers. No fabricated stats in the UI.

## Product Principles
1. Glanceable first: the closed notch must answer "does anything need me?" without opening.
2. General by default: anything specific to one setup (ports, profiles, tools) is a user setting, never hard-coded.
3. Sections are optional: nothing in the panel the user hasn't chosen to keep.
4. Quiet until it matters: attention is spent only on blocked agents, permission requests, and imminent events.
