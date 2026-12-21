# Hygiene sweep: /Users/you/workspace/lazynotch

Read-only sweep. HEAD = 3eba378 on branch `planner`. 774 tracked files. No edits, builds, or tests.

## 1. Rename leftovers

### User-facing leftovers (should change)
| Location | Evidence |
|---|---|
| `CONTRIBUTING.md:1` | `# Contributing to lazyNotch` (README is Notchfly) |
| `.github/ISSUE_TEMPLATE/bug_report.yml:2,19` | "Something in lazyNotch is broken"; label "lazyNotch version" |
| `.github/ISSUE_TEMPLATE/feature_request.yml:2,8,16` | "Suggest an idea ... for lazyNotch"; "What would you like lazyNotch to do?" |
| `.github/workflows/release.yml:195` | `hdiutil create -volname "lazyNotch"` (DMG volume name) |
| `.github/workflows/release.yml:88,176,193-259` | Release artifacts and asset names `lazyNotch-$VERSION.dmg/.md`, `export/lazyNotch.app` |
| `website/src/components/Hero.astro:11,13` | alt "lazyNotch app icon"; `<h1>lazyNotch</h1>` |
| `website/src/components/Nav.astro:4` | `logo-label` "lazyNotch" |
| `website/src/pages/index.astro:11` | `<Base title="lazyNotch" ...>` |
| `website/src/pages/terms.astro:7,14,17,23` | "Terms of Service — lazyNotch"; "By downloading or using lazyNotch" |
| `website/src/pages/privacy.astro:7,14,17,20,23` | "Privacy Policy — lazyNotch"; "lazyNotch runs entirely on your Mac" |
| `website/src/components/Footer.astro:12`, `website/src/lib/releaseMetadata.ts:9` | Link to github.com/sk-ruban/notchi |
| `lazynotch/lazynotch/Localizable.xcstrings` | 6 English-source keys with "lazyNotch" (see table below) |

`Localizable.xcstrings` detail. The 6 English keys below have `extractionState: "stale"`. Swift has no reference to them: `git grep` for "Quit lazyNotch", "Connected. lazyNotch has received", "Approve lazyNotch" and "Run **/hooks** and approve all 3 lazyNotch" returns nothing outside the JSON.
- `Approve lazyNotch’s hooks to show your Codex mascot.`
- `Codex couldn’t find all three lazyNotch hooks. ...`
- `Codex reports that lazyNotch’s hooks are disabled. ...`
- `Connected. lazyNotch has received activity from Codex.`
- `Quit lazyNotch`
- `Run **/hooks** and approve all 3 lazyNotch hooks`

These 6 keys have 5 translations each (ja, ko, vi, zh-Hans, zh-Hant), so 30 stale translated values. Those and the English keys are dead.

A live (extractionState none) key still carries the old name: `• ~/Library/Application Support/lazyNotch/ and NotchDeck/, ...`. Its literal is used at `lazynotch/lazynotch/Views/PrivacySettingsView.swift:385`. It is a path description, so it is partly intentional.

### Intentional mentions (not leftovers)
- `README.md:3` "Formerly NotchDeck (renamed 2026-12-10)."
- `README.md:57,58,62,68`; `DESIGN.md:316-317`; `lazynotch/lazynotch/Mascots/CREDITS.md:17`: upstream attribution to Notchi by sk-ruban.
- `lazynotch/lazynotch/Views/PrivacySettingsView.swift:310` "lazyNotch and NotchDeck are Notchfly's older names".
- `site/index.html:385` attribution "Started as a fork of Notchi by sk-ruban".

### Counts
| File | lazyNotch | lazynotch | NotchDeck | Notchfly |
|---|---|---|---|---|
| README.md | 5 | 10 | 1 | 10 |
| CONTRIBUTING.md | 1 | 8 | 0 | 0 |
| PRODUCT.md | 1 | 1 | 2 | 3 |
| DESIGN.md | 1 | 2 | 0 | 3 |
| THIRD_PARTY.md | 0 | 2 | 0 | 1 |
| lazynotch/Info.plist | 0 | 0 | 0 | 4 |
| Localizable.xcstrings | 72 | 52 | 6 | 261 |
| release.yml | 19 | 15 | 0 | 0 |
| website/ (src, config, package.json) | 19 | 0 | 0 | 0 |
| site/index.html | 1 (attribution) | 0 | 0 | 13 (capitalised) |

Swift, lazynotch/lazynotch and lazynotch/Tests (`git grep -c`):
- Lines with `lazyNotch`: 261 across 62 files.
- Lines with `lazynotch`: 452.
- Lines with `NotchDeck`: 38 (plus 6 in xcstrings).
- Lines with `Notchfly`: 78.

