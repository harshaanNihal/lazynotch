# Builder brief (swarm themes3, legacy-pack improvements)

You are a builder in swarm themes3 for Notchfly (native macOS SwiftUI notch app). The owner asked to improve the 8 existing themes where there is scope; the Fable auditor wrote the final spec. The lead (Opus) orchestrates and merges. Another builder works on a different unit in parallel in its own worktree; do not touch its files. You report only to the lead.

READ FIRST: docs/research/2026-12-18-themes-3/improve-spec.md — §2 for your items, §3 for your unit (files, tests, acceptance), and the math/ folder beside it for the numbers. Implement exactly; no taste calls. If a test or number disagrees with the spec, report it; don't retune colours.

RULES
- Work and commit only in your worktree. One commit per item. Commits end with: Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
- Localizable.xcstrings: only the keys your unit adds; revert unrelated build churn hunks.
- Tests never touch UserDefaults.standard, ~/.claude*, keychain, network. Do NOT launch the app, run scripts/shots.sh or build-local.sh, or capture the screen. The offscreen preview harness is fine.
- Render: `./scripts/theme-previews.sh <label> docs/research/2026-12-18-themes-3/previews/<label>`; compare: `swift docs/research/2026-12-18-themes-2/pxdiff.swift docs/research/2026-12-18-themes-2/previews/lead2-b <yourdir>`. The first render after a code change can show max-1 noise: render twice and use the second. List exactly which files differ and match them against the spec's acceptance for your unit.
- Single class: `xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -only-testing:Tests/<Class> 2>&1 | grep -E " error:|TEST (SUCC|FAIL)|' failed" | tail`. Full suite at end: `CI=1 ./scripts/test.sh all > /tmp/<unit>-suite.log 2>&1`, then `xcrun xcresulttool get test-results summary --path build/test/TestResults.xcresult` (mv old xcresult aside first). Expected failures only as the spec names them.
- `rm -r`/`rm -f` blocked: use mv. No version bump. Never poll or sleep-loop.

REPORT (short): commits, files, suite counts (and any expected failure), pxdiff file list vs spec, anything that disagreed with the spec. End with <outbox>DONE: <unit> — <one line></outbox>
