# Rules for every fix worker (Waves 1-3) (Notchfly repo)

Repo: /Users/you/workspace/lazynotch (macOS Swift/SwiftUI app; Xcode project lazynotch/lazynotch.xcodeproj, scheme `lazynotch`, sources lazynotch/lazynotch/, tests lazynotch/Tests/). Base branch: `planner`.

## Setup
- Create your own worktree and branch, then work ONLY in it:
  `git -C /Users/you/workspace/lazynotch worktree add .claude/worktrees/<name> -b review/<name> planner`
- Never touch other worktrees or branches. `review/ear-fps` belongs to separate work.
- Never edit the main checkout at /Users/you/workspace/lazynotch itself.

## How to fix
- Read your unit's findings file (path given in your brief) for context, then read the real code. If a finding turns out to be wrong, say so and skip it.
- For each fix, write a behavior-level regression test first (it fails before the fix and passes after). Assert observable results, not internals.
- Make the smallest change that fixes the root cause. Match existing patterns. `@MainActor` is the default isolation (project-wide).
- Tests must never touch real user state: `UserDefaults.standard`, `~/.claude`, the keychain, or the network. Use `UserDefaults(suiteName:)`, temp dirs and injected seams, as the existing tests do.
- No new dependencies. No drive-by refactors or reformatting. Don't change colours or UI design.

## Running tests (from your worktree)
- Focused while iterating:
  `xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -destination platform=macOS -derivedDataPath build/test/DerivedData CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -only-testing:Tests/<SuiteName>`
- Before you finish, run the full suite once: `CI=1 ./scripts/test.sh all`. It must pass. Report the totals.
- Builds are slow, so batch your changes before rebuilding.

## Commits
- One commit per fix, in conventional style, e.g. `fix(usage): stop Codex cost double-counting re-sent token events`.
- The body says what was wrong and how it's tested.
- End every commit message with:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

## Don't
Don't launch or install the app, merge, push, bump the version, or delete your worktree.

## Final report (your last message)
- Branch and worktree path.
- Commits (hash + subject).
- Tests: focused and full-suite results with counts.
- Findings you skipped or couldn't fix, and why.
- Anything the reviewer should look at closely (risky lines, behavior changes).
