---
title: "Build an extension"
description: "Add a feature extension to lazyNotch: its folder, switch, catalog entry, settings, tab, strings and tests."
---

Add a feature extension to lazyNotch: its folder, switch, catalog entry, settings, tab, strings and tests.

<dl class="glance">
<div><dt>What you touch</dt><dd>One new folder and 4 existing files. A tab adds 3 more; optional wiring adds a few.</dd></div>
<div><dt>Boundary rule</dt><dd>Core code may not name your types. Route through <code>Extensions/Host/</code>, or add one allowlist line.</dd></div>
<div><dt>Rebuild</dt><dd>Required. Extensions are compiled in.</dd></div>
<div><dt>Default</dt><dd>Off. Users switch it on in Settings › Extensions.</dd></div>
</dl>

## Before you start {#before}

Extensions are compiled into the app. For a small tool, a [plugin](/lazynotch/docs/develop/plugin.html) needs no build. You add an extension by building lazyNotch from source, and users then switch it on in **Settings › Extensions**. See [Where extensions and themes live](/lazynotch/docs/develop/index.html#where-they-live) for why.

The recipe builds an example feature called Weather with a panel tab, a settings screen and a background store. Replace the name as you go. You need a working build; see [Build, test and capture](/lazynotch/docs/develop/index.html#build-test). Paths are relative to `lazynotch/lazynotch/`.

| File | Change | When |
| --- | --- | --- |
| `Extensions/Weather/` | New folder: views, store, settings view | Always |
| `Extensions/Host/ExtensionID.swift` | New enum case and key | Always |
| `Extensions/Host/Extensions.swift` | New catalog entry | Always |
| `Extensions/Host/ExtensionSettingsView.swift` | New case (or `EmptyView()`) | Always |
| `Models/AuxPage.swift` | New page case | Tab only |
| `Views/PanelPageTabs.swift` | Tab, `@AppStorage`, shortcut | Tab only |
| `Views/ExpandedPanelView.swift` | Page branch, allowlist line | Tab only |
| `Localizable.xcstrings` | Name, summary, tab title, view strings | Always |
| `Views/SetupView.swift`, `Views/PrivacySettingsView.swift`, `Services/Uninstaller.swift`, `scripts/shots.sh` | Setup row, privacy line, stop call, capture list | Optional |

If your extension has no tab or no settings, skip those steps. Spend has neither.

## Scaffold it {#scaffold}

One command does the folder, store, settings view, `ExtensionID` case, catalog entry, settings case and a test (steps 1 to 5 and the test). Run it from the repository root; add `--dry-run` to see the file list first. The id is lowerCamelCase.

```sh title="Terminal"
scripts/new-extension.sh weather "Weather" \
    "The forecast, next to your agents." cloud.sun
```

It adds no tab. The test run fails on `LocalizationCoverageTests` until you translate the name and summary (see Localize). The steps below explain what it wrote and cover the rest.

## Steps {#steps}

1. **Create the folder.** Create `Extensions/Weather/` and put its views, stores and settings view there. The folder name is what the boundary test treats as the extension’s name. Do not edit the Xcode project: app folders are synchronised groups, so new Swift files are picked up.
2. **Add an ExtensionID.** In `Extensions/Host/ExtensionID.swift`, append a case at the end (enum order is Settings order) and give it a key. New features use `extension.<id>`. The key switch and the switch in `ExtensionSettingsView` are exhaustive, so the compiler lists what you missed. Do not register a default for the key: a missing key must read as off.

   ```swift title="Extensions/Host/ExtensionID.swift"
   case day, music, screens, rewrite, dispatch, spend,
        mascots, edgeGlow, agentTools, localServices, voice, shelf,
        weather

   var key: String {
       switch self {
       // ...
       case .localServices: "extension.localServices"
       case .weather: "extension.weather"
       }
   }
   ```
3. **Add the catalog entry.** In `Extensions/Host/Extensions.swift`, add a `FeatureExtension` to `Extensions.all` at the position that matches the enum. `ExtensionsTests` requires every `ExtensionID` once, in `allCases` order.

   ```swift title="Extensions/Host/Extensions.swift"
   FeatureExtension(
       id: .weather, name: String(localized: "Weather"),
       summary: String(localized: "The forecast, next to your agents."),
       symbol: "cloud.sun", page: .weather,
       settings: .extension(.weather),
       activate: { WeatherStore.resumeIfCreated() },
       deactivate: { WeatherStore.stopIfCreated() }
   ),
   ```

   | Field | Meaning |
   | --- | --- |
   | `name`, `summary` | What the row shows |
   | `symbol` | An SF Symbol |
   | `page` | The tab (see Add a tab) |
   | `settings` | The settings screen (see Add a settings screen) |
   | `isAvailable`, `requirement` | Add both if the extension cannot run on every Mac, as Dispatch does. The row is disabled and shows the requirement in place of the summary. |
4. **Make it free when off.** Create the store lazily, start work in `activate`, stop it in `deactivate`, and make `deactivate` unable to build anything. Copy the pattern from `PlannerStore`.

   ```swift title="Extensions/Weather/WeatherStore.swift"
   static let shared: WeatherStore = {
       isCreated = true
       return WeatherStore()
   }()
   private(set) static var isCreated = false

   static func stopIfCreated() {
       guard isCreated else { return }
       shared.stop()
   }

   static func resumeIfCreated() {
       guard isCreated else { return }
       shared.start()
   }
   ```

   Read the switch anywhere with `ExtensionID.weather.isOn()`; it is safe from any thread.

   <details class="more">
   <summary>Details: activation order</summary>

   A store first used while the extension is on starts itself on first use. `resumeIfCreated` covers the user switching the extension off and on again. At launch and when first-run setup finishes, `Extensions.activateEnabled()` calls `activate` for every extension that is on.

   </details>
5. **Add a settings screen.** Write `WeatherSettingsView` in `Extensions/Weather/`, set `settings: .extension(.weather)` in the catalog entry, then add a case to `ExtensionSettingsView` in `Extensions/Host/ExtensionSettingsView.swift`. It is an exhaustive switch; use `EmptyView()` for an extension without settings.

   ```swift title="Extensions/Host/ExtensionSettingsView.swift"
   switch id {
   case .day: DaySettingsView()
   // ...
   case .weather: WeatherSettingsView()
   case .screens, .spend: EmptyView() // no settings
   }
   ```

   Nothing else is needed. **Settings › Extensions** reads the catalog, so the row, its switch, the quiet **Weather settings** row and the screen title all appear on their own. For an entirely separate screen, add a `SettingsScreen` case instead, as Local services does (`settings: .localServices`), and handle it in `PanelSettingsView`.
6. **Check migration.** A default-off extension needs no migration: a new install turns every `ExtensionID` off, and an existing install that already ran the migration reads an unset key as off. Add a `keep(.weather, whenUnset: ...)` line in `migrateExistingInstall` only when existing users must keep an older behaviour on.
7. <span class="tag">Optional</span> **Add a tab.** Skip this if your extension adds no page. Nothing is generated, so each part is hand-written.

   - Add a case to `AuxPage` in `Models/AuxPage.swift`: `case planner, clips, media, ask, weather`.
   - In `Views/PanelPageTabs.swift`, add a parameter and a tab to `visibleTabs(...)`, with a localized title.
   - Add `@AppStorage(ExtensionID.weather.key)` in both `PanelPageTabs` and `PanelPageShortcuts`, and pass it in both `visibleTabs` calls.
   - Add a branch for the page in the page `ZStack` of `Views/ExpandedPanelView.swift`.
   - Optionally add the page to `PanelPageTabs.shortcutPages` for a Control-number shortcut. There are five slots (Fleet, Day, Music, Screens, Ask), so a sixth page has none unless the array grows.

   ```swift title="Views/PanelPageTabs.swift"
   static func visibleTabs(
       showDay: Bool, showMusic: Bool = true,
       showClips: Bool, showRewrite: Bool,
       showDispatch: Bool, canDispatch: Bool,
       showWeather: Bool = false
   ) -> [(page: AuxPage?, title: String)] {
       var tabs: [(page: AuxPage?, title: String)] =
           [(nil, String(localized: "Fleet"))]
       // ...
       if showWeather {
           tabs.append((.weather, String(localized: "Weather")))
       }
       return tabs
   }
   ```

   :::caution[Warning]
   Naming `WeatherView` in `ExpandedPanelView` is a new core-to-extension reference, and the allowlist sits at its ceiling. Either route the view through a type in `Extensions/Host/`, or add the line `Views/ExpandedPanelView.swift: WeatherView` and raise `allowlistCeiling` in `ExtensionBoundaryTests.swift` by one, deliberately. Keep the file sorted.
   :::
8. <span class="tag">Optional</span> **Add a capture route.** `PanelRoute` already handles any `AuxPage`, but capture routes are a fixed list of strings. `NOTCHDECK_OPEN=weather` does nothing until you add a case in the `.notchDeckOpenPage` handler and in `auxPage(forRoute:)` in `NotchContentView.swift`. These names keep the app's earlier name, NotchDeck. Debug-only extras go in `openDebugRoute`.
9. **Presets: nothing to write.** The **Minimal** and **Everything** presets loop over `Extensions.all`, so Minimal turns your extension off and Everything turns it on (if `isAvailable` allows). They sit in first-run setup. Check by switching your extension on, then choosing each preset.
10. **Localize.** Add these to `Localizable.xcstrings`, each translated into Japanese, Korean, Vietnamese, Simplified Chinese and Traditional Chinese (ja, ko, vi, zh-Hans, zh-Hant), with the same placeholders:

    - the extension’s name and summary, and the requirement if you set one;
    - the tab title;
    - every user-visible string in its views.

    The **Weather settings** row text is built from a catalog key that already exists. `LocalizationCoverageTests` fails on a name, summary or requirement that is missing or untranslated, and on any catalog key without all five languages. It does not notice a view string that was never added to the catalog, so check those by hand.
11. <span class="tag">Optional</span> **Wire the hand-written lists.** A new extension usually also needs a look at:

    - `Views/SetupView.swift`: the first-run toggle list (six hard-coded rows: Day, Music, Screens, Shelf, Rewrite and Dispatch).
    - `Views/PrivacySettingsView.swift`: the per-extension read line.
    - `Services/Uninstaller.swift`: the stop calls.
    - `scripts/shots.sh`: the `exts` list, so captures turn your extension on.
    - User docs: a page under `docs-site/src/content/docs/extensions/`, and `README.md` if the change is user-visible.
12. **Test it.** Copy the `ExtensionsTests` pattern. Create a private `UserDefaults` suite per test, pass the defaults suite and a stub catalog to `Extensions.set` and `activateEnabled`, and assert that activation happens once and deactivation once.

    ```swift title="Tests/ExtensionsTests.swift"
    func testWeatherActivatesOnceAndDeactivatesOnce() {
        var activations = 0
        var deactivations = 0
        let catalog = [FeatureExtension(
            id: .weather, name: "Weather", summary: "", symbol: "cloud",
            activate: { activations += 1 },
            deactivate: { deactivations += 1 }
        )]

        Extensions.set(
            .weather, on: true, in: defaults, catalog: catalog)
        Extensions.set(
            .weather, on: true, in: defaults, catalog: catalog)
        XCTAssertEqual(activations, 1)

        Extensions.set(
            .weather, on: false, in: defaults, catalog: catalog)
        Extensions.set(
            .weather, on: false, in: defaults, catalog: catalog)
        XCTAssertEqual(deactivations, 1)
    }
    ```

    Never write `UserDefaults.standard` from a test. Also add a test that deactivating without ever activating builds nothing, as `ExtensionsTests` does for Day and Dispatch.
13. **Run the boundary test.** Run `ExtensionBoundaryTests`, then the whole suite.

    ```sh title="Terminal"
    scripts/test.sh all
    ```

    Fix every “New references” failure by routing through `Extensions/Host/` rather than adding lines. If you do add or delete lines, keep `ExtensionBoundaryAllowlist.txt` sorted and unique and set `allowlistCeiling` to the new line count.

<details class="more" id="checklist">
<summary>Checklist</summary>

- The enum case is last, with its `extension.<id>` key and no registered default.
- The catalog entry sits in the matching position.
- `deactivate` never builds anything.
- With a tab: the `AuxPage` case, `visibleTabs` and `@AppStorage` in both places, and the `ExpandedPanelView` branch.
- Name and summary are translated, not only the view strings.
- The docs page and `README.md` are updated.

</details>
