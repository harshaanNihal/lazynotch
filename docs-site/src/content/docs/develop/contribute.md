---
title: "Contribute"
description: "Pick the right route for your change, build lazyNotch locally, follow the repository rules and send a pull request."
---

Pick the right route for your change, build lazyNotch locally, follow the repository rules and send a pull request.

<dl class="glance">
<div><dt>Branch</dt><dd>Branch from <code>planner</code> and target <code>planner</code> on GitHub.</dd></div>
<div><dt>Needs</dt><dd>macOS 26.6 or later, Xcode 27.3 or later, and git. A ZIP download does not build.</dd></div>
<div><dt>Tests</dt><dd><code>CI=1 scripts/test.sh all</code></dd></div>
<div><dt>Licence</dt><dd>GPL-3.0-only</dd></div>
</dl>

## What you can add {#pick}

Choose the route that fits what you want to change or connect.

| What you want to add | What it touches | Where to start |
| --- | --- | --- |
| A theme | One Swift file in `lazynotch/lazynotch/Extensions/Themes/`, plus registry and string entries. | Start with `scripts/new-theme.sh` and follow [Build a theme](/lazynotch/docs/develop/theme.html). |
| An extension | A folder in `lazynotch/lazynotch/Extensions/` and a few registrations in `Extensions/Host/`. | Open an issue first. Then start with `scripts/new-extension.sh` and follow [Build an extension](/lazynotch/docs/develop/extension.html). |
| A connection from your own tool | Nothing in the app. Your own script, MCP client or local server. | Use signals or the Agent tools MCP server ([Agent tools](/lazynotch/docs/extensions/agent-tools.html)), or watch URLs in [Local services](/lazynotch/docs/extensions/local-services.html). |
| A fix, translation or docs page | The relevant app source, `lazynotch/lazynotch/Localizable.xcstrings` or files under `docs-site/src/content/docs/`. | Make the change on a branch from `planner`, test it and open a pull request. |

## Get it running {#setup}

You need macOS 26.6 or later, Xcode 27.3 or later, and git. Fork the repository on GitHub and clone your fork with git. A ZIP download does not build because the build script reads the commit count from git.

```sh title="Terminal"
git clone https://github.com/<your-username>/lazynotch.git
cd lazynotch
scripts/build-local.sh
```

