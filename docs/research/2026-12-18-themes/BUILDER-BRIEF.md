# Builder brief (swarm themes-df47)

You are a builder in agent swarm themes-df47 improving Notchfly's theme system (native macOS SwiftUI notch app). The design advisor `fable` wrote the spec; the lead (Opus) orchestrates and merges. You report only to the lead. Other builders work in parallel on other units in their own worktrees; do not touch their files.

READ FIRST: docs/research/2026-12-18-themes/decision.md (whole file; your unit is in section D, its spec in A/B/C), then DESIGN.md and the code you touch. inventory.md in the same folder maps the theme code.

DECISIONS ALREADY MADE BY THE LEAD (override decision.md where they differ):
- E1 names: keep "Velvet" and "Linen".
- E2 Increase Contrast fix (S5/U8): NOT approved yet — existing packs keep every colour. Linen therefore ships with the A4 fallback inks as its BASE inks: needsYouInk #784B00 and fault #A7191F.
- E3 signature reuse: yes (Velvet reuses Night's glow reveal, Linen reuses Fern's paper grain), via the gates named in A6.
- No existing pack's values change. Provider brand colours, amber (needs-you only), Fault Red (failure only), true-black band, and DESIGN.md Don'ts are binding.

RULES
- Work and commit ONLY in your worktree. New Swift files need no project edit (synchronized folders).
- Never commit `Localizable.xcstrings` (builds may rewrite it: `git checkout -- lazynotch/lazynotch/Localizable.xcstrings` before committing). Use String(localized:) / LocalizedStringKey with English text and LIST new keys in your report.
- Tests never touch UserDefaults.standard (inject a suite), ~/.claude*, keychain, network. Do NOT launch the app, run scripts/shots.sh or build-local.sh, or capture the screen.
- Test command (adapt class list): cd <worktree> && xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -only-testing:Tests/<Class> ... 2>&1 | grep -E " error:|TEST (SUCC|FAIL)|' failed" | tail
- `rm -r`/`rm -f` are blocked; use mv to a temp dir.
- No version bump. Commits end with: Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
- How to wait: never poll or sleep-loop. Finish, then end your turn.

REPORT (short): commits (hash + subject), files, tests run + result, new localized keys, any deviation from decision.md and why, anything the lead must resolve at merge. End with:
<outbox>DONE: <unit> — <one line></outbox>
