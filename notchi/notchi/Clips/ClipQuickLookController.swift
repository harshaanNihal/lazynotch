import AppKit
import Carbon.HIToolbox
import QuickLookUI

enum ClipQuickLookKeyAction: Equatable {
    case open
    case close
    case step(Int)
}

/// Manages macOS Quick Look (`QLPreviewPanel`) for the Screens tab, including hover/focus targeting,
/// source-frame zoom coordinates, keyboard navigation, and Still motion fallback.
@MainActor
final class ClipQuickLookController: NSObject, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = ClipQuickLookController()

    private(set) var clips: [Clip] = []
    private(set) var hoveredClipURL: URL?
    private(set) var focusedClipURL: URL?
    private var preferFocus = false

    private var frameViews = NSMapTable<NSURL, NSView>.strongToWeakObjects()
    private weak var hostPanel: NotchPanel?
    private var isControllingPanel = false
    private var savedPanelLevel: NSWindow.Level?
    private var willCloseObserver: NSObjectProtocol?

    nonisolated deinit {}

    var activeTargetURL: URL? {
        Self.resolveTargetURL(
            hovered: hoveredClipURL,
            focused: focusedClipURL,
            preferFocus: preferFocus
        )
    }

    var isPreviewPanelVisible: Bool {
        QLPreviewPanel.sharedPreviewPanelExists() && (QLPreviewPanel.shared()?.isVisible ?? false)
    }

    // MARK: - Pure Logic Helpers

    nonisolated static func resolveTargetURL(hovered: URL?, focused: URL?, preferFocus: Bool) -> URL? {
        preferFocus ? (focused ?? hovered) : (hovered ?? focused)
    }

    nonisolated static func initialPreviewIndex(for targetURL: URL, in clips: [Clip]) -> Int? {
        guard !clips.isEmpty else { return nil }
        return clips.firstIndex(where: { $0.url == targetURL }) ?? 0
    }

    nonisolated static func steppedIndex(current: Int, delta: Int, count: Int) -> Int? {
        guard count > 0, delta != 0 else { return nil }
        let base = (current == NSNotFound || current < 0 || current >= count) ? 0 : current
        let next = max(0, min(count - 1, base + delta))
        return next == base ? nil : next
    }

    nonisolated static func sourceFrame(motionStyle: MotionStyle, cellFrame: @autoclosure () -> NSRect) -> NSRect {
        guard motionStyle != .still else { return .zero }
        return cellFrame()
    }

    nonisolated static func transitionImage(
        motionStyle: MotionStyle,
        cachedImage: @autoclosure () -> NSImage?
    ) -> NSImage? {
        guard motionStyle != .still else { return nil }
        return cachedImage()
    }

    nonisolated static func keyAction(
        keyCode: UInt16,
        modifiers: NSEvent.ModifierFlags,
        isRepeat: Bool,
        isPreviewVisible: Bool,
        canHandleShortcut: Bool,
        isPageVisible: Bool,
        hasTarget: Bool
    ) -> ClipQuickLookKeyAction? {
        let relevantModifiers = modifiers.intersection([.command, .control, .option, .shift])
        guard relevantModifiers.isEmpty else { return nil }

        if isPreviewVisible {
            switch Int(keyCode) {
            case kVK_Escape:
                return .close
            case kVK_Space:
                return !isRepeat && canHandleShortcut ? .close : nil
            case kVK_LeftArrow:
                return canHandleShortcut ? .step(-1) : nil
            case kVK_RightArrow:
                return canHandleShortcut ? .step(1) : nil
            default:
                return nil
            }
        }

        if Int(keyCode) == kVK_Space,
           !isRepeat,
           canHandleShortcut,
           isPageVisible,
           hasTarget {
            return .open
        }
        return nil
    }

    // MARK: - Target & Clip Tracking

    func syncClips(_ newClips: [Clip]) {
        let currentURL: URL? = if isPreviewPanelVisible {
            QLPreviewPanel.shared()?.currentPreviewItem?.previewItemURL
        } else {
            nil
        }
        clips = newClips

        guard isPreviewPanelVisible, isControllingPanel, let panel = QLPreviewPanel.shared() else { return }
        panel.reloadData()
        if newClips.isEmpty {
            close()
        } else if let currentURL, let matched = newClips.firstIndex(where: { $0.url == currentURL }) {
            panel.currentPreviewItemIndex = matched
        } else {
            let clamped = max(0, min(newClips.count - 1, panel.currentPreviewItemIndex))
            panel.currentPreviewItemIndex = clamped
        }
    }

    func setHoveredClip(_ url: URL, isHovered: Bool) {
        if isHovered {
            hoveredClipURL = url
            preferFocus = false
        } else if hoveredClipURL == url {
            hoveredClipURL = nil
        }
    }

    func setFocusedClip(_ url: URL?) {
        focusedClipURL = url
        if url != nil {
            preferFocus = true
        }
    }

    func clearTargets() {
        hoveredClipURL = nil
        focusedClipURL = nil
        preferFocus = false
    }

    func registerFrameView(_ view: NSView, for url: URL) {
        frameViews.setObject(view, forKey: url as NSURL)
    }

    func unregisterFrameView(_ view: NSView, for url: URL) {
        if frameViews.object(forKey: url as NSURL) === view {
            frameViews.removeObject(forKey: url as NSURL)
        }
    }

    func screenFrame(for url: URL) -> NSRect {
        guard let view = frameViews.object(forKey: url as NSURL),
              let window = view.window else {
            return .zero
        }
        let visible = view.visibleRect
        guard !visible.isEmpty else { return .zero }
        let windowRect = view.convert(visible, to: nil)
        return window.convertToScreen(windowRect)
    }

    // MARK: - Actions

    func toggle(for url: URL, clips currentClips: [Clip]) {
        clips = currentClips
        if isPreviewPanelVisible {
            close()
        } else {
            open(url: url, clips: currentClips)
        }
    }

    func open(url: URL, clips currentClips: [Clip]) {
        clips = currentClips
        guard let targetIndex = Self.initialPreviewIndex(for: url, in: currentClips) else { return }

        let targetHost = hostPanel ?? (NSApp.windows.first(where: { $0 is NotchPanel }) as? NotchPanel)
        hostPanel = targetHost

        // NotchPanel is a non-activating NSPanel in an accessory app; activating ensures QLPreviewPanel
        // becomes key window and receives Space, Esc, and Left/Right arrow key events.
        NSApp.activate()
        targetHost?.makeKey()

        guard let panel = QLPreviewPanel.shared() else { return }
        panel.updateController()
        if panel.dataSource !== self {
            panel.dataSource = self
            panel.delegate = self
            isControllingPanel = true
        }
        panel.reloadData()
        panel.currentPreviewItemIndex = targetIndex

        if let targetHost {
            if savedPanelLevel == nil {
                savedPanelLevel = panel.level
            }
            panel.level = NSWindow.Level(rawValue: max(panel.level.rawValue, targetHost.level.rawValue + 1))
        }

        installCloseObserver(for: panel)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        guard QLPreviewPanel.sharedPreviewPanelExists(),
              let panel = QLPreviewPanel.shared(),
              panel.isVisible else { return }
        panel.orderOut(nil)
        restoreHostPanelFocusIfNeeded()
    }

    func handleHoveredSpaceKey(_ event: NSEvent, hostPanel: NotchPanel) -> Bool {
        guard event.type == .keyDown,
              let hoveredClipURL,
              !isPreviewPanelVisible,
              ClipStore.shared.isPageVisible else {
            return false
        }
        let action = Self.keyAction(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags,
            isRepeat: event.isARepeat,
            isPreviewVisible: false,
            canHandleShortcut: true,
            isPageVisible: true,
            hasTarget: true
        )
        guard action == .open else { return false }
        self.hostPanel = hostPanel
        open(url: hoveredClipURL, clips: currentAvailableClips())
        return true
    }

    func handlePanelKeyDown(_ event: NSEvent, canHandleShortcut: Bool, hostPanel: NotchPanel) -> Bool {
        let targetURL = activeTargetURL
        let action = Self.keyAction(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags,
            isRepeat: event.isARepeat,
            isPreviewVisible: isPreviewPanelVisible,
            canHandleShortcut: canHandleShortcut,
            isPageVisible: ClipStore.shared.isPageVisible,
            hasTarget: targetURL != nil
        )
        guard let action else { return false }

        self.hostPanel = hostPanel
        switch action {
        case .open:
            guard let targetURL else { return false }
            open(url: targetURL, clips: currentAvailableClips())
        case .close:
            close()
        case .step(let delta):
            stepSelection(by: delta)
        }
        return true
    }

    private func currentAvailableClips() -> [Clip] {
        clips.isEmpty ? ClipStore.shared.clips : clips
    }

    private func stepSelection(by delta: Int) {
        guard isPreviewPanelVisible, let panel = QLPreviewPanel.shared() else { return }
        guard let next = Self.steppedIndex(
            current: panel.currentPreviewItemIndex,
            delta: delta,
            count: clips.count
        ) else { return }
        panel.currentPreviewItemIndex = next
    }

    private func installCloseObserver(for panel: QLPreviewPanel) {
        guard willCloseObserver == nil else { return }
        willCloseObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handlePanelDidClose(panel)
            }
        }
    }

    private func handlePanelDidClose(_ panel: QLPreviewPanel) {
        if let savedPanelLevel {
            panel.level = savedPanelLevel
            self.savedPanelLevel = nil
        }
        restoreHostPanelFocusIfNeeded()
    }

    private func restoreHostPanelFocusIfNeeded() {
        guard let hostPanel else { return }
        Task { @MainActor [weak hostPanel] in
            guard NSApp.isActive, NotchPanelManager.shared.isExpanded else { return }
            hostPanel?.makeKey()
        }
    }

    // MARK: - QLPreviewPanelController

    func canControlPreviewPanel(_ panel: QLPreviewPanel!) -> Bool {
        (ClipStore.shared.isPageVisible || isControllingPanel) && !currentAvailableClips().isEmpty
    }

    func beginControllingPreviewPanel(_ panel: QLPreviewPanel!, hostPanel: NotchPanel) {
        self.hostPanel = hostPanel
        if clips.isEmpty {
            clips = ClipStore.shared.clips
        }
        isControllingPanel = true
        panel.dataSource = self
        panel.delegate = self
    }

    func endControllingPreviewPanel(_ panel: QLPreviewPanel!) {
        isControllingPanel = false
        if panel.dataSource === self {
            panel.dataSource = nil
        }
        if panel.delegate === self {
            panel.delegate = nil
        }
        if let savedPanelLevel {
            panel.level = savedPanelLevel
            self.savedPanelLevel = nil
        }
        restoreHostPanelFocusIfNeeded()
    }

    // MARK: - QLPreviewPanelDataSource

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        clips.count
    }

    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        guard clips.indices.contains(index) else { return nil }
        return clips[index].url as NSURL
    }

    // MARK: - QLPreviewPanelDelegate

    func previewPanel(_ panel: QLPreviewPanel!, handle event: NSEvent!) -> Bool {
        guard let event, event.type == .keyDown else { return false }
        let action = Self.keyAction(
            keyCode: event.keyCode,
            modifiers: event.modifierFlags,
            isRepeat: event.isARepeat,
            isPreviewVisible: true,
            canHandleShortcut: true,
            isPageVisible: true,
            hasTarget: true
        )
        guard let action else { return false }
        switch action {
        case .close:
            close()
        case .step(let delta):
            stepSelection(by: delta)
        case .open:
            return false
        }
        return true
    }

    func previewPanel(_ panel: QLPreviewPanel!, sourceFrameOnScreenFor item: (any QLPreviewItem)!) -> NSRect {
        Self.sourceFrame(
            motionStyle: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .still : ThemeStore.shared.resolved.motion,
            cellFrame: {
                guard let url = item?.previewItemURL else { return .zero }
                return self.screenFrame(for: url)
            }()
        )
    }

    func previewPanel(
        _ panel: QLPreviewPanel!,
        transitionImageFor item: (any QLPreviewItem)!,
        contentRect: UnsafeMutablePointer<NSRect>!
    ) -> Any! {
        guard let url = item?.previewItemURL else { return nil }
        let image = Self.transitionImage(
            motionStyle: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .still : ThemeStore.shared.resolved.motion,
            cachedImage: ClipThumbnailCache.images.object(forKey: url as NSURL)
        )
        if let image, let contentRect {
            contentRect.pointee = NSRect(origin: .zero, size: image.size)
        }
        return image
    }
}
