import CoreGraphics
import Foundation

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

    static func pillFrame(screenFrame: CGRect, visibleFrame: CGRect, size: CGSize) -> CGRect {
        let topY = min(screenFrame.maxY, visibleFrame.maxY - pillTopMargin)
        return CGRect(
            x: screenFrame.midX - size.width / 2,
            y: topY - size.height,
            width: size.width,
            height: size.height
        )
    }

    static func shouldHideForFullscreen(
        hasFullscreenWindow: Bool,
        frontmostIsSelf: Bool,
        anyNeedsYou: Bool,
        enabled: Bool
    ) -> Bool {
        enabled && hasFullscreenWindow && !frontmostIsSelf && !anyNeedsYou
    }

    static func containsFullscreenWindow(
        in windows: [[String: Any]],
        screenBounds: CGRect,
        frontmostPID: pid_t,
        selfPID: pid_t
    ) -> Bool {
        guard frontmostPID != selfPID else { return false }

        for window in windows {
            guard let ownerPID = (window[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  ownerPID == frontmostPID,
                  let layer = (window[kCGWindowLayer as String] as? NSNumber)?.intValue,
                  layer == 0,
                  let boundsDict = window[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds == screenBounds else {
                continue
            }
            return true
        }
        return false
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
