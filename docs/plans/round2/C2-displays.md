# C2. Follow the active display, pill on notchless screens, hide in fullscreen

Tier: Gemini 4 Hydrogen high. Worktree `.claude/worktrees/gem-c2`, branch `gem/c2`.

## Why
Docked MacBooks, Mac minis and Studios have no notch; today the app draws a fake 224 pt notch at the top centre of a non-notch screen (`NSScreen.nonNotchSize`, `NotchPanelManager.updateGeometry`) on whichever screen `ScreenSelector` picked. Users want it where they work, styled as a pill on notchless screens, and out of the way in fullscreen.

## Behaviour
1. **Follow active display**: add `case followActive` to `ScreenSelectionMode` (`Core/ScreenSelector.swift`) and an option for it in the screen picker (`Views/Components/ScreenPickerRow.swift`), titled "Follow active display". In this mode the target screen is the one containing the mouse pointer, re-evaluated on `NSWorkspace.didActivateApplicationNotification` and every 1 s, with 1.5 s hysteresis (move only after the pointer stayed on another screen for 1.5 s), and never while the panel is expanded or pinned. Reuse the existing path that reacts to `ScreenSelector.selectedScreen` changes (find how it's observed) and `NotchPanelManager.updateGeometry(for:)`.
2. **Pill on notchless screens**: setting "On screens without a notch: Notch / Pill" (Settings → Appearance; default Notch, so nothing changes for existing users). In Pill mode on a screen with `hasNotch == false`, the closed shape is a capsule (corner radius = height / 2), same width, detached 4 pt below the menu bar (top edge at `screen.visibleFrame.maxY - 4`), with the same ear content; the expanded panel drops from it. Parameterise the closed shape where `NotchContentView` builds it (`notchClipShape` / `NotchShape`) and the y-origin in `NotchPanelManager.updateGeometry`; `notchRect` (hit-testing) must follow.
3. **Hide in fullscreen**: when the current screen's menu bar is hidden because another app is fullscreen (detect `screen.visibleFrame.maxY == screen.frame.maxY` and the frontmost app is not this app; re-evaluate on `NSWorkspace.activeSpaceDidChangeNotification` and `didActivateApplicationNotification`), fade the closed notch out (opacity 0, ignores mouse) unless an agent needs the user; then show only the ear creature with its badge. Setting "Hide in fullscreen apps" (Appearance, default on). No fade animation when reduce motion is on.

## Design
- Pure helpers in new `Services/DisplayPolicy.swift`: `nextScreenID(current:pointerScreen:pointerScreenSince:now:isExpanded:isPinned:) -> String?` (hysteresis), `pillFrame(screenFrame:visibleFrame:size:) -> CGRect`, `shouldHideForFullscreen(visibleMaxY:frameMaxY:frontmostIsSelf:anyNeedsYou:enabled:) -> Bool`, `usesPill(hasNotch:setting:) -> Bool`.
- Settings keys in `AppSettings` placed right after `notchRightContentKey`.

## Owned files
`Core/ScreenSelector.swift`, `Views/Components/ScreenPickerRow.swift`, new `Services/DisplayPolicy.swift`, `Services/NotchPanelManager.swift` (geometry + fullscreen observer), `NotchContentView.swift` (closed-shape parameter and fullscreen opacity only), `Views/SettingsAppearanceView.swift` (two rows), `AppSettings.swift` (keys).

## Acceptance
- `DisplayPolicyTests`: hysteresis (no move before 1.5 s, move after, never while expanded/pinned); pill frame math; `usesPill` false whenever `hasNotch` is true; fullscreen rule truth table.
- Build passes; full suite no new failures.

## Planner corrections (binding: these override anything above that conflicts)
1. **Follow mode lives in `resolveSelectedScreen()`**: nothing observes `selectedScreen` directly; `ScreenPickerRow` posts `NSApplication.didChangeScreenParametersNotification` and `AppDelegate.repositionWindow` calls `refreshScreens()`. Resolve `.followActive` inside `resolveSelectedScreen()` (pointer screen with hysteresis state held in `ScreenSelector`), and when the followed screen changes, trigger the same notification post the picker uses. Own `AppDelegate.swift` for `repositionWindow` / `windowFrame` only.
2. **Workspace notifications** come from `NSWorkspace.shared.notificationCenter`, not `NotificationCenter.default`.
3. **Fullscreen hiding: default OFF**, detection behind an injected closure. Default detector: `CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)`; hide when some window of the frontmost app (not this app, layer 0) has bounds equal to the screen frame. Do NOT use `visibleFrame.maxY == frame.maxY` (true whenever the menu bar auto-hides). When an agent needs the user, simply don't hide.
4. **A hidden notch must not react**: while hidden, the panel manager's collapsed hit rect (`activeCollapsedRect` or equivalent) returns `.zero` and `handleMouseDown` returns early; also make `NotchHitTestView` ignore hits (own it for that only).
5. **Pill = one vertical offset** applied consistently to drawing (the content view's top padding), `notchRect`, the expanded `panelRect`, and `AppDelegate.windowFrame`. The expanded panel in pill mode uses the normal expanded shape, just offset. The closed pill shows exactly the same ear content as the notch.
6. Pure helpers are `nonisolated`; register the two new default values in `AppSettings.registerDefaults` (pill = false, hide-in-fullscreen = false).