### Internal identifiers (fine, counted)
- Bundle id `com.lazynotch.app`, the `lazynotch` scheme and target, and `lazynotch.app` (`lazynotch/lazynotch.xcodeproj/xcshareddata/xcschemes/lazynotch.xcscheme:19`).
- `PRODUCT_BUNDLE_IDENTIFIER = com.lazynotch.app` in `project.pbxproj:364,402`.
- Socket path `~/Library/Application Support/lazyNotch/lazynotch.sock` (`SocketServer.swift:25`, `Resources/lazynotch-hook.sh:4`, `HookFile.swift:8`).
- Swift types: `LazyNotchStateMachine` (64), `LazyNotchEnabled` (49), `LazyNotchHooks` (24), `NotchDeckIntents.swift` (file), `lazyNotchApp.swift` (file), `lazynotch-hook.sh`, `lazynotch-codex-hook.sh`, `lazynotch-devin-hook.sh`.
- Legacy-cleanup paths: `Uninstaller.swift:274,279`; `CostLedger.swift:23,26`; `AppSettings.swift:467`; `CodexHookStatusService.swift:96`.

## 2. site/ vs website/

| | site/ | website/ |
|---|---|---|
| Contents | `index.html` + `img/` (8 PNG) | Astro project: `package.json` (name `lazynotch-website`), `src/`, `public/`, `release-notes-signed/` (21 files) |
| Branding | Notchfly (landing page) | lazyNotch (old) |
| Commits touching dir | 2 (latest 5fca4f9, 2026-12-10, "review(site): match privacy copy...") | 33 (latest c8bc85e, 2026-11-27) |
| Tracked deploy config | none | none (`.gitignore:52-54` ignores its build output) |
| Referenced by | nothing tracked (`git grep` for `site/` finds only `build-local.sh` in text) | `.github/workflows/test.yml:7,13` (path filter only); `scripts/create-release.sh:17-18` and `.github/workflows/release.yml:244-273` write `website/public/appcast.xml` and `website/release-notes-signed/` |
| README | no reference | no reference |

Both are live in the sense that each has recent work. Neither is deployed by a tracked workflow. `site/` is a single-file page with no tracked consumer. `website/` is consumed by the release pipeline (appcast and signed notes) but its page content is still lazyNotch-branded. `website/public/appcast.xml` is byte-identical to `docs/appcast.xml` (sha256 `f2626850...`), so one of the two copies is duplication.

`docs/CNAME` = the original update domain, so `docs/` (appcast) is served as GitHub Pages for the Sparkle feed.

## 3. TODO / FIXME / HACK / XXX in lazynotch/lazynotch/

- `git grep -E 'TODO|FIXME|HACK|XXX' -- lazynotch/lazynotch` gives 1 hit: `lazynotch/lazynotch/Services/SessionStore.swift:843`, `("api-server", "Grep", ["pattern": AnyCodable("TODO"), ...])`. This is demo data, not a task marker.
- Real markers in code: 0.
- Outside the target dir, one marker: `scripts/create-release.sh:20` `# TODO: Set your notarytool keychain profile name.`

## 4. Stale docs and version

### Release notes
- `docs/release-notes/` has 22 files, 1.0.0 to 1.3.2. Last commit 2026-11-27.
- `website/release-notes-signed/` has 21 files, `lazyNotch-1.0.1.md` to `lazyNotch-1.3.2.md`. No 1.0.0.
- Signed copies add a 3-line Sparkle header (`<!-- sparkle-sign-warning ... -->`). After stripping it, 20 of 21 bodies match `docs/release-notes/` exactly.
- Mismatch: `1.0.1`. The docs copy has an extra "Important for 1.0.0 users" block (8 lines differ) that the signed copy lacks.
- These are duplicates by design (the signed copy is what gets published). The 1.0.1 divergence is the only content drift found.

### Version
- HEAD `lazynotch/lazynotch.xcodeproj/project.pbxproj`: `MARKETING_VERSION = 0.16.0` (lines 363, 401), `CURRENT_PROJECT_VERSION = 22` (lines 347, 385). Matches the latest commit e72ba6d, "chore: version 0.16.0".
- Commit 175900b (2026-12-10, "chore: NotchDeck's own version 0.9.0 (pre-release)") changed `MARKETING_VERSION` from `1.3.2` to `0.9.0`. The version line was then bumped 0.9.0 to 0.16.0.
- Latest published release in HEAD: `docs/appcast.xml:15-16` = `sparkle:version 22`, `shortVersionString 1.3.2`. Release notes stop at 1.3.2 in HEAD.
- Tag `v1.3.3` exists (commit 74b8a27, 2026-12-05, "chore(release): prepare 1.3.3 (#214)"). That commit adds `docs/release-notes/1.3.3.md` and sets `CURRENT_PROJECT_VERSION = 23`. The tag is not an ancestor of HEAD (`git merge-base --is-ancestor v1.3.3 HEAD` fails). So the 1.3.3 release notes and appcast entry are absent from this branch.
- Build-number check: `.github/workflows/release.yml:68-76` fails if `CURRENT_PROJECT_VERSION` is `-le` the latest published `sparkle:version`. HEAD has 22 and the latest published is 22, so this check would fail on HEAD as it stands. Not run.

