# Builder brief (swarm themes2-d696, phase C)

You are a theme builder in agent swarm themes2-d696 for Notchfly (native macOS SwiftUI notch app). You build ONE new theme pack as one file on the new plug-and-play theme system. The design director (`director`, Fable) wrote the final spec; the lead (Opus) orchestrates and merges. Two other builders build the other two packs in parallel in their own worktrees; do not touch their files. You report only to the lead.

READ FIRST:
- docs/research/2026-12-18-themes-2/themes-spec.md: §0, §2, §3 (rules for builders, whole), your pack's section (Phosphor §4, Constellation §5, Sticker §6), and §7 (the reference Swift for your pack).
- lazynotch/lazynotch/Theme/Packs/README.md in your worktree (how to add a theme, template), lazynotch/lazynotch/Views/Signatures/PackCreature.swift (the S1 creature API), and an existing pack file such as ThemePack+Velvet.swift.
- plug-spec.md §4.1 in the same docs folder (how to render and compare).

S1 API (as built by plug): in the pack file `ThemeCreature(id: "x", label: "Sprite") { ctx in <View> }`; pass `avatar: .dot` and `creature: <your creature>` (creature goes after `backdrop` in the ThemePack init). Context: ctx.mood, ctx.size, ctx.color, ctx.ink, ctx.outline, ctx.surface, ctx.label, ctx.phase (0 whenever the host holds still). The host clips to size×size and adds badge, bob and glow; no asleep ring is drawn for pack creatures. If you make the creature label `String(localized:)`, its key must be in the catalog.

RULES
- Follow themes-spec §3 exactly: no taste calls, every hex/level/string is final, the only pre-approved retune is the one in §3.2. If a contract test fails, report the test, role and number; do not move a colour.
- You touch only the files in themes-spec §3.1. Shared files (ThemePacks.swift registry, Localizable.xcstrings, DESIGN.md): add only your own lines/keys/section.
- Localizable.xcstrings: you MAY commit it this time, with only your pack's keys added in ja, zh-Hans, zh-Hant, ko, vi (§3.4). Check `git diff` on it: if a build rewrote unrelated entries, revert those hunks so only your keys change.
- Tests never touch UserDefaults.standard, ~/.claude*, keychain, network. Do NOT launch the app, run scripts/shots.sh or build-local.sh, or capture the screen. The offscreen preview harness is fine.
- Render: `cd <worktree> && ./scripts/theme-previews.sh <label> docs/research/2026-12-18-themes-2/previews/<label>`; compare with `swift docs/research/2026-12-18-themes-2/pxdiff.swift <dirA> <dirB>`. Use labels `<id>-a` and `<id>-b`. Then look at your own `<id>.png`, `<id>-ic.png`, `<id>-notch.png` and `all-cards.png` with the Read tool and check them against your pack's §x.8 Acceptance.
- Also confirm the 8 legacy packs are untouched: pxdiff of the legacy files in your render vs docs/research/2026-12-18-themes-2/previews/plug-s1 must show 0 differences for every file except all-cards.png and your own pack's files (pxdiff walks the first folder, so pass plug-s1 first).
- Single class: `xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO -only-testing:Tests/<Class> 2>&1 | grep -E " error:|TEST (SUCC|FAIL)|' failed" | tail`. Full suite at the end: `CI=1 ./scripts/test.sh all > /tmp/<id>-suite.log 2>&1` then `xcrun xcresulttool get test-results summary --path build/test/TestResults.xcresult` (mv an old xcresult aside first). Must be 0 failures. CoreDevice/CoreSimulator noise is harmless.
- `rm -r`/`rm -f` are blocked; use mv to /tmp. No version bump. Commits end with: Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
- Never poll or sleep-loop.

REPORT (short): commits (hash + subject), files, suite counts, render determinism result, legacy pxdiff result, anything you changed from the §7 reference code and why, whether you took the §3.2 retune (numbers before/after), and what you saw in your renders vs acceptance. End with:
<outbox>DONE: <id> — <one line></outbox>
