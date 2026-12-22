# Where extensions and themes live

Decision, 2026-12-22. It extends the 2026-12-21 extension system (0.26.0).

## Decision

1. **Feature extensions stay in this repo and are compiled into the app.** Each one lives in
   `lazynotch/lazynotch/Extensions/<Name>/` and has an `ExtensionID` and an entry in `Extensions.all`. An extension that
   is switched off builds nothing and runs nothing.
2. **Themes stay in this repo and are compiled in.**
   - The core packs, Night and Daylight, live in `lazynotch/lazynotch/Theme/Packs/`.
   - Every other pack lives in `lazynotch/lazynotch/Extensions/Themes/` and is registered in `ThemeExtension.all`.
3. **There is no separate extensions or themes repo for now.** The trigger to revisit is the first theme or extension
   that someone outside this repo wants to ship.
4. **There are no separate minimal and full builds.**
   - Setup offers two presets: **Minimal** (Fleet, Night and Daylight) and **Everything** (every extension).
   - Users fine-tune afterwards in Settings › Extensions.
   - Presets switch extensions only. Opt-ins that send data, such as Show lyrics, live quota and Devin Cloud, keep
     their own switches.
5. **Outside programs extend lazyNotch over its local surfaces, not by loading code into the app.** These surfaces
   are already documented:
   - signals from a script;
   - the Agent tools MCP server;
   - Local services URLs.

## Why

- **The app cannot load extension code at runtime.**
  - SwiftUI and Swift have no stable plugin ABI for views across builds.
  - A notarized build would need hardened-runtime exceptions (`disable-library-validation`) to load third-party
    code. That would let any library run inside a process that holds Keychain logins and hooks into the user's
    agents. Local builds turn hardened runtime off, but the docs must not rely on that.
  - So a code extension has to be built with the app whichever repo holds it. A second repo would only add version
    skew between the app and its extensions.
- **The folder is already the package.**
  - `ExtensionBoundaryTests` keeps the core from reaching into an extension's types. Only the lines in
    `Tests/ExtensionBoundaryAllowlist.txt` are exempt, and that list has a ceiling that only goes down.
  - Moving an extension into its own Swift package later is mechanical.
- **Most themes are code, not data.** 15 of the 17 packs use code-drawn parts:
  - `moments`, `creature`, `backdrop`, `framing`;
  - helpers such as `FernPaperGrain.swift`.
  - Only Lab and Minimal Mono are plain values. A data-file theme format would cover two packs today.
- **An off extension costs no memory or CPU,** so a minimal build would only save disk space. The whole app is
  about 37 MB.

## When to revisit

- **Third-party themes.** If someone wants to publish a theme without a pull request, add a data theme format.
  - The format is a JSON file covering palette, typography, corners, motion and glow.
  - Its effects may only be chosen from the built-in `moments`, `creature`, `backdrop` and `framing` values.
  - The app reads these files from `~/Library/Application Support/lazyNotch/Themes/`.
  - A community `lazynotch-themes` repo could then hold JSON files only, never code.
- **Third-party code extensions.** If someone wants to ship a code extension, make each extension a local Swift
  package that is still compiled into the app. Ship a plugin loader only if Apple adds a sanctioned mechanism for
  one.

## Where to read more

The user and developer docs are in `site/docs/`:

- `develop/index.html` covers how lazyNotch is put together;
- `develop/extension.html` explains how to build an extension;
- `develop/theme.html` explains how to build a theme.
