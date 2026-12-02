# Rules for every implementer (read fully before touching code)

You are implementing one workstream of NotchDeck, a macOS SwiftUI app that lives in the MacBook notch and watches AI coding agents (Claude Code, Codex, Devin, Herdr-hosted agents). It is a GPL-3.0 fork that will ship to other developers. A planner wrote your workstream plan; follow it exactly. When the plan and the code disagree, the code is the truth: adapt minimally and write down what you changed and why in your report.

## Where you work
- Your git worktree and branch are named in your workstream plan. Work only inside that worktree.
- Swift sources: `notchi/notchi/` (new `.swift` files anywhere under it are auto-included; the project uses Xcode synchronized groups, so never edit `project.pbxproj` unless the plan says so).
- Tests: `notchi/Tests/` (XCTest target named `Tests`, new files auto-included).
- Read `README.md`, `PRODUCT.md`, `DESIGN.md` first.

## Commands you may run
Only these. Anything else will be denied.
- Build: `xcodebuild -project notchi/notchi.xcodeproj -scheme notchi -configuration Release -derivedDataPath build CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO build`
- Tests: `xcodebuild test -project notchi/notchi.xcodeproj -scheme notchi -derivedDataPath build -only-testing:Tests/<ClassName> CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO` (repeat `-only-testing:` per class). Run the full suite (no `-only-testing`) once at the end.
- Read-only helpers: `ls`, `cat`, `head`, `tail`, `grep`, `rg`, `find`, `wc`, `sed -n`.
- Git: `git status`, `git diff`, `git log`, `git add`, `git rm`, `git mv`, `git commit`. Never `git push`, `git reset --hard`, `git checkout` of other branches, or anything touching remotes.

## Hard rules
1. Never install or launch the app, never write to `/Applications`, `~/Library`, `~/.claude*`, `~/.gemini`, or any file outside your worktree.
2. Never hard-code anything specific to one user (ports, profile names, paths under a home folder, project names). Everything user-specific is a setting.
3. Profiles marked "Never touch" (`ClaudeAccountStore.excludedKeys()`) must never be written to, launched under, or read for credentials.
4. Design system (see `DESIGN.md`, tokens in `notchi/notchi/Views/GlowPetView.swift` `NightPalette`): text uses `TerminalColors.primaryText` / `secondaryText`; amber `NightPalette.needsYou` is reserved for "this needs the user now"; lime `NightPalette.glow` means alive/OK; `TerminalColors.red` for errors; type via `.panelFont(size:weight:)` (SF Pro Rounded). No new colours, no gradients, no emoji or Unicode glyphs as icons (use SF Symbols).
5. Keep changes minimal and in the existing code style. No new dependencies. No speculative abstractions. Prefer deleting to adding.
6. Every new piece of logic gets one small XCTest class that would fail if the logic broke. Test behaviour, not implementation.
7. Do not add entries to `Localizable.xcstrings` (the localization coverage test requires five languages per key). Use `String(localized:)` / `LocalizedStringKey` as the surrounding code does.
8. `UsageDisplayTests.testTokenFormatterUsesCompactSuffixes` already fails before your change. Every other test must pass.
9. Accessibility: every new control has an accessibility label; respect `accessibilityReduceMotion`.
10. Touch only the files your plan lists as owned. If you must touch another file, make the smallest possible insertion and list it in your report. Other implementers are editing other files in parallel.

## Finish
1. Build succeeds; your new tests pass; full suite has no new failures.
2. Commit on your branch: message `<type>(<scope>): <summary>` with a short body. One or a few focused commits. Stage files by explicit path (`git add path/one path/two`), never `git add -A` or `git add .`, and never stage `build/` or `REPORT.md`.
3. Write `REPORT.md` in the worktree root (do NOT commit it) containing: commit hashes, files changed, what each acceptance criterion's status is (done / partial / not done + why), exact test counts (passed/failed, which failed), and anything the planner must know (deviations, risks, follow-ups).
