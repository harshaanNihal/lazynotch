# D1. Clips: recent screenshots you can drag anywhere

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-d1`, branch `gem/d1`.

## Why
The macOS floating screenshot thumbnail is awkward to drag into a terminal (it vanishes, it fights focus). Developers constantly hand screenshots to agents. NotchDeck should keep the last screenshots one hover away, draggable into any app as a file (a terminal then pastes the path).

## Behaviour
1. **Source**: screenshots and screen recordings the user takes. Find them with an `NSMetadataQuery` (predicate `kMDItemIsScreenCapture == 1`, sorted by `kMDItemFSCreationDate` descending, search scope = the screenshot folder: `UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location")` expanded with `NSString.expandingTildeInPath`, falling back to `~/Desktop`). Keep live updates on (`enableUpdates`), main queue. Keep the newest 12 that still exist.
2. **Dropped files**: dropping file URLs onto the Clips page adds them to the top of the list (references only, never copy or move files). Keep up to 12 total; dropped items are remembered for the session only.
3. **Page**: a new page "Clips" in `PanelPageTabs`, after Day, shown when the setting "Clips" is on (Settings → General, next to the other page toggles; `AppSettings.showClipsSectionKey`, registered default `true`). Add `case clips` to `AuxPage` and route it in `ExpandedPanelView` the same way `.planner` is routed (one `else if`).
4. **Grid**: thumbnails (use `QLThumbnailGenerator` at 2x for the grid cell size, cached by URL + modification date), 3 columns, cell 140 x 88 pt, corner radius 8, `NightPalette.well` background, file name below in `TerminalColors.secondaryText` size 10, relative time ("2m") right-aligned. Empty state: "Screenshots you take show up here. Drag one into a terminal to give it to an agent." in secondary text, centred.
5. **Interactions per cell**:
   - drag: `.onDrag { NSItemProvider(contentsOf: url) ?? NSItemProvider() }` so Terminal, Ghostty, iTerm, Finder, Slack and browsers receive a file URL. While a drag is in progress the panel must stay open (do not collapse on mouse exit during a drag; look at how `NotchPanelManager` decides to collapse and add the smallest guard, e.g. a `isDraggingClip` flag set in `onDrag` and cleared on the next mouse-up via a local `NSEvent` monitor).
   - click: copies the image (`NSPasteboard.general.writeObjects([url as NSURL, image])`) and shows "Copied" for 1.5 s on that cell.
   - context menu: "Copy path", "Show in Finder", "Remove from Clips" (session-hidden, never deletes the file).
   - accessibility label "Screenshot, <file name>, <relative time>".
6. **Newest-clip nudge**: when a new screenshot appears and the panel is closed, do nothing visual (no auto-expand). Only the Clips tab shows a small lime dot until the page is opened once.

## Design
- New `lazynotch/lazynotch/Clips/ClipStore.swift` (`@MainActor @Observable final class ClipStore`, `static let shared`, `private(set) var clips: [Clip]`, `start()`, `stop()`, `add(urls:)`, `hide(_:)`, `hasUnseen`), pure helpers `nonisolated static func screenshotFolder(defaultsLocation: String?, home: String) -> URL` and `nonisolated static func merged(found: [Clip], dropped: [Clip], hidden: Set<URL>, limit: Int) -> [Clip]`.
- New `lazynotch/lazynotch/Clips/ClipsView.swift`.
- Start the store from `AppDelegate` only when the setting is on and setup is completed; stop it when turned off (observe the setting the same way Rewrite's clipboard history is gated).

## Owned files
New `Clips/ClipStore.swift`, `Clips/ClipsView.swift`, `Models/AuxPage.swift` (one case), `Views/PanelPageTabs.swift` (one tab), `Views/ExpandedPanelView.swift` (one routing branch), `Views/SettingsGeneralView.swift` (one toggle row), `Core/AppSettings.swift` (one key after `showDispatchSectionKey`, its default, and its entry in the keys list), `AppDelegate.swift` (start/stop, a few lines), `Services/NotchPanelManager.swift` (drag guard only).

## Acceptance
- `ClipStoreTests`: folder resolution (custom location with `~`, missing → Desktop), merge order (dropped first, then found newest first), dedupe by URL, hidden items excluded, limit 12.
- Build passes; full suite passes.

## Planner corrections (binding: these override anything above that conflicts)
Read `docs/plans/round3/review-fable.md`: the section "Rules for all five plans" (G1 to G4) and the block "Planner corrections (D1)". Every numbered correction there is binding. Also honour the merge-order table at the end of that file.
