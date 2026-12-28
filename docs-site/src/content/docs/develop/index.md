---
title: "How lazyNotch is put together"
description: "The layout of the repository, how extensions and themes plug in, and the commands you need to build, test and capture."
---

The layout of the repository, how extensions and themes plug in, and the commands you need to build, test and capture.

<dl class="glance">
<div><dt>Where things live</dt><dd>Extensions and themes are in this repository and compiled into the app. <a href="#where-they-live">Decision and reasoning</a></dd></div>
<div><dt>Extending</dt><dd>Open a pull request, or use signals, the Agent tools MCP server or Local services URLs. There is no runtime plugin loading.</dd></div>
<div><dt>Builds</dt><dd>One build. Setup offers two presets, Minimal and Everything, under Customize.</dd></div>
<div><dt>Recipes</dt><dd><a href="/lazynotch/docs/develop/extension.html">Build an extension</a>, <a href="/lazynotch/docs/develop/theme.html">Build a theme</a></dd></div>
</dl>

## Repository layout {#layout}

lazyNotch is a macOS 15 or later app written in Swift and SwiftUI. Everything below is relative to the repository root.

| Path | What is there |
| --- | --- |
| `lazynotch/lazynotch/` | The app source. Folders: `Core/`, `Models/`, `Services/`, `Views/`, `UI/`, `Theme/`, `Extensions/`, `Intents/`, `Resources/` and the string catalog `Localizable.xcstrings`. |
| `lazynotch/Tests/` | The XCTest suites, plus `ExtensionBoundaryAllowlist.txt`. |
| `lazynotch/lazynotch.xcodeproj` | The Xcode project. App folders are synchronised groups, so a new Swift file there needs no project edit. |
| `scripts/` | `build-local.sh`, `test.sh`, `new-theme.sh`, `new-extension.sh`, `check-site.py`, `shots.sh`, `theme-previews.sh`, `fire_state.sh`. |
| `site/` | The website. |
| `docs-site/` | These docs, an Astro Starlight site. |
| `docs/`, `design/` | Plans and research, and captured screenshots. |
| `DESIGN.md`, `PRODUCT.md`, `README.md`, `CONTRIBUTING.md` | Design rules, product notes and contributor entry points. |

The app had other names during development, so older ones remain in a few places: the MCP server is named `notchdeck`, the cost ledgers sit in a `NotchDeck` folder, and the signing certificate says Notchfly.

## How an event reaches the notch {#event-path}

Claude Code, Codex, Devin and Cursor run a hook on each event. The event then travels this way.

1. The hook script, which runs on `/usr/bin/python3`, passes the event to a Unix socket that the app owns, `~/Library/Application Support/lazyNotch/lazynotch.sock`. It exits without output when the socket is missing or not owned by you.
2. `SocketServer` receives it.
3. `ProviderIntegration.normalize`, implemented once for each provider, turns it into one common shape.
4. `LazyNotchStateMachine` applies it.
5. `SessionStore` holds the session.
6. `AgentRoster` puts hooked sessions, Herdr panes (from `herdr agent list`) and the process scan into one roster. A session with hooks hides its own pane and process.
7. The creatures and the panel draw that roster.

## Core and extensions {#core-vs-extensions}

The core is Fleet (the agent list, the notch, approvals and hooks) plus the Night and Daylight themes. Everything else is an extension with one on or off switch, stored as a Bool in `UserDefaults`.

- A feature extension lives in `lazynotch/lazynotch/Extensions/<Name>/`. There are twelve: Day, Music, Screens, Rewrite, Dispatch, Spend, Mascots, Edge glow, Agent tools, Local services, Voice typing and Shelf.
- Theme packs other than Night and Daylight live in `lazynotch/lazynotch/Extensions/Themes/`.
- `lazynotch/lazynotch/Extensions/Host/` is the seam between the core and the extensions. It is the only place that knows every extension.
- Night and Daylight live in `lazynotch/lazynotch/Theme/Packs/`.

## The extension host {#host}

Four types in `Extensions/Host/` define the system.

