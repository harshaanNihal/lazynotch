# Rules for every implementer (read fully before touching code)

You are implementing one workstream of NotchDeck, a macOS SwiftUI app that lives in the MacBook notch and watches AI coding agents (Claude Code, Codex, Devin, Herdr-hosted agents). It is a GPL-3.0 fork that will ship to other developers. A planner wrote your workstream plan; follow it exactly. When the plan and the code disagree, the code is the truth: adapt minimally and write down what you changed and why in your report.

## Where you work
- Your git worktree and branch are named in your workstream plan. Work only inside that worktree.
- Swift sources: `lazynotch/lazynotch/` (new `.swift` files anywhere under it are auto-included; the project uses Xcode synchronized groups, so never edit `project.pbxproj` unless the plan says so).
- Tests: `lazynotch/Tests/` (XCTest target named `Tests`, new files auto-included).
- Read `README.md`, `PRODUCT.md`, `DESIGN.md` first.

## Commands you may run
Only these. Anything else will be denied.
- Build: `xcodebuild -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -configuration Release -derivedDataPath build CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO build`
- Tests: `xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -derivedDataPath build -only-testing:Tests/<ClassName> CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO` (repeat `-only-testing:` per class). Run only the test classes for your area (`-only-testing:`), plus `LocalizationCoverageTests` if you touched strings. The planner runs the full suite after merging.
- Read-only helpers: `ls`, `cat`, `head`, `tail`, `grep`, `rg`, `find`, `wc`, `sed -n`.
- Git: read-only only (`git status`, `git diff`, `git log`). Do NOT `git add`, `git commit`, `git rm` or `git mv` (your sandbox cannot write git metadata; the planner reviews and commits your work). Delete files with your file tools instead of `git rm`. Never `git push` or touch remotes.

## Hard rules
1. Never install or launch the app, never write to `/Applications`, `~/Library`, `~/.claude*`, `~/.gemini`, or any file outside your worktree.
2. Never hard-code anything specific to one user (ports, profile names, paths under a home folder, project names). Everything user-specific is a setting.
3. Profiles marked "Never touch" (`ClaudeAccountStore.excludedKeys()`) must never be written to, launched under, or read for credentials.
4. Design system (see `DESIGN.md`, tokens in `lazynotch/lazynotch/Views/GlowPetView.swift` `NightPalette`): text uses `TerminalColors.primaryText` / `secondaryText`; amber `NightPalette.needsYou` is reserved for "this needs the user now"; lime `NightPalette.glow` means alive/OK; `TerminalColors.red` for errors; type via `.panelFont(size:weight:)` (SF Pro Rounded). No new colours, no gradients, no emoji or Unicode glyphs as icons (use SF Symbols).
5. Keep changes minimal and in the existing code style. No new dependencies. No speculative abstractions. Prefer deleting to adding.
6. Every new piece of logic gets one small XCTest class that would fail if the logic broke. Test behaviour, not implementation.
7. Avoid new user-visible strings where you can. Any new `String(localized:)` key must be added to `lazynotch/lazynotch/Localizable.xcstrings` with translations for ja, ko, vi, zh-Hans and zh-Hant in the same change, or `LocalizationCoverageTests` fails.
8. The full suite passes before your change (1384 tests on planner). Every test must still pass.
9. Accessibility: every new control has an accessibility label; respect `accessibilityReduceMotion`.
10. Touch only the files your plan lists as owned. If you must touch another file, make the smallest possible insertion and list it in your report. Other implementers are editing other files in parallel.

## Finish
1. Build succeeds; your new tests and the test classes for your area pass (the planner runs the full suite).
2. Do not commit. Leave your changes in the working tree; the planner reviews the diff and commits.
3. Write `REPORT.md` in the worktree root (do NOT commit it) containing: a proposed commit message (`<type>(<scope>): <summary>` plus a short body), files changed, what each acceptance criterion's status is (done / partial / not done + why), exact test counts (passed/failed, which failed), and anything the planner must know (deviations, risks, follow-ups).