### docs/ dirs
| Dir | Files | Last commit | Notes |
|---|---|---|---|
| `docs/plans/` | 34 (round2, round3, round4) | 2026-12-04 | Mentions of lazyNotch/NotchDeck: 112 lines across plans, ideas, audits |
| `docs/ideas/` | 10 (round1 3, round2 7) | 2026-12-02 | |
| `docs/audits/` | 17 (2026-12-11 code-quality and design-review) | 2026-12-11 | Pairs like `CN.md` and `work-CN.md` (7 pairs) |
| `docs/release-notes/` | 22 | 2026-11-27 | See above |

- No live doc (`README.md`, `PRODUCT.md`, `DESIGN.md`, `CONTRIBUTING.md`, `THIRD_PARTY.md`) links into `docs/plans`, `docs/ideas` or `docs/audits`.
- No byte-identical doc files exist anywhere in the repo (sha256 scan: the only duplicate pair is the appcast pair in section 2).
- `docs/plans/round3/E1-remove-upstream-visuals.md:16` says the upstream `IslandWater`/terrain asset sets were removed. This makes `scripts/generate-backgrounds.py` stale (see section 5).

## 5. scripts/

| Script | Referenced by | Stale paths | Verdict |
|---|---|---|---|
| `build-local.sh` | `README.md:27`, `PRODUCT.md:22`, `site/index.html:274`, `docs/plans/round2/A1-removals.md:36` | none. Build output `lazynotch.app` matches scheme (`lazynotch.xcscheme:19`). Lines 33-35 deliberately remove legacy `lazyNotch.app`/`NotchDeck.app` | live |
| `build-mediaremote-adapter.sh` | `THIRD_PARTY.md:7` | none (`lazynotch/lazynotch/Resources` exists) | live |
| `create-release.sh` | none (no filename reference anywhere). CI has its own release path in `.github/workflows/release.yml` | `APP_NAME="lazyNotch"` (line 16) gives `export/lazyNotch.app` (line 31). The scheme's product is `lazynotch.app` (`lazynotch.xcscheme:19`; `PRODUCT_NAME = "$(TARGET_NAME)"`, pbxproj line 365). Line 20 is a TODO. Output paths `docs/appcast.xml`, `website/public/appcast.xml`, `website/release-notes-signed` exist | unreferenced; `.app` name mismatch |
| `energy_probe.sh` | none (no filename reference outside itself) | calls `fire_state.sh` (lines 40-67); paths exist; uses `/Applications/Notchfly.app` (line 69) and personal `CLAUDE_CONFIG_DIR=~/.claude-personal` | unreferenced; calls a live script |
| `fire_state.sh` | `energy_probe.sh:40-67`, `shots.sh:73` | line 48 uses `/Users/you/workspace/lazynotch/lazynotch/lazynotch/NotchShape.swift`, which does not exist (`lazynotch/lazynotch/NotchShape.swift` is real). Line 55 `DESIGN.md` path is valid. Socket path line 10 matches `SocketServer.swift:25` | live; one stale path |
| `shots.sh` | none by filename (grep hit only from text "shots show" in docs) | `lazynotch.app` (line 21) and Notchfly paths valid | unreferenced |
| `test.sh` | `.github/workflows/test.yml:50` (`./scripts/test.sh all`) | project and scheme exist | live |
| `generate-backgrounds.py` | none | reads `scripts/assets/backgrounds/tileset1.png` and `tileset2.png` (exist). Writes `IslandWater0..7` and outdoor `.imageset`s under `lazynotch/lazynotch/Assets.xcassets/`. None of these imagesets exist in the tree. Swift has no `IslandWater` reference | stale (outputs removed per E1 plan) |
| `refresh-devin-pricing.py` | none | output `lazynotch/lazynotch/Resources/devin-pricing-fallback.json` exists | unreferenced |

Also `scripts/assets/backgrounds/tileset1.png` (159,005 B) and `tileset2.png` (106,956 B) are inputs only to the stale `generate-backgrounds.py`.

