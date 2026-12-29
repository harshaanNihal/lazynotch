# Themes in the code

A new theme is a `theme.json`, not Swift: see [Build a theme](../../../../docs-site/src/content/docs/develop/theme.md). It goes to the [store](https://github.com/harshaanNihal/lazynotch-store).

The six themes that come with the app are Swift packs in this folder and in `Extensions/Themes/`, listed in `ThemePack.builtIn`.

| Piece | Where |
|---|---|
| The file format, and the theme it makes | `Theme/ThemeFile.swift` |
| The checks, for the app and the store | `Theme/ThemeCheck.swift` |
| Themes added on this Mac | `Theme/ThemeLibrary.swift` |
| The store | `Theme/ThemeStoreClient.swift`, `Theme/ThemeCatalogue.swift` |
| The command | `Services/ThemeCommand.swift` |
| Drawings a file can name: backgrounds and creatures | `Extensions/Themes/Drawing+*.swift` |
| Themes that moved to the store, for whoever used one | `Resources/store-themes.json` |

A new drawing needs a name in `ThemeBackdrop` or `ThemeFile.creatures`. It must:

- read its colours from `ctx.theme.palette`, and stop when `ctx.animates` is false;
- keep text at 4.5:1 over every pixel (`ThemeBackdropTests`);
- for a creature, differ by shape when working, idle and asleep.
