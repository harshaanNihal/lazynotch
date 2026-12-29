---
title: "Contribute"
description: "Pick the right route for your change, build lazyNotch locally, follow the repository rules and send a pull request."
---

Pick the right route for your change, build lazyNotch locally, follow the repository rules and send a pull request.

<dl class="glance">
<div><dt>Branch</dt><dd>Branch from <code>planner</code> and target <code>planner</code> on GitHub.</dd></div>
<div><dt>Needs</dt><dd>macOS 26.6 or later, Xcode 27.3 or later, and git.</dd></div>
<div><dt>Tests</dt><dd><code>CI=1 scripts/test.sh all</code></dd></div>
<div><dt>Licence</dt><dd>GPL-3.0-only</dd></div>
</dl>

## What you can add {#pick}

Choose the route that fits what you want to change or connect.

| What you want to add | What it touches | Where to start |
| --- | --- | --- |
| A theme | One `theme.json` in the [store](https://github.com/harshaanNihal/lazynotch-store), not in this repo. | Start with `lazynotch theme new` and follow [Build a theme](/lazynotch/docs/develop/theme.html). |
| A small tool | A `plugin.json` and a `main.js` in the [store](https://github.com/harshaanNihal/lazynotch-store), not in this repo. | [Build a plugin](/lazynotch/docs/develop/plugin.html) |
| An extension | A folder in `lazynotch/lazynotch/Extensions/` and a few registrations in `Extensions/Host/`. | Open an issue first. Then start with `scripts/new-extension.sh` and follow [Build an extension](/lazynotch/docs/develop/extension.html). |
| A connection from your own tool | Nothing in the app. Your own script, MCP client or local server. | Use signals or the Agent tools MCP server ([Agent tools](/lazynotch/docs/extensions/agent-tools.html)), or watch URLs in [Local services](/lazynotch/docs/extensions/local-services.html). |
| A fix, translation or docs page | The relevant app source, `lazynotch/lazynotch/Localizable.xcstrings` or files under `docs-site/src/content/docs/`. | Make the change on a branch from `planner`, test it and open a pull request. |

## Get it running {#setup}

You need macOS 26.6 or later, Xcode 27.3 or later, and git. Fork the repository on GitHub and clone your fork with git. The build script uses the commit count as the build number.

```sh title="Terminal"
git clone https://github.com/<your-username>/lazynotch.git
cd lazynotch
scripts/build-local.sh
```

Pass `--install` to replace `/Applications/lazyNotch.app` and launch it. See [Build, test and capture](/lazynotch/docs/develop/index.html#build-test) for signing notes, Xcode test commands and Debug capture flags.

## Your first theme, step by step {#theme-in-steps}

Adding a theme takes one file: make it with `lazynotch theme new`, check it with `lazynotch theme check`, and open a pull request in the store. The steps are in [Build a theme](/lazynotch/docs/develop/theme.html#path).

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

## Plugin or extension? {#why-compiled}

Make a [plugin](/lazynotch/docs/develop/plugin.html) when plain text, rows, buttons and a website or two are enough. It is JavaScript, runs in a locked process of its own, and needs no build.

Make an extension when it needs files, other programs, or its own drawing. Extensions are compiled in: Swift and SwiftUI have no stable plugin ABI for views across builds, and loading other people’s libraries would weaken the hardened-runtime protection around Keychain logins and agent hooks. See [Where extensions and themes live](/lazynotch/docs/develop/index.html#where-they-live).

## Questions and security {#help}

- **Questions, bugs and ideas:** Open an issue at [GitHub Issues](https://github.com/harshaanNihal/lazynotch/issues/new/choose).
- **Security problems:** Report security issues privately only, through [GitHub Security Advisories](https://github.com/harshaanNihal/lazynotch/security/advisories/new).
- **Code of conduct:** Read the [Code of Conduct](https://github.com/harshaanNihal/lazynotch/blob/planner/CODE_OF_CONDUCT.md).
- **Full contributor rules:** Read [CONTRIBUTING.md](https://github.com/harshaanNihal/lazynotch/blob/planner/CONTRIBUTING.md) for code style, hook safety and GPL-3.0-only licensing terms.