## 6. Large tracked binaries

Tracked files at least 500 KB: 2.
- `lazynotch/lazynotch/Localizable.xcstrings` 948,086 B (text JSON, 1,078 keys). Needed.
- `lazynotch/lazynotch/Assets.xcassets/AppIcon.appiconset/icon_1024x1024.png` 890,389 B. Needed (AppIcon set).

Tracked files 100-500 KB, with references:
| File | Size | Refs | Needed? |
|---|---|---|---|
| `site/img/panel.png` | 454,128 | `site/index.html` (2) | yes, for `site/` |
| `lazynotch/lazynotch/Resources/MediaRemoteAdapter.bin` | 370,544 | `THIRD_PARTY.md:5`, code | yes |
| `assets/keychain-popup.png` | 357,700 | 0 | no reference |
| `AppIcon icon_512x512.png` | 191,072 | asset catalog | yes |
| `website/package-lock.json` | 161,550 (text) | npm | yes |
| `scripts/assets/backgrounds/tileset1.png` | 159,005 | `generate-backgrounds.py` | only for stale script |
| `site/img/fleet.png` | 146,589 | `site/index.html` | yes, for `site/` |
| `site/img/day.png` | 141,698 | `site/index.html` | yes, for `site/` |
| `website/public/app-icon.png` | 125,648 | `website/src` | yes |
| `site/img/usage.png` | 120,519 | `site/index.html` | yes, for `site/` |
| `scripts/assets/backgrounds/tileset2.png` | 106,956 | `generate-backgrounds.py` | only for stale script |
| `Resources/Fonts/AzeretMono.ttf` | 106,092 | code | yes |
| `lazynotch/Tests/SessionStoreTests.swift` | 103,381 (text) | tests | yes |

Unreferenced files in `assets/` (`git grep -F` by basename, excluding the file itself):
- `assets/keychain-popup.png`: 0 refs.
- `assets/emotion-settings.png`: 0 refs.
- `assets/download-macos.svg`: 0 refs.
- `assets/codex-setup.png`: 2 refs (README, one plan). Live.
- `assets/usage-dashboard.png`: 2 refs (`docs/release-notes/1.2.0.md`, signed 1.2.0 copy). Live.

No byte-identical binaries exist (sha256 scan).

## 7. CONTRIBUTING.md and repo links

- `git remote -v`:
  - `origin` = `https://github.com/sk-ruban/notchi` (fetch and push).
  - `mine` = `git@github.com:harshaanNihal/lazynotch.git`.
- `CONTRIBUTING.md:9` links `https://github.com/sk-ruban/notchi/issues`. `.github/ISSUE_TEMPLATE/config.yml:4` links `https://github.com/sk-ruban/notchi/blob/main/CONTRIBUTING.md`.
- The Notchfly repo URL appears only in `site/index.html:384` (3 hits, `harshaanNihal/lazynotch`).
- Other sk-ruban references, all as upstream: `README.md:62,68` (fork attribution), `.github/FUNDING.yml` (`github: sk-ruban`), `.github/workflows/release.yml:239` (download prefix `github.com/sk-ruban/notchi/releases`), `scripts/create-release.sh:296`, `docs/appcast.xml` and `website/public/appcast.xml` (6 enclosure URLs each).

So: `CONTRIBUTING.md` and the issue-template link point to upstream, not to the Notchfly remote `mine`. Whether that is right depends on where issues should go. The repo the README and site present as Notchfly is `harshaanNihal/lazynotch`, so the current links point to a different repo.

## Summary of dead / duplicated / stale

- Dead: `assets/keychain-popup.png`, `assets/emotion-settings.png`, `assets/download-macos.svg` (no refs); `scripts/generate-backgrounds.py` (outputs removed); `scripts/create-release.sh` (no refs; `.app` name mismatch); `scripts/shots.sh`, `scripts/energy_probe.sh`, `scripts/refresh-devin-pricing.py` (no filename refs from outside the scripts directory); 6 stale xcstrings keys (30 translations).
- Duplicated: `docs/appcast.xml` = `website/public/appcast.xml`; `docs/release-notes/` vs `website/release-notes-signed/` (20 of 21 identical bodies); `site/` vs `website/` (two landing pages).
- Stale: `docs/appcast.xml` and `docs/release-notes` stop at 1.3.2 while tag `v1.3.3` exists off-branch; `MARKETING_VERSION` 0.16.0 with `CURRENT_PROJECT_VERSION` 22 equals latest published build 22; `fire_state.sh:48` path; `website/` pages still say lazyNotch; `CONTRIBUTING.md:1` title.
