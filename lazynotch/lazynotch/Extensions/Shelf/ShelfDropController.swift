import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class ShelfBandModel {
    var places: [ShelfPlace] = []
    /// The offered agents, for their creatures.
    var agents: [FlockMember] = []
    var hovered: ShelfPlace?
    /// "Kept", "Given to …": the band's last word before it closes.
    var message: String?
    var notchHeight: CGFloat = 0
}

/// Notices a file being dragged to the closed notch and shows the places to drop it in a window of its own,
/// exactly as big as what it draws and on screen only during such a drag. The notch's screen-wide window is
/// never made a drop target, so a drag meant for an app beneath it can't be swallowed.
@MainActor
final class ShelfDropController {
    static let shared: ShelfDropController = {
        isCreated = true
        return ShelfDropController()
    }()
    private(set) static var isCreated = false

    static func stopIfCreated() {
        guard isCreated else { return }
        shared.stop()
    }

    private(set) var drag = ShelfDrag()
    private let model = ShelfBandModel()
    private var monitor: Any?
    private var panel: NSPanel?
    private var geometry = ShelfBandGeometry(notch: .zero)
    private var watchdog: Task<Void, Never>?
    private var closing: Task<Void, Never>?
    private var namesWatch: Task<Void, Never>?
    private let pasteboard = NSPasteboard(name: .drag)

    var isWatching: Bool { monitor != nil }

    /// Must be safe to call twice.
    func start() {
        guard monitor == nil, !CaptureMode.isOn else { return }
        // Global only: a drag that starts in lazyNotch (a tile on its way out) is not offered back to the notch.
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged]) { [weak self] event in
            let type = event.type
            MainActor.assumeIsolated { self?.handle(type) }
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        finish()
    }

    private func handle(_ type: NSEvent.EventType) {
        if type == .leftMouseDown {
            drag.mouseDown(changeCount: pasteboard.changeCount)
        } else {
            moved(to: NSEvent.mouseLocation)
        }
    }

    private func moved(to point: CGPoint) {
        // The band is saying its last word.
        guard closing == nil else { return }
        let manager = NotchPanelManager.shared
        if case .open = drag.phase {} else {
            geometry = ShelfBandGeometry(notch: manager.visibleCollapsedRect)
        }
        drag.moved(
            to: point, changeCount: pasteboard.changeCount,
            fileCount: { ShelfDrag.fileCount(on: pasteboard) },
            geometry: geometry,
            allowed: manager.presentation == .closed && !manager.isHiddenForFullscreen
        )
        if case .open(let files) = drag.phase { show(fileCount: files) } else { hide() }
        if drag.phase != .idle { watchForRelease() }
    }

    /// A mouse-up can go unseen; a band left behind would sit over the menu bar, so the button itself is checked while files are carried.
    private func watchForRelease() {
        guard watchdog == nil else { return }
        watchdog = Task { [weak self] in
            var releasedFor = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                releasedFor = NSEvent.pressedMouseButtons & 1 == 0 ? releasedFor + 1 : 0
                // Some grace: the drop arrives just after the button comes up.
                if releasedFor == 4 { break }
            }
            guard !Task.isCancelled, let self else { return }
            self.watchdog = nil
            if self.closing == nil { self.finish() }
        }
    }

    private func finish() {
        watchdog?.cancel()
        watchdog = nil
        closing?.cancel()
        closing = nil
        drag.ended()
        hide()
    }

    private func show(fileCount: Int) {
        guard panel == nil else { return }
        let sessions = SessionStore.shared.sortedSessions
        model.agents = ShelfActions.restingAgents()
        model.places = ShelfPlace.offered(
            agents: model.agents.map { member in
                (member.id, member.title, sessions.first { $0.id == member.id }?.lastActivity ?? .distantPast)
            },
            fileCount: fileCount, namesAreHidden: CallQuiet.shared.isHidden
        )
        model.hovered = nil
        model.message = nil
        model.notchHeight = geometry.notch.height

        let panel = NSPanel(contentRect: geometry.band, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NotchPanel.dockedLevel + 1
        panel.collectionBehavior = [.fullScreenAuxiliary, .stationary, .canJoinAllSpaces, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isReleasedWhenClosed = false
        let target = ShelfBandTarget(frame: CGRect(origin: .zero, size: geometry.band.size))
        target.onMove = { [weak self] in self?.hover(at: $0) ?? false }
        target.onDrop = { [weak self] in self?.drop($0, at: $1) ?? false }
        let host = NSHostingView(rootView: ShelfBandView(model: model))
        host.frame = target.bounds
        host.autoresizingMask = [.width, .height]
        target.addSubview(host)
        panel.contentView = target
        panel.orderFrontRegardless()
        self.panel = panel
        NotchPanelManager.shared.fileDragBandShowing = true
        // A resting pointer sends no events, so a call that starts now is noticed here.
        namesWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                self?.closeIfNamesHidden()
            }
        }
    }

    @discardableResult
    private func closeIfNamesHidden() -> Bool {
        guard panel != nil, ShelfPlace.mustClose(model.places, namesAreHidden: CallQuiet.shared.isHidden) else { return false }
        finish()
        return true
    }

    private func hide() {
        guard let panel else { return }
        namesWatch?.cancel()
        namesWatch = nil
        panel.orderOut(nil)
        self.panel = nil
        NotchPanelManager.shared.fileDragBandShowing = false
    }

    private func hover(at point: CGPoint) -> Bool {
        guard closing == nil else { return false }
        moved(to: point)
        model.hovered = geometry.place(at: point, count: model.places.count).map { model.places[$0] }
        return model.hovered != nil
    }

    private func drop(_ urls: [URL], at point: CGPoint) -> Bool {
        guard closing == nil, !urls.isEmpty, let index = geometry.place(at: point, count: model.places.count) else { return false }
        let place = model.places[index]
        guard !closeIfNamesHidden() else { return false }
        switch place {
        case .keep:
            say(ShelfStore.shared.add(urls) > 0 ? String(localized: "Kept") : String(localized: "Couldn't keep"))
        case .airDrop:
            // After the drop has returned: the sheet must not open inside the drag session.
            Task {
                if ShelfActions.airDrop(urls) { finish() } else { say(String(localized: "Couldn't send")) }
            }
        case .agent(let id, let name):
            say(nil)
            Task { say(await ShelfActions.give(urls[0], toAgent: id, name: name)) }
        }
        return true
    }

    /// Shows `message` in the band, then closes it. nil holds the band while a send is under way.
    private func say(_ message: String?) {
        closing?.cancel()
        model.hovered = nil
        model.message = message ?? ""
        if let message { AccessibilityNotification.Announcement(message).post() }
        closing = Task { [weak self] in
            try? await Task.sleep(for: .seconds(message == nil ? 10 : 1.2))
            guard !Task.isCancelled else { return }
            self?.finish()
        }
    }
}

