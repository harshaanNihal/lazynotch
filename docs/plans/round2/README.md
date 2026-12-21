# Round-two implementation plan

Source ideas: `docs/ideas/round2/` (Opus O1–O8, Fable F1–F6, Gemini G1–G7).
Roles: Claude Opus plans, orchestrates, merges and verifies. Fable advises (reviews plans and merges). Gemini 4 Hydrogen agents implement, each in its own git worktree, following `00-rules.md` plus one workstream plan. Tier per workstream: low / medium for well-specified work, high for security-sensitive or geometry-heavy work.

## Deferred, with reasons
| Idea | Why not now |
|---|---|
| F1 / O8 relay and phone approvals | Needs a hosted server and an iOS app; a remote "approve" is a remote-code-execution button. Revisit after A3 (policy) and A2 (health) exist. |
| F6 team pack (MDM, OpenTelemetry) | No users yet. |
| F5 declarative adapters | Rewrites the path every hook event takes; too risky to delegate before A2 can detect breakage. |
| F3 compatibility feed | Needs a hosted feed; Sparkle is disabled. The health half lives in A2. |
| O3 replace python3 in hooks | Users of Claude Code on macOS almost always have Command Line Tools (git needs them). A2 detects and explains the missing case instead. |
| G7 over SSH | Local discovery only (C3). |
| Gemini "cut Day and Rewrite" | Conflicts with the owner's request; replaced by O6 (new installs start lean). |

## Waves (merge order matters; each wave branches from the merged result of the previous one)
### Wave A — independent foundations (merge order: A1, A4, A2, A3)
- A1 removals: sentiment analysis, leftover island settings, one name (medium)
- A2 Connection Doctor (O2 + F3 health) (medium)
- A3 risk cards, approve-all-read-only (user click), audit log (G3 + F2) (high). Automatic approval is deferred until the classifier has been used and reviewed.
- A4 burn-pace and prompt-cache guardrails (G6) (low). Loop detection cut: Claude/Devin hooks don't report tool failures.

### Wave B — trust, setup and triage
- B1 consent-first onboarding with live test + lean defaults (O1 + O6) (medium)
- B2 "What NotchDeck touches" page + full uninstall + Keychain and live-quota opt-in (O4 + O5 + Fable's stop) (medium)
- B3 Merge Guard: collisions, diff badge, worktree option in Dispatch (G1 + F4) (high)
- B4 keyboard triage + accessibility cues (G5 + O7) (medium)

### Wave C — reach
- C1 terminal backends: tmux, iTerm2, Kitty, Ghostty jump, reply and dispatch (G2) (high)
- C2 floating pill on external and notchless displays (G4) (high)
- C3 local hookless agent discovery (G7 local) (medium)

## Verification per merge
Build, full test suite (only the known `testTokenFormatterUsesCompactSuffixes` failure allowed), install, screenshot via `NOTCHDECK_OPEN`, and re-check that `~/.claude/settings.json` is unchanged (sha prefix `e72945d3d9666637`, no `lazynotch-hook`).