Pass `--install` to replace `/Applications/lazyNotch.app` and launch it. See [Build, test and capture](/lazynotch/docs/develop/index.html#build-test) for signing notes, Xcode test commands and Debug capture flags.

## Your first theme, step by step {#theme-in-steps}

This path takes a new dark theme named Ember from scaffolding to a pull request. Every step is detailed in [Build a theme](/lazynotch/docs/develop/theme.html).

1. **Scaffold the pack.** Run `scripts/new-theme.sh ember "Ember" dark` (use `--dry-run` first to preview). The script creates `lazynotch/lazynotch/Extensions/Themes/ThemePack+Ember.swift`, adds `.ember,` to `ThemePack.allPacks` in `Theme/ThemePacks.swift` and adds a `ThemeExtension` entry to `ThemeExtension.all` in `Extensions/Host/ThemeExtension.swift`. See [Scaffold the pack](/lazynotch/docs/develop/theme.html#scaffold).
2. **Fill in the pack.** Replace the placeholder palette hexes and comment in `ThemePack+Ember.swift`, then set typography, avatar, corners, motion, glow and any optional backdrop, creature or framing. Keep the alive colour at least 25 degrees clear of amber, provider tones and fault, keep text inks at 4.5:1 on ground and well, and keep `slateDeep` and `bandSlateDeep` at 3:1 on ground and black. If you add a custom creature, set `avatar: .dot`. See [Fill in the pack](/lazynotch/docs/develop/theme.html#fields) and [Contrast rules](/lazynotch/docs/develop/theme.html#contrast).
3. <span class="tag">Optional</span> **Pair a light and dark twin.** Scaffold the second half, set `twinId` on each pack, set `colorScheme: .light` on the light pack and merge both pack ids into one `ThemeExtension` entry. See [Twins](/lazynotch/docs/develop/theme.html#twins).
4. **Add strings, fonts and pack lists.** Add `momentsLabel` (plus `accentLabel` if new, and the creature label if you enabled one) to `lazynotch/lazynotch/Localizable.xcstrings` in `ja`, `ko`, `vi`, `zh-Hans` and `zh-Hant`. Drop any custom `.ttf` font and its licence file into `Resources/Fonts/`. Update `DESIGN.md`, `PRODUCT.md` and `README.md` with the new pack. See [Strings and fonts](/lazynotch/docs/develop/theme.html#strings-fonts).
5. **Run tests and render previews.** Run `CI=1 scripts/test.sh all`, then run `scripts/theme-previews.sh ember-a /tmp/ember-a` and `scripts/theme-previews.sh ember-b /tmp/ember-b`. The two folders must match; a difference means something moves while it should be paused. Attach the images of your theme to the pull request. Optionally capture stills from a Debug build with `scripts/shots.sh --only ember`. See [Tests](/lazynotch/docs/develop/theme.html#tests) and [Capture stills](/lazynotch/docs/develop/theme.html#stills).
6. **Open the pull request.** Commit on a branch from `planner` and open a pull request targeting `planner`.

## Rules every change follows {#rules}

- **Off costs nothing.** An extension that is switched off builds nothing, holds no memory and runs no timers, watchers, hotkeys or scanners. Build singletons lazily and stop work in `deactivate` without creating anything. See [The “off costs nothing” rule](/lazynotch/docs/develop/index.html#off-costs-nothing).
- **Core never names an extension type.** Code outside an extension folder and `Extensions/Host/` cannot name top-level types inside that extension beyond the existing entries in `lazynotch/Tests/ExtensionBoundaryAllowlist.txt`. Route new wiring through `Extensions/Host/`. See [The boundary test and the allowlist](/lazynotch/docs/develop/index.html#boundary).
- **Strings in five languages.** User-visible strings go into `lazynotch/lazynotch/Localizable.xcstrings` in Japanese (`ja`), Korean (`ko`), Vietnamese (`vi`), Simplified Chinese (`zh-Hans`) and Traditional Chinese (`zh-Hant`), which `LocalizationCoverageTests` checks. If you cannot translate all five languages, say what you could not translate in the pull request; it is not a reason to hold back. See [Localization](/lazynotch/docs/develop/index.html#localization).
- **Tests never write real preferences.** Never write `UserDefaults.standard` in a test. Use a private suite per test and pass it in. See [Tests never write real preferences](/lazynotch/docs/develop/index.html#defaults).
- **Network features stay off by default.** Anything new that sends data over the network starts off and is listed on [What lazyNotch reads and sends](/lazynotch/docs/privacy.html) and on the **What lazyNotch touches** screen.
- **Screenshots use sample data.** Capture screenshots in Debug capture mode (`NOTCHDECK_CAPTURE=1` or `scripts/shots.sh`) so only sample data appears, and state that the data is sample data in captions.
- **Amber and the agents’ own colours are reserved.** Amber means an agent needs you, and each provider keeps its own hue. Do not use amber or provider colours for theme alive colours, signals or unrelated UI.

## Send the pull request {#pull-request}

Contributions are welcome. Small fixes, docs changes, translations and themes go straight to a pull request. An extension or larger change starts with an issue at [GitHub Issues](https://github.com/harshaanNihal/lazynotch/issues/new/choose) so you can agree on scope first.

Branch from `planner` and target `planner` when you open your pull request. Before you push, run the full test suite in CI mode:

```sh title="Terminal"
CI=1 scripts/test.sh all
```

GitHub runs `scripts/test.sh all` on pull requests to `planner` (changes limited to `docs/`, `docs-site/`, `site/` or Markdown files skip the Xcode workflow; for site changes, check links and anchors with `scripts/check-site.py`). A maintainer reviews and merges your pull request. New extensions and themes ship in the next version switched off until the user switches them on in **Settings › Extensions**.

## Why there is no plugin folder {#why-compiled}

Extensions and themes are compiled into lazyNotch rather than loaded from a folder at runtime. Swift and SwiftUI have no stable plugin ABI for views across builds, and loading third-party libraries into a notarized macOS app would weaken hardened-runtime protection around Keychain logins and agent hooks. See [Where extensions and themes live](/lazynotch/docs/develop/index.html#where-they-live) for the full reasoning and when that choice will be revisited.

## Questions and security {#help}

- **Questions, bugs and ideas:** Open an issue at [GitHub Issues](https://github.com/harshaanNihal/lazynotch/issues/new/choose).
- **Security problems:** Report security issues privately only, through [GitHub Security Advisories](https://github.com/harshaanNihal/lazynotch/security/advisories/new).
- **Code of conduct:** Read the [Code of Conduct](https://github.com/harshaanNihal/lazynotch/blob/planner/CODE_OF_CONDUCT.md).
- **Full contributor rules:** Read [CONTRIBUTING.md](https://github.com/harshaanNihal/lazynotch/blob/planner/CONTRIBUTING.md) for code style, hook safety and GPL-3.0-only licensing terms.
