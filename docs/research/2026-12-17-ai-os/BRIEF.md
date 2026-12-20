# Research brief — what can Notchfly take from "AI OS" products? (2026-12-17)

Notchfly is a native macOS SwiftUI/AppKit app that lives in the MacBook notch: an agent-first command surface for developers
who run several coding agents at once (Claude Code, Codex, Devin; Herdr/tmux aware). Read PRODUCT.md
for the full product brief and principles (glanceable first, general by default, sections optional, quiet until it matters).
Current sections: Fleet (agents as creatures, permission requests, usage/cost), Day (calendar, reminders, focus, notes), Music,
Screens (screenshots to agents), Rewrite (clipboard rewrite, off by default), Dispatch (start agents in Herdr/tmux).

Goal of this research round: find features from "AI OS" products, agent dashboards, notch apps and ambient AI tools that people
are building and talking about (GitHub, HN, Reddit, X, product sites, Dec 2026), and judge which would genuinely improve Notchfly.

Rules for every researcher:
- Cite sources (URL) for every product/feature claim. Prefer primary sources (repo README, product page, changelog). Note dates.
- Separate "what it does" from "fit for Notchfly". Fit = serves agent-heavy devs, fits a 185pt notch + drop-down panel, glanceable,
  doesn't turn Notchfly into a general launcher/chatbot, respects privacy (local-first, no uploading screens/clipboard silently).
- For each candidate feature: name, source products, what problem it solves, fit (high/med/low) with one-line reason, rough
  effort (S/M/L) given a native SwiftUI notch app, and risks (privacy, permissions, battery, scope creep).
- No personal details about the user in any web query. Read-only: don't edit project files except your own output file.
- Write your report to the output path you are given, and return a short summary (top 10 candidates) as your final message.
