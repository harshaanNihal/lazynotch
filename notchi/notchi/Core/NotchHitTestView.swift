import AppKit

final class NotchHitTestView: NSView {
    weak var panelManager: NotchPanelManager?
    private var collapsedHoverTrackingArea: NSTrackingArea?
    private var expandedPanelTrackingArea: NSTrackingArea?
    private var islandTrackingArea: NSTrackingArea?

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let window, let manager = panelManager else { return nil }
        guard manager.isExpanded || !manager.isHiddenForFullscreen else { return nil }
        let screenPoint = window.convertPoint(toScreen: convert(point, to: nil))
        let activeRect = manager.interactiveRect
        guard activeRect.contains(screenPoint) else { return nil }
        return super.hitTest(point)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        panelManager?.onTrackingRectInvalidated = { [weak self] in self?.updateTrackingAreas() }
        updateTrackingAreas()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        updateCollapsedHoverTrackingArea()
        updateExpandedPanelTrackingArea()
        updateIslandTrackingArea()
    }

    private func updateCollapsedHoverTrackingArea() {
        if let collapsedHoverTrackingArea {
            removeTrackingArea(collapsedHoverTrackingArea)
            self.collapsedHoverTrackingArea = nil
        }

        guard let window, let manager = panelManager else { return }
        // A floating panel leaves the notch plain, and its window no longer covers it.
        guard manager.notchSize != .zero, !manager.isFloating else { return }
        let screenRect = manager.collapsedTrackingRect
        guard !screenRect.isEmpty else { return }

        let viewRect = convert(window.convertFromScreen(screenRect), from: nil)
        let trackingArea = NSTrackingArea(
            rect: viewRect,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .enabledDuringMouseDrag],
            owner: self
        )
        addTrackingArea(trackingArea)
        collapsedHoverTrackingArea = trackingArea
    }

    private func updateExpandedPanelTrackingArea() {
        if let expandedPanelTrackingArea {
            removeTrackingArea(expandedPanelTrackingArea)
            self.expandedPanelTrackingArea = nil
        }

        guard let window, let manager = panelManager else { return }
        guard manager.isExpanded, AppSettings.expandOnHover else { return }
        let screenRect = manager.panelRect
        guard !screenRect.isEmpty else { return }

        let viewRect = convert(window.convertFromScreen(screenRect), from: nil)
        let trackingArea = NSTrackingArea(
            rect: viewRect,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self
        )
        addTrackingArea(trackingArea)
        expandedPanelTrackingArea = trackingArea
    }

    private func updateIslandTrackingArea() {
        if let islandTrackingArea {
            removeTrackingArea(islandTrackingArea)
            self.islandTrackingArea = nil
        }

        guard let window, let manager = panelManager, manager.isIsland else { return }
        let screenRect = manager.islandRect
        guard !screenRect.isEmpty else { return }

        let viewRect = convert(window.convertFromScreen(screenRect), from: nil)
        let trackingArea = NSTrackingArea(
            rect: viewRect,
            options: [.mouseEnteredAndExited, .activeAlways],
            owner: self
        )
        addTrackingArea(trackingArea)
        islandTrackingArea = trackingArea
    }

    override func mouseEntered(with event: NSEvent) {
        if event.trackingArea === islandTrackingArea {
            panelManager?.handleIslandHoverEntered()
            return
        }
        if event.trackingArea === expandedPanelTrackingArea {
            panelManager?.handleExpandedPanelHoverEntered()
            return
        }
        forwardMouseLocation(event)
    }

    override func mouseMoved(with event: NSEvent) {
        forwardMouseLocation(event)
    }

    override func mouseExited(with event: NSEvent) {
        if event.trackingArea === islandTrackingArea {
            panelManager?.scheduleIslandExitIfOutside()
            return
        }
        if event.trackingArea === expandedPanelTrackingArea {
            panelManager?.handleExpandedPanelHoverExited()
            return
        }
        panelManager?.handleCollapsedHoverExited()
    }

    private func forwardMouseLocation(_ event: NSEvent) {
        guard let window, let manager = panelManager else { return }
        manager.handleMouseLocationChanged(window.convertPoint(toScreen: event.locationInWindow))
    }
}
