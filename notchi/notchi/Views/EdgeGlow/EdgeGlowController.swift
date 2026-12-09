import AppKit
import CoreImage
import QuartzCore
import SwiftUI

/// A Siri-style light that pours out of the notch and runs both ways around the screen edge, then fades.
/// Panels exist only for the length of a burst, so an idle glow costs nothing.
@MainActor
final class EdgeGlowController {
    static let shared = EdgeGlowController()

    /// Above the menu bar and its status items, one below the notch panel (`.mainMenu + 3`), so the
    /// black notch and its ears stay on top and the light appears to come from under them.
    static let level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 2)
    static let fallbackCornerRadius: CGFloat = 10

    private var panels: [NSPanel] = []
    private var teardownTask: Task<Void, Never>?
    private var limiter = EdgeGlowRateLimiter()

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // The panels are cut to the old screen frames; drop them and let the next burst build fresh ones.
            MainActor.assumeIsolated { self?.tearDown() }
        }
    }

    func trigger(_ status: EarReadout.Status, now: Date = Date()) {
        let settings = EdgeGlowSettings.load()
        let isMuted = AppSettings.isMuted || AppSettings.notificationSoundSelection == .system(.none)
        let holdFinishes = QuietFocus.shouldHold(phase: FocusTimer.shared.phase, settingOn: AppSettings.holdSoundsDuringFocus)
        guard settings.shouldFire(status, isMuted: isMuted, holdFinishes: holdFinishes),
              !AnimationVisibility.shared.isDisplayAsleep,
              limiter.admit(status, now: now) else { return }
        burst(status, settings: settings)
    }

    /// One burst with the saved look, for the settings screen: skips the on/off toggle, triggers, Focus, mute and rate limit,
    /// and replaces any burst in flight. Reduce Motion and the Still style still apply inside `burst`.
    func preview(_ status: EarReadout.Status) {
        burst(status, settings: .load())
    }

    var activePanelCount: Int { panels.count }

    private func burst(_ status: EarReadout.Status, settings: EdgeGlowSettings) {
        tearDown()
        let screens = settings.allScreens
            ? NSScreen.screens
            : [ScreenSelector.shared.selectedScreen ?? NSScreen.main ?? NSScreen.screens.first].compactMap { $0 }
        let theme = ThemeStore.shared.resolved
        let still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || theme.motion == .still
        let timing = EdgeGlowTiming(settings.duration, still: still)
        let colors = EdgeGlowSettings.colors(for: status, mode: settings.colorMode, palette: theme.palette)
            .map { NSColor($0).cgColor }

        panels = screens.compactMap { makePanel(on: $0, colors: colors, settings: settings, timing: timing, still: still) }
        panels.forEach { $0.orderFrontRegardless() }

        teardownTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(timing.total + 0.1))
            guard !Task.isCancelled else { return }
            self?.tearDown()
        }
    }

    private func tearDown() {
        teardownTask?.cancel()
        teardownTask = nil
        panels.forEach { $0.orderOut(nil) }
        panels = []
    }

    private func makePanel(on screen: NSScreen, colors: [CGColor], settings: EdgeGlowSettings, timing: EdgeGlowTiming, still: Bool) -> NSPanel? {
        let frame = screen.frame
        let outline = screen.displayOutline ?? NSBezierPath(
            roundedRect: CGRect(origin: .zero, size: frame.size),
            xRadius: Self.fallbackCornerRadius, yRadius: Self.fallbackCornerRadius
        )
        guard let path = EdgeGlowGeometry.pourPath(outline: outline, width: frame.width) else { return nil }

        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.ignoresMouseEvents = true
        panel.level = Self.level
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isExcludedFromWindowsMenu = true

        let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        view.layerUsesCoreImageFilters = true
        panel.contentView = view
        guard let root = view.layer else { return nil }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let width = settings.thickness.visibleWidth
        let glow = CALayer()
        glow.frame = root.bounds
        glow.opacity = 0
        // The screen clips the outer half of each stroke, so the light only ever lies inside the edge.
        let bloom = strokeLayer(path, in: root.bounds, colors: colors, lineWidth: width * 6, blur: width * 2.5, opacity: settings.intensity.bloomOpacity)
        let core = strokeLayer(path, in: root.bounds, colors: colors, lineWidth: width * 2, blur: width * 0.35, opacity: settings.intensity.coreOpacity)
        glow.addSublayer(bloom.container)
        glow.addSublayer(core.container)
        root.addSublayer(glow)
        CATransaction.commit()

        glow.add(Self.opacityAnimation(timing, still: still), forKey: "fade")
        if !still {
            for mask in [bloom.mask, core.mask] {
                mask.add(Self.pour("strokeStart", from: 0.5, to: 0, timing), forKey: "pourStart")
                mask.add(Self.pour("strokeEnd", from: 0.5, to: 1, timing), forKey: "pourEnd")
            }
            if colors.count > 1 {
                for gradient in [bloom.gradient, core.gradient] {
                    gradient.add(Self.rotation(timing), forKey: "rotate")
                }
            }
        }
        return panel
    }

    private func strokeLayer(
        _ path: CGPath, in bounds: CGRect, colors: [CGColor], lineWidth: CGFloat, blur: CGFloat, opacity: Float
    ) -> (container: CALayer, gradient: CAGradientLayer, mask: CAShapeLayer) {
        // Draw past the screen edge so the blur has the outer half to average with; otherwise the light dims
        // right at the bezel. The window clips the overflow.
        let pad = lineWidth / 2 + blur * 3
        let frame = bounds.insetBy(dx: -pad, dy: -pad)
        var shift = CGAffineTransform(translationX: pad, y: pad)

        let mask = CAShapeLayer()
        mask.frame = CGRect(origin: .zero, size: frame.size)
        mask.path = path.copy(using: &shift)
        mask.fillColor = nil
        mask.strokeColor = NSColor.black.cgColor
        mask.lineWidth = lineWidth
        mask.lineJoin = .round
        mask.lineCap = .round

        let gradient = CAGradientLayer()
        gradient.type = .conic
        gradient.frame = CGRect(origin: .zero, size: frame.size)
        gradient.colors = colors.count > 1 ? colors + [colors[0]] : [colors[0], colors[0]]
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 0.5, y: 0)
        gradient.mask = mask

        let container = CALayer()
        container.frame = frame
        container.opacity = opacity
        container.filters = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: blur]).map { [$0] }
        container.addSublayer(gradient)
        return (container, gradient, mask)
    }

    private static let frameRate = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)

    private static func opacityAnimation(_ timing: EdgeGlowTiming, still: Bool) -> CAAnimation {
        let fadeIn = still ? timing.reveal : min(0.15, timing.reveal)
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = [0, 1, 1, 0]
        animation.keyTimes = [0, fadeIn / timing.total, (timing.reveal + timing.hold) / timing.total, 1].map { NSNumber(value: $0) }
        animation.timingFunctions = [
            CAMediaTimingFunction(name: .easeOut),
            CAMediaTimingFunction(name: .linear),
            CAMediaTimingFunction(name: .easeInEaseOut),
        ]
        animation.duration = timing.total
        animation.preferredFrameRateRange = frameRate
        return animation
    }

    /// The two fronts leave the notch together and meet at the bottom centre: quick out, settling as they arrive.
    private static func pour(_ keyPath: String, from: CGFloat, to: CGFloat, _ timing: EdgeGlowTiming) -> CAAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = from
        animation.toValue = to
        animation.duration = timing.reveal
        animation.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 0.0, 0.15, 1.0)
        animation.preferredFrameRateRange = frameRate
        return animation
    }

    /// Turns the conic gradient a third of a circle over the burst, by moving its end point round the centre.
    private static func rotation(_ timing: EdgeGlowTiming) -> CAAnimation {
        let steps = 12
        let animation = CAKeyframeAnimation(keyPath: "endPoint")
        animation.values = (0...steps).map { step -> NSValue in
            let angle = -CGFloat.pi / 2 + (2 * .pi / 3) * CGFloat(step) / CGFloat(steps)
            return NSValue(point: NSPoint(x: 0.5 + 0.5 * cos(angle), y: 0.5 + 0.5 * sin(angle)))
        }
        animation.duration = timing.total
        animation.preferredFrameRateRange = frameRate
        return animation
    }
}