<dl class="terms">
<dt><code>ExtensionID</code></dt>
<dd>An enum of the twelve feature extensions, in Settings order. Each case has a <code>key</code>. Older features keep their pre-extension key (for example <code>showDaySection</code>) so a downgrade sees the same value; new ones use <code>extension.&lt;id&gt;</code>. <code>isOn(in:)</code> is safe from any thread, including the socket server’s hook handling. The keys are deliberately not registered as defaults, so a missing key reads as off.</dd>
<dt><code>Extensions.all</code></dt>
<dd>The catalog: one <code>FeatureExtension</code> per ID, in the order <strong>Settings › Extensions</strong> lists them. A test requires one entry per <code>ExtensionID</code> in <code>allCases</code> order. Each entry has an <code>id</code>, <code>name</code>, <code>summary</code>, SF Symbol and optional <code>page</code> (the panel tab), <code>isAvailable</code>, <code>requirement</code>, <code>settings</code>, <code>activate</code> and <code>deactivate</code>.</dd>
<dt><code>Extensions.set(_:on:)</code></dt>
<dd>The one switch. It writes the key, then calls <code>activate</code> or <code>deactivate</code>. Setting the state it is already in does nothing. <code>Extensions.activateEnabled()</code> starts every extension that is on, at launch and when first-run setup finishes.</dd>
<dt><code>ThemeExtension</code> and <code>ThemeExtensions</code></dt>
<dd>The theme side. <code>ThemeExtension.all</code> lists 11 extensions, each with an <code>id</code> and its <code>packIds</code>; the key is <code>extension.theme.&lt;id&gt;</code>. <code>ThemeExtensions.setOn</code> handles switching one off while its pack is in use.</dd>
</dl>

Two more files live there: `ExtensionMigration.swift` and `ExtensionPreset.swift`. The **Minimal** and **Everything** presets loop over `Extensions.all` and `ThemeExtension.all`, so a new extension is picked up automatically. Presets only flip extension switches; opt-ins that send data, such as Show lyrics, keep their own switches. **Everything** skips an extension whose `isAvailable` is false, such as Dispatch with neither Herdr nor tmux.

## The “off costs nothing” rule {#off-costs-nothing}

An extension that is switched off must build nothing, run nothing and hold no memory. Concretely:

- Singletons are created lazily. `PlannerStore` sets `isCreated` when its `shared` instance is first built.
- `activate` and `deactivate` touch only what exists. They call helpers such as `PlannerStore.resumeIfCreated()` and `TmuxService.stopIfCreated()`, which return at once when nothing was built.
- Work that runs in the background (timers, file watchers, hotkeys, scanners) is started in `activate` and stopped in `deactivate`.

For example, Spend off stops every cost scanner; Rewrite off releases its global hotkey and stops clipboard history; Day off ends a running focus session and builds nothing.

## The boundary test and the allowlist {#boundary}

`ExtensionBoundaryTests` keeps the core from growing roots into extensions. A top-level type declared under `Extensions/<Name>/` may be named by core code, or by another extension, only in a file listed in `lazynotch/Tests/ExtensionBoundaryAllowlist.txt`. `Extensions/Host/` is exempt. Theme pack static members are not types, so core naming `.lab` needs no line.

A line has the form `<path relative to lazynotch/lazynotch>: <TypeName>`, for example `Views/ExpandedPanelView.swift: PlannerView`. The test works by comparing every word in every Swift file with the set of top-level, non-private type names in each extension folder, after stripping `//` comments. Four tests run:

- no new reference beyond the list;
- no stale lines (delete a line whose reference is gone);
- the list never exceeds `allowlistCeiling`, which equals the current line count;
- the list is sorted (plain code-unit order, so uppercase sorts before lowercase) and has no duplicates.

The ceiling only goes down. When a new reference appears, route it through a type in `Extensions/Host/` instead of adding a line. If you remove lines, lower `allowlistCeiling` to match.

## Theme packs {#themes}

A pack is a `ThemePack` value in a file named `ThemePack+<Name>.swift`, registered in `ThemePack.allPacks` in `Theme/ThemePacks.swift`. The gallery shows Night, Daylight and any pack whose `ThemeExtension` is on. `ThemeExtension.all` keeps both halves of a light and dark pair in one entry; `ThemeExtensionsTests` enforces it. See [Build a theme](/lazynotch/docs/develop/theme.html) for the recipe and `Theme/Packs/README.md` for the contract.

