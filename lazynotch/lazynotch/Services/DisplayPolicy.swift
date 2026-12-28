import ColorSync
import CoreGraphics
import Foundation
import IOKit.pwr_mgt

nonisolated enum DisplayPolicy {
    static let followHysteresis: TimeInterval = 1.5
    static let pillTopMargin: CGFloat = 4

    static func nextScreenID(
        current: String?,
        pointerScreen: String?,
        pointerScreenSince: Date?,
        now: Date,
        isExpanded: Bool,
        isPinned: Bool
    ) -> String? {
        guard !isExpanded, !isPinned else { return current }
        guard let pointerScreen else { return current }
        guard let current else { return pointerScreen }
        guard pointerScreen != current else { return current }
        guard let pointerScreenSince,
              now.timeIntervalSince(pointerScreenSince) >= followHysteresis else {
            return current
        }
        return pointerScreen
    }

    static func usesPill(hasNotch: Bool, setting: Bool) -> Bool {
        !hasNotch && setting
    }

    static func pillTopOffset(screenFrame: CGRect, visibleFrame: CGRect) -> CGFloat {
        max(0, screenFrame.maxY - (visibleFrame.maxY - pillTopMargin))
    }

    /// How much of a floating panel must stay on screen: enough header to grab it and reach a button.
    static let floatingReach = CGSize(width: 200, height: 60)

    /// Where a floating panel's rect may sit. It may hang off the sides and bottom, but `floatingReach` of its header stays inside the
    /// visible frame of the screen it overlaps most (the nearest one when it overlaps none), after a drag, a display change or a new scale.
    static func clampedFloatingRect(_ rect: CGRect, screens: [CGRect]) -> CGRect {
        func score(_ screen: CGRect) -> CGFloat {
            let overlap = rect.intersection(screen)
            if !overlap.isNull, overlap.width * overlap.height > 0 { return overlap.width * overlap.height }
            return -hypot(rect.midX - screen.midX, rect.midY - screen.midY)
        }
        guard let screen = screens.max(by: { score($0) < score($1) }) else { return rect }
        let x = max(screen.minX + floatingReach.width - rect.width, min(rect.minX, screen.maxX - floatingReach.width))
        let top = min(screen.maxY, max(rect.maxY, screen.minY + floatingReach.height))
        return CGRect(x: x, y: top - rect.height, width: rect.width, height: rect.height)
    }

    static func pillFrame(screenFrame: CGRect, visibleFrame: CGRect, size: CGSize) -> CGRect {
        let topY = min(screenFrame.maxY, visibleFrame.maxY - pillTopMargin)
        return CGRect(
            x: screenFrame.midX - size.width / 2,
            y: topY - size.height,
            width: size.width,
            height: size.height
        )
    }

    /// `displays` is `CGSCopyManagedDisplaySpaces`; a current space of type 4 is a fullscreen one. With one set of spaces
    /// for all displays there is a single entry, named "Main".
    static func showsFullscreenSpace(_ displays: [[String: Any]], displayUUID: String?) -> Bool {
        let display = displays.first { $0["Display Identifier"] as? String == displayUUID }
            ?? displays.first { $0["Display Identifier"] as? String == "Main" }
        return (display?["Current Space"] as? [String: Any])?["type"] as? Int == 4
    }

    /// Asks the window server, because window bounds can't tell: Chrome in fullscreen keeps a menu bar window on screen.
    /// The calls are private, so they are looked up at run time and a missing one reads as "not fullscreen".
    static func showsFullscreenSpace(on displayID: CGDirectDisplayID) -> Bool {
        typealias MainConnection = @convention(c) () -> Int32
        typealias CopySpaces = @convention(c) (Int32) -> Unmanaged<CFArray>?
        guard let skyLight = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY),
              let connection = dlsym(skyLight, "CGSMainConnectionID"),
              let copySpaces = dlsym(skyLight, "CGSCopyManagedDisplaySpaces"),
              let displays = unsafeBitCast(copySpaces, to: CopySpaces.self)(unsafeBitCast(connection, to: MainConnection.self)())?
              .takeRetainedValue() as? [[String: Any]] else { return false }
        let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue()
        return showsFullscreenSpace(displays, displayUUID: uuid.map { CFUUIDCreateString(nil, $0) as String })
    }

    static func containsFullscreenWindow(
        in windows: [[String: Any]],
        screenBounds: CGRect,
        frontmostPID: pid_t,
        selfPID: pid_t
    ) -> Bool {
        guard frontmostPID != selfPID else { return false }

        let owned: [(layer: Int, bounds: CGRect)] = windows.compactMap { window in
            guard let ownerPID = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  ownerPID == frontmostPID,
                  let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict) else { return nil }
            return (layer, bounds)
        }
        func spansWidth(_ r: CGRect) -> Bool {
            abs(r.minX - screenBounds.minX) < 1 && abs(r.width - screenBounds.width) < 1
        }
        // The system menu bar on screen means no fullscreen Space is up, whatever the app's windows look like: Chrome and
        // Electron apps (Orca, Slack) keep an invisible strip across the top even when only zoomed.
        let menuBarLevel = Int(CGWindowLevelForKey(.mainMenuWindow))
        let menuBarShowing = windows.contains { window in
            guard (window[kCGWindowLayer as String] as? NSNumber)?.intValue == menuBarLevel,
                  (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value != frontmostPID,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict) else { return false }
            return spansWidth(bounds) && abs(bounds.minY - screenBounds.minY) < 1
        }
        if menuBarShowing { return false }
        // On a notched screen a fullscreen window starts below the camera housing (1512 × 949 at y 33 on a 14-inch),
        // and the same app owns the black strip across the top. A zoomed window also starts near there, but the menu
        // bar above it belongs to the system, so the top strip is what tells them apart.
        return owned.contains { content in
            guard content.layer == 0, spansWidth(content.bounds),
                  abs(content.bounds.maxY - screenBounds.maxY) < 1 else { return false }
            if abs(content.bounds.minY - screenBounds.minY) < 1 { return true }
            return owned.contains { strip in
                spansWidth(strip.bounds) && abs(strip.bounds.minY - screenBounds.minY) < 1
                    && abs(strip.bounds.maxY - content.bounds.minY) < 1
            }
        }
    }

    /// Players keep the display awake while a video plays, muted or not, and let go when it pauses; audio alone keeps only
    /// the Mac awake. The app asking must own a window that fills the screen, so `caffeinate` and the like don't count.
    static func fillsScreen(
        in windows: [[String: Any]],
        screenBounds: CGRect,
        keepingDisplayAwake pids: Set<pid_t>
    ) -> Bool {
        windows.contains { window in
            guard let pid = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pids.contains(pid),
                  (window[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict) else { return false }
            let shown = bounds.intersection(screenBounds)
            return !shown.isNull && shown.width * shown.height > screenBounds.width * screenBounds.height / 2
        }
    }

    static func pidsKeepingDisplayAwake() -> Set<pid_t> {
        var copied: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&copied) == kIOReturnSuccess,
              let byProcess = copied?.takeRetainedValue() as? [NSNumber: [[String: Any]]] else { return [] }
        let types = [kIOPMAssertionTypeNoDisplaySleep, kIOPMAssertionTypePreventUserIdleDisplaySleep]
        return Set(byProcess.filter { _, assertions in
            assertions.contains { types.contains($0[kIOPMAssertionTypeKey] as? String ?? "") }
        }.keys.map(\.int32Value))
    }

    static func playsVideo(onScreenBounds screenBounds: CGRect) -> Bool {
        let pids = pidsKeepingDisplayAwake()
        guard !pids.isEmpty,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
              as? [[String: Any]] else { return false }
        return fillsScreen(in: windows, screenBounds: screenBounds, keepingDisplayAwake: pids)
    }

    static func hasFullscreenWindow(
        onScreenBounds screenBounds: CGRect,
        frontmostPID: pid_t?,
        selfPID: pid_t
    ) -> Bool {
        guard let frontmostPID, frontmostPID != selfPID else { return false }
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let windows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return false
        }
        return containsFullscreenWindow(
            in: windows,
            screenBounds: screenBounds,
            frontmostPID: frontmostPID,
            selfPID: selfPID
        )
    }
}
