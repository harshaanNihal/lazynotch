# Contributing to lazyNotch

Themes, extensions, fixes, docs and translations are all welcome. You don't need permission to start something small.

## What goes where

| You want to | Do this |
|---|---|
| Fix a bug, improve docs, add a theme | Open a pull request |
| Add an extension or make a larger change | [Open an issue](https://github.com/harshaanNihal/lazynotch/issues/new/choose) first, so you don't build something that won't be merged |
| Report a security problem | Follow [SECURITY.md](SECURITY.md). No public issue |

Themes and extensions are compiled into the app. There is no plugin loading, so each one arrives as a pull request. A program outside the app can use [signals, the Agent tools MCP server or Local services URLs](https://harshaannihal.github.io/lazynotch/docs/develop/index.html) instead.

## Build it

You need macOS 26.6 or later, Xcode 27.3 or later (CI uses 27.3), and git. No Apple developer account.

Fork the repo on GitHub, then:

```sh
git clone https://github.com/YOUR-USERNAME/lazynotch.git
cd lazynotch
git switch -c my-theme planner
scripts/build-local.sh --install
```

This builds the app, replaces `/Applications/lazyNotch.app` and launches it. A ZIP download does not build. Use the script rather than Xcode's Run button, which tries to sign with the project's own developer team.

## Your first theme

1. Scaffold it. The id is lowercase kebab-case, and the last argument is `dark` or `light`.

   ```sh
   scripts/new-theme.sh ember "Ember" dark
   ```

2. Edit `lazynotch/lazynotch/Extensions/Themes/ThemePack+Ember.swift`. Replace the placeholder colours. Leave amber alone: it means an agent needs you.
3. Add the new text (at least the `momentsLabel`) to `lazynotch/lazynotch/Localizable.xcstrings`. See [Translations](#translations).
4. Run `scripts/build-local.sh --install`. In Settings, switch your theme on under **Extensions**, then pick it under **Appearance**.
5. Test it.

   ```sh
   CI=1 scripts/test.sh all
   ```

   No signing certificate is needed.

6. Render previews with sample data, and attach your theme's images to the pull request.

   ```sh
   scripts/theme-previews.sh ember /tmp/ember
   ```

7. Commit, push to your fork and open a pull request against `planner`.

[Build a theme](https://harshaannihal.github.io/lazynotch/docs/develop/theme.html) covers contrast rules, light and dark pairs, custom drawing, fonts and the design notes to update.

## Your first extension

Open an issue first. Then:

```sh
scripts/new-extension.sh weather "Weather" "The forecast, next to your agents." cloud.sun
```

The arguments are id, name, summary and SF Symbol. It scaffolds an extension without a tab. [Build an extension](https://harshaannihal.github.io/lazynotch/docs/develop/extension.html) covers the rest, including adding a tab.

## Rules every pull request meets

- An extension that is off builds nothing, runs nothing and holds no memory.
- Core code does not name extension types. Route through `Extensions/Host/`. `ExtensionBoundaryTests` checks this, and its allowlist should only get shorter.
- Tests never write `UserDefaults.standard`. Use a private suite.
- Text users see goes in `Localizable.xcstrings`.
- Amber (needs you) and the agents' brand colours are reserved.
- Anything new that sends data over the network is off by default, and listed on the [privacy page](https://harshaannihal.github.io/lazynotch/docs/privacy.html) and in Settings under **What lazyNotch touches**.
- No new dependencies without discussing them first, and no changes to the prebuilt files in the repository.
- Screenshots show sample data (previews or capture mode), never a real screen.
- Keep pull requests small and match the code around you. `@MainActor` is the default isolation.
- Hooks in an agent's config are written by the app's installers. Change those, not your own config by hand.

## Translations

The app ships in English plus `ja`, `ko`, `vi`, `zh-Hans` and `zh-Hant`. A new entry looks like this; copy the block for each language:

```json
"Ember glow" : {
  "localizations" : {
    "ja" : { "stringUnit" : { "state" : "translated", "value" : "…" } }
  }
}
```

Do what you can and list what you couldn't translate in your pull request. We translate the rest before it is merged. The localization tests stay red until every string has all five, and that is not a reason to hold back a pull request.

## Licence and credits

Your contribution is licensed under GPL-3.0-only. Art, fonts and icons need a compatible licence and a credit:

- Mascot art: `lazynotch/lazynotch/Extensions/Mascots/CREDITS.md`
- Icons: `docs/third-party-licenses.md`
- Fonts: a licence file next to the font in `lazynotch/lazynotch/Resources/Fonts/`
- Third-party code: `THIRD_PARTY.md`

Everyone here follows the [Code of Conduct](CODE_OF_CONDUCT.md).