## Migration rules {#migration}

`ExtensionMigration` runs once, guarded by the marker key `extensionsMigrated`, and never overwrites a stored value.

- **New install** (no saved preferences for the bundle id): every extension and every theme extension is off, the marker is set and setup shows.
- **Existing install**, first launch of a build with extensions: each extension whose key is unset gets what it effectively was. Day, Music, Dispatch and Spend on; Screens, Rewrite and Agent tools off; Mascots on; Edge glow off unless the older edge-flash setting is still pending; Local services on only if saved local services exist; every theme extension on.
- **A new extension in a later version** starts off for everyone, because the migration has already run. A default-off extension therefore needs no migration line. Add `keep(.<id>, whenUnset: ...)` in `migrateExistingInstall` only when existing users must keep something on.

## Where extensions and themes live {#where-they-live}

Short version: everything is compiled in, and outside programs use local surfaces. This summarises the decision record of 2026-12-22, which extends the extension system introduced in 0.26.0.

### The decision

- Feature extensions stay in this repository and are compiled into the app. Each has an `ExtensionID` and an entry in `Extensions.all`. An extension that is off builds nothing and runs nothing.
- Themes stay in this repository and are compiled in. Night and Daylight live in `Theme/Packs/`; every other pack lives in `Extensions/Themes/` and is registered in `ThemeExtension.all`.
- There is no separate extensions or themes repository for now. The trigger to revisit is the first theme or extension that someone outside this repository wants to ship.
- There are no separate minimal and full builds. Setup offers two presets, **Minimal** (Fleet, Night and Daylight) and **Everything** (every extension). Users fine-tune afterwards in **Settings › Extensions**. Opt-ins that send data, such as Show lyrics, live quota and Devin Cloud, keep their own switches.
- Outside programs extend lazyNotch over its local surfaces rather than by loading code into the app: signals from a script, the Agent tools MCP server, and Local services URLs. All three are documented under [Extensions](/lazynotch/docs/extensions/index.html).

### Why

- **The app cannot load extension code at runtime.** Swift and SwiftUI have no stable plugin ABI for views across builds. A notarized build would also need the `disable-library-validation` hardened-runtime exception to load third-party code, which would let any library run in a process that holds Keychain logins and hooks into the user’s agents. So a code extension has to be built with the app whichever repository holds it, and a second repository would only add version skew.
- **The folder is already the package.** `ExtensionBoundaryTests` keeps the core from reaching into an extension’s types, so moving an extension into its own Swift package later is mechanical.
- **Most themes are code, not data.** 18 of the 20 packs use code-drawn parts (`moments`, `creature`, `mascot`, `layout`, `backdrop`, `framing`, or helpers such as `FernPaperGrain.swift`). Only Lab and Minimal Mono are plain values, so a data-file format would cover two packs today.
- **An off extension costs no memory or CPU,** so a minimal build would save only disk space. The whole app is about 37 MB.

### When to revisit

- **Third-party themes.** If someone wants to publish a theme without a pull request, add a data theme format: a JSON file covering palette, typography, corners, motion and glow, whose effects may only be chosen from the built-in `moments`, `creature`, `backdrop` and `framing` values. The app would read these files from `~/Library/Application Support/lazyNotch/Themes/`, and a community `lazynotch-themes` repository could hold JSON only, never code.
- **Third-party code extensions.** Make each extension a local Swift package that is still compiled into the app. Ship a plugin loader only if Apple adds a sanctioned mechanism for one.

## Build, test and capture {#build-test}

You need macOS 26.6 or later, Xcode 27.3 or later, and git. Clone the repository: the build number is the git commit count. A ZIP download builds too, with build number 0.

```sh title="Terminal"
git clone https://github.com/harshaanNihal/lazynotch.git
cd lazynotch
scripts/build-local.sh            # Release build into build/, log in build.log
scripts/build-local.sh --install  # also replaces /Applications/lazyNotch.app and relaunches
```