enum EdgeGlowGeometry {
    /// The outline as a closed polyline that starts at bottom centre, so the top centre (the notch) sits exactly
    /// halfway along it, and trimming `strokeStart` 0.5→0 with `strokeEnd` 0.5→1 pours both ways from there.
    static func pourPath(outline: NSBezierPath, width: CGFloat) -> CGPath? {
        let points = polygon(outline.flattened)
        guard points.count >= 3 else { return nil }
        let midX = width / 2

        var start: (index: Int, point: CGPoint)?
        for index in points.indices {
            let a = points[index], b = points[(index + 1) % points.count]
            guard a.x != b.x, (a.x - midX) * (b.x - midX) <= 0 else { continue }
            let t = (midX - a.x) / (b.x - a.x)
            let point = CGPoint(x: midX, y: a.y + t * (b.y - a.y))
            if start.map({ point.y < $0.point.y }) ?? true { start = (index, point) }
        }
        guard let start else { return nil }

        let path = CGMutablePath()
        path.move(to: start.point)
        for step in 1...points.count {
            path.addLine(to: points[(start.index + step) % points.count])
        }
        path.addLine(to: start.point)
        return path
    }

    /// The first subpath's vertices, without repeats or a closing copy of the first point.
    private static func polygon(_ path: NSBezierPath) -> [CGPoint] {
        var points: [CGPoint] = []
        var associated = [NSPoint](repeating: .zero, count: 3)
        for index in 0..<path.elementCount {
            let element = path.element(at: index, associatedPoints: &associated)
            if element == .closePath || (element == .moveTo && !points.isEmpty) { break }
            if element == .moveTo || element == .lineTo, points.last != associated[0] {
                points.append(associated[0])
            }
        }
        if points.count > 1, points.first == points.last { points.removeLast() }
        return points
    }
}