/// The band window's one drag destination. Points are handed on in screen coordinates.
private final class ShelfBandTarget: NSView {
    var onMove: (CGPoint) -> Bool = { _ in false }
    var onDrop: ([URL], CGPoint) -> Bool = { _, _ in false }

    override init(frame: NSRect) {
        super.init(frame: frame)
        registerForDraggedTypes([.fileURL])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func point(_ sender: NSDraggingInfo) -> CGPoint {
        window?.convertPoint(toScreen: sender.draggingLocation) ?? .zero
    }

    private func operation(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard onMove(point(sender)) else { return [] }
        // Only the paths are read; the source's file stays where it is whatever the badge says.
        let allowed = sender.draggingSourceOperationMask
        return [NSDragOperation.copy, .generic, .link].first { allowed.contains($0) } ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { operation(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { operation(sender) }
    override func draggingExited(_ sender: NSDraggingInfo?) {
        if let sender { _ = onMove(point(sender)) }
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
        return onDrop(urls ?? [], point(sender))
    }
}

/// The notch grown into a band: a column per place, or the last word.
struct ShelfBandView: View {
    let model: ShelfBandModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isShown = false

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        VStack(spacing: 0) {
            Color.clear.frame(height: model.notchHeight)
            Group {
                if let message = model.message {
                    Text(verbatim: message)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundColor(palette.bandInk)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    // No spacing between columns: they must line up with `ShelfBandGeometry.place`.
                    HStack(spacing: 0) {
                        ForEach(model.places) { place in
                            column(place, isHot: model.hovered == place, palette: palette)
                        }
                    }
                    .padding(.horizontal, ShelfBandGeometry.side)
                }
            }
            .frame(height: ShelfBandGeometry.placesHeight)
        }
        .background(palette.bandBlack)
        .clipShape(NotchShape(topCornerRadius: NotchConstants.openedCornerRadii.top, bottomCornerRadius: NotchConstants.openedCornerRadii.bottom))
        .opacity(isShown ? 1 : 0)
        .scaleEffect(isShown || reduceMotion ? 1 : 0.85, anchor: .top)
        .onAppear {
            withAnimation(Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { isShown = true }
        }
    }

    private func column(_ place: ShelfPlace, isHot: Bool, palette: ThemePalette) -> some View {
        let (symbol, title): (String, String) = switch place {
        case .keep: ("tray", String(localized: "Keep"))
        case .airDrop: ("dot.radiowaves.left.and.right", String(localized: "AirDrop"))
        case .agent(_, let name): ("terminal", name)
        }
        let shape = RoundedRectangle(cornerRadius: 12)
        return VStack(spacing: 6) {
            if case .agent(let id, _) = place, let agent = model.agents.first(where: { $0.id == id }) {
                GlowPet(mood: agent.mood, size: 20, glowSpread: 0.22, onBand: true, label: agent.title, revealRank: 0, mascotSlot: agent.mascotSlot)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium))
            }
            Text(verbatim: title)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .foregroundColor(isHot ? palette.bandAlive : palette.bandInkSecondary)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(shape.fill(palette.bandWell))
        .overlay { if isHot { shape.strokeBorder(palette.bandAlive, lineWidth: 1.5) } }
        .padding(.horizontal, 4)
        .padding(.vertical, 10)
    }
}