`build-local.sh` signs with a self-signed identity named `lazyNotch` (or the older `Notchfly Local Dev` or `NotchDeck Local Dev`) if it is in your login keychain, and ad hoc otherwise. Ad-hoc signing makes macOS ask for Calendar, Reminders and Keychain access again after every rebuild. On failure it prints the first 20 `error:` lines and points to `build.log`. Use the script rather than Xcode’s Run button, which tries to sign with the project’s own developer team.

```sh title="Terminal"
scripts/test.sh          # focused: a fixed list of 23 suites
scripts/test.sh all      # the full suite
```

:::note[Note]
The default focused run includes `ExtensionBoundaryTests`, `ExtensionsTests`, `ExtensionPresetTests`, `ThemeExtensionsTests`, `ThemePackRegistryTests` and `LocalizationCoverageTests`. Run `scripts/test.sh all` for everything else.
:::

To run one suite:

```sh title="Terminal"
xcodebuild test -project lazynotch/lazynotch.xcodeproj -scheme lazynotch \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath build/test \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO \
  -only-testing:Tests/ThemePackRegistryTests
```

<details class="more">
<summary>Details: how tests build and retry</summary>

Tests build with `xcodebuild test` (scheme `lazynotch`, destination `platform=macOS`), with output under `build/test/` and signing off. A known Xcode junk failure (an unsigned code object, an LLDB crash, a logging timeout) deletes derived data and retries once; other failures are not retried.

</details>

### Capture mode and screenshots

Capture mode is available in Debug builds only. With `NOTCHDECK_CAPTURE=1` the app shows sample data only and never reads or writes saved sessions, approvals or now-playing. It also turns every extension on unless `NOTCHDECK_EXTENSIONS` says otherwise (a comma-separated list of ids, `themes` or `none`), and listens on a private socket instead of the real one.

<details class="more">
<summary>Details: shots.sh requirements and behaviour</summary>

`scripts/shots.sh [--only <word>]... [--out <dir>]` captures the themed screenshot library from the Debug build. It needs a Debug build newer than HEAD at `build/Build/Products/Debug/lazynotch.app`, built with `-derivedDataPath build` and `ENABLE_DEBUG_DYLIB=NO`. It takes over the screen, so it refuses to run on a locked screen. It quits the installed app, backs up your preferences and restores both on exit; if it finds a leftover backup it stops until you restore it by hand. `--only` is repeatable and matches a substring of `<theme>/<shot>`. Output is PNGs, `manifest.json` and a browsable `index.html`. `scripts/theme-previews.sh [label] [dir]` renders every pack’s gallery card offscreen.

</details>

Other `NOTCHDECK_*` variables pin a state for a capture, for example `NOTCHDECK_THEME=<pack id>` and `NOTCHDECK_OPEN=fleet|day|media|rewrite` (Debug builds add routes such as `usage`, `clips` and `settings-*`). `NOTCHDECK_THEME` is read only in Debug builds.

## Localization {#localization}

All user-visible strings live in `lazynotch/lazynotch/Localizable.xcstrings`. The source language is English, and the English text is the key. Write strings as `String(localized: "...")` or as SwiftUI literals. Every key must be translated into all five target languages, with state `translated` and the same placeholders:

- Japanese (`ja`)
- Korean (`ko`)
- Vietnamese (`vi`)
- Simplified Chinese (`zh-Hans`)
- Traditional Chinese (`zh-Hant`)

`LocalizationCoverageTests` enforces this, and it also fails when an extension’s name, summary or requirement in `Extensions.all` is missing from the catalog. If you cannot translate into all five, say so in your pull request; see [Contribute](/lazynotch/docs/develop/contribute.html#rules).

## Tests never write real preferences {#defaults}

A test must never write `UserDefaults.standard`. Use a private suite per test and pass it in, as `ExtensionsTests` does. `ExtensionsTests.testNoTestWritesTheRealExtensionPreferences` fails any test file that writes an extension key to the standard defaults. Tests read the repository’s own sources with `#filePath`, which is how the boundary, pack registry and localization tests work.
