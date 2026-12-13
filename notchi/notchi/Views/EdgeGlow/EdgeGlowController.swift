import AppKit
import CoreImage
import QuartzCore
import SwiftUI

/// A Siri-style light that pours out of the notch along the chosen areas (the notch outline, the menu bar's lower
/// edge, the whole screen edge), with its colours travelling along the edge, then fades.
/// Everything moves in Core Animation; panels exist only for the length of a burst, so an idle glow costs nothing.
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
    /// The burst in flight, kept so the light can be redrawn when the notch panel changes shape under it.
    private var running: (look: EdgeGlowLook, screens: [NSScreen], start: Date, notches: [CGRect?])?

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            // The panels are cut to the old screen frames; drop them and let the next burst build fresh ones.
            MainActor.assumeIsolated { self?.tearDown() }
        }
    }

    /// `AttentionPolicy` has decided this glow is wanted. What stays here is mechanics: a display asleep shows nothing,
    /// the agent's own pane being focused turns it into a quiet dip, and the rate limiter spaces bursts.
    func fire(_ status: EarReadout.Status, session: SessionData? = nil, now: Date = Date()) {
        guard !AnimationVisibility.shared.isDisplayAsleep else { return }
        let settings = EdgeGlowSettings.load()
        // Decide before touching the limiter: a quiet pane never spends a slot. With nothing to check, fire right now.
        guard AppSettings.stayQuietInPane(), session != nil else { return emit(status, settings: settings, now: now) }
        Task { @MainActor [weak self] in
            if await FocusedPane.shouldStayQuiet(session: session) {
                QuietDip.shared.fire()
            } else {
                self?.emit(status, settings: settings, now: now)
            }
        }
    }

    private func emit(_ status: EarReadout.Status, settings: EdgeGlowSettings, now: Date) {
        guard limiter.admit(status, now: now, burstLength: EdgeGlowTiming(settings.duration, still: Self.isStill).total) else { return }
        burst(status, settings: settings)
    }

    /// One burst with the saved look, for the settings screen: skips the on/off toggle, triggers, Focus, mute and rate limit,
    /// and replaces any burst in flight. Reduce Motion and the Still style still apply inside `burst`.
    func preview(_ status: EarReadout.Status, settings: EdgeGlowSettings = .load()) {
        burst(status, settings: settings)
    }

    private static var isStill: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || ThemeStore.shared.resolved.motion == .still
    }

    /// What the user sees of the notch on this screen, in screen-local points (y up), and the shape it draws: the open
    /// panel or island while one is up, else the closed band when it is wider than the physical notch (ears showing).
    /// The notch panel sits above the glow, so the light has to follow whatever that panel shows.
    static func visibleNotch(on screen: NSScreen, physical: CGSize) -> (rect: CGRect, shape: AnyShape)? {
        let manager = NotchPanelManager.shared
        guard screen.hasNotch, !manager.isPillMode else { return nil }
        let radii = NotchConstants.openedCornerRadii
        if let size = openBand(manager.presentation, notchHeight: manager.notchSize.height, scale: manager.panelScale) {
            let panel = manager.panelRect
            let rect = CGRect(x: panel.midX - size.width / 2, y: panel.maxY - size.height, width: size.width, height: size.height)
            guard screen.frame.contains(CGPoint(x: rect.midX, y: rect.midY)) else { return nil }
            return (rect.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY),
                    AnyShape(NotchShape(topCornerRadius: radii.top, bottomCornerRadius: radii.bottom)))
        }
        let rect = manager.visibleCollapsedRect
        guard rect.width > physical.width + 1,
              screen.frame.contains(CGPoint(x: rect.midX, y: rect.midY)) else { return nil }
        return (drawnBand(rect, compact: manager.collapsedMode == .compactIdle)
            .offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY), closedShape)
    }

    /// The open panel's or island's black band as `NotchContentView` lays it out: content width plus the opened top
    /// radius each side; a header the notch's height (scaled with the panel) above the body, and 12 pt of bottom padding
    /// under the full panel. Nil while closed.
    static func openBand(_ presentation: PanelPresentation, notchHeight: CGFloat, scale: CGFloat) -> CGSize? {
        let inset = NotchConstants.openedCornerRadii.top * 2
        switch presentation {
        case .closed: return nil
        case .island: return IslandPlayerLayout.size(notchHeight: notchHeight, scale: scale)
        case .full:
            return CGSize(
                width: NotchConstants.expandedPanelContentWidth * scale + inset,
                height: (notchHeight + NotchConstants.expandedContentHeight(notchHeight: notchHeight)) * scale + 12
            )
        }
    }

    /// The black band is its content plus `2 × bottom radius` of padding (`NotchContentView`), which is
    /// `2 × bottom - top - earExtraWidth` wider than the manager's rect outside compact idle (3 pt a side at the
    /// default radii). The glow must trace the band as drawn, not the rect the manager hit-tests.
    static func drawnBand(_ rect: CGRect, compact: Bool) -> CGRect {
        let radii = NotchConstants.closedCornerRadii
        let overhang = compact ? 0 : max(0, (2 * radii.bottom - radii.top - NotchPanelManager.earExtraWidth) / 2)
        return rect.insetBy(dx: -overhang, dy: 0)
    }

    /// The shape the closed band draws: the system notch curve when there is one, else the plain notch shape.
    private static var closedShape: AnyShape {
        NotchPanelManager.shared.systemNotchPath.map { AnyShape(SystemNotchShape(cgPath: $0)) }
            ?? AnyShape(NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
    }

    var activePanelCount: Int { panels.count }

    private func burst(_ status: EarReadout.Status, settings: EdgeGlowSettings) {
        tearDown()
        let screens = settings.allScreens
            ? NSScreen.screens
            : [ScreenSelector.shared.selectedScreen ?? NSScreen.main ?? NSScreen.screens.first].compactMap { $0 }
        let theme = ThemeStore.shared.resolved
        let still = Self.isStill
        let stops = EdgeGlowSettings.colors(for: status, preset: settings.preset, palette: theme.palette).map(EdgeGlowPaint.rgb)
        let core = (status == .done ? settings.preset.core : nil).map { [EdgeGlowPaint.rgb($0)] }
        let look = EdgeGlowLook(
            settings: settings,
            timing: EdgeGlowTiming(settings.duration, still: still),
            still: still,
            stops: stops,
            // The core takes a whitened tint so it reads as the hot centre of the light.
            core: core ?? stops.map { EdgeGlowPaint.mix($0, .one, 0.3) },
            twinkles: status == .done && settings.preset.twinkles && !still
        )

        running = (look, screens, Date(), screens.map(Self.visibleRect))
        panels = screens.compactMap { makePanel(on: $0, look: look, elapsed: 0) }
        panels.forEach { $0.orderFrontRegardless() }
        observeNotch()

        teardownTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(look.timing.total + 0.1))
            guard !Task.isCancelled else { return }
            self?.tearDown()
        }
    }

    private static func visibleRect(_ screen: NSScreen) -> CGRect? {
        visibleNotch(on: screen, physical: screen.notchSize)?.rect
    }

    /// The panel opening, closing or its ears settling changes the notch shape the light must hug. Observation fires
    /// once per registration and before the change lands, so it re-arms after each redraw and looks on the next turn.
    private func observeNotch() {
        guard running != nil else { return }
        withObservationTracking {
            let manager = NotchPanelManager.shared
            _ = (manager.presentation, manager.visibleCollapsedRect, manager.panelRect, manager.panelScale, manager.collapsedMode)
        } onChange: { [weak self] in
            Task { @MainActor in self?.notchChanged() }
        }
    }

    private func notchChanged() {
        guard let burst = running else { return }
        defer { observeNotch() }
        let notches = burst.screens.map(Self.visibleRect)
        guard notches != burst.notches else { return }
        running?.notches = notches
        // Same light, same moment in its animation: the new panels start `elapsed` seconds in.
        let fresh = burst.screens.compactMap { makePanel(on: $0, look: burst.look, elapsed: Date().timeIntervalSince(burst.start)) }
        fresh.forEach { $0.orderFrontRegardless() }
        panels.forEach { $0.orderOut(nil) }
        panels = fresh
    }

    private func tearDown() {
        running = nil
        teardownTask?.cancel()
        teardownTask = nil
        panels.forEach { $0.orderOut(nil) }
        panels = []
    }

    /// Only the screen the open panel is on keeps the light on its edge; every other screen still shows a closed notch.
    nonisolated static func keepsOnEdge(panelIsOpen: Bool, isPanelScreen: Bool) -> Bool { panelIsOpen && isPanelScreen }

    private func makePanel(on screen: NSScreen, look: EdgeGlowLook, elapsed: TimeInterval) -> NSPanel? {
        let frame = screen.frame
        let bounds = CGRect(origin: .zero, size: frame.size)
        let realOutline = screen.displayOutline
        let outline = realOutline ?? NSBezierPath(roundedRect: bounds, xRadius: Self.fallbackCornerRadius, yRadius: Self.fallbackCornerRadius)
        let physicalNotch = screen.notchSize
        let visible = Self.visibleNotch(on: screen, physical: physicalNotch)
        let notch = visible?.rect.size ?? physicalNotch
        let areas = look.settings.areas.resolved(hasNotch: screen.hasNotch && realOutline != nil)
        // The hardware notch hides every pixel inside its cutout, so the light is traced just outside it. The open panel
        // already draws below the notch, with its whole outline visible, and stays on its edge.
        let panelScreen = ScreenSelector.shared.selectedScreen ?? NSScreen.main
        let outset = Self.keepsOnEdge(panelIsOpen: NotchPanelManager.shared.presentation == .full, isPanelScreen: screen == panelScreen)
            ? 0 : EdgeGlowGeometry.outset(thickness: look.settings.thickness.scale)
        let runs = EdgeGlowArea.ordered.filter(areas.contains).compactMap { area in
            EdgeGlowGeometry.halves(area, outline: outline, size: frame.size, barHeight: physicalNotch.height, closedNotch: visible?.rect, closedShape: visible?.shape ?? Self.closedShape, outset: outset).map { (area, $0) }
        }
        guard !runs.isEmpty else { return nil }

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

        let view = NSView(frame: bounds)
        view.wantsLayer = true
        view.layerUsesCoreImageFilters = true
        panel.contentView = view
        guard let root = view.layer else { return nil }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let painter = EdgeGlowPainter(look: look, bounds: bounds, notch: notch, scale: screen.backingScaleFactor)
        let glow = CALayer()
        glow.frame = bounds
        glow.opacity = 0
        // Layer time flows to every sublayer, mask and animation, so one offset resumes the whole burst part-way through.
        if elapsed > 0 { glow.timeOffset = elapsed }
        for (area, halves) in runs {
            glow.addSublayer(painter.area(area, halves: halves))
        }
        if look.twinkles {
            for (index, (area, halves)) in runs.flatMap({ run in [run, run] }).enumerated() {
                glow.addSublayer(painter.twinkle(area, halves: halves, second: index % 2 == 1))
            }
        }
        root.addSublayer(glow)
        CATransaction.commit()

        glow.add(painter.envelope(), forKey: "fade")
        return panel
    }
}

/// Everything one burst needs to draw, resolved once for all screens.
struct EdgeGlowLook {
    let settings: EdgeGlowSettings
    let timing: EdgeGlowTiming
    let still: Bool
    let stops: [SIMD3<Double>]
    let core: [SIMD3<Double>]
    let twinkles: Bool
}

enum EdgeGlowPaint {
    static func rgb(_ color: Color) -> SIMD3<Double> {
        let c = NSColor(color).usingColorSpace(.sRGB) ?? .white
        return SIMD3(Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent))
    }

    static func mix(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ t: Double) -> SIMD3<Double> { a + (b - a) * t }

    static func cgColor(_ c: SIMD3<Double>) -> CGColor { CGColor(srgbRed: c.x, green: c.y, blue: c.z, alpha: 1) }

    /// `count` bands of colour along one spectrum length, each blended between its neighbouring stops.
    static func bands(_ stops: [SIMD3<Double>], count: Int) -> [SIMD3<Double>] {
        (0..<count).map { k in
            let t = Double(k) / Double(count) * Double(stops.count)
            let j = Int(t)
            return mix(stops[j], stops[(j + 1) % stops.count], t - Double(j))
        }
    }
}

/// The dash for each colour band: band k covers [k·λ/K, (k+1)·λ/K) of every spectrum length λ, overlapping
/// its neighbour by 2 pt so no seam shows. Phase is where the path's start falls inside the pattern.
enum EdgeGlowBands {
    static let count = 12
    static let minimumLength: CGFloat = 900

    static func dashes(lambda: CGFloat, count: Int) -> [(length: CGFloat, phase: CGFloat)] {
        let step = lambda / CGFloat(count)
        return (0..<count).map { k in
            let start = CGFloat(k) * step
            return (min(step + 2, lambda - start), (lambda - start).truncatingRemainder(dividingBy: lambda))
        }
    }
}

/// Builds the layers for one screen. The recipe per area: four stacked strokes from a wide soft bloom to a crisp
/// core, a weighting mask (fading the top bar to the corners, the notch light into the menu bar, and in Still the
/// whole screen toward the notch), and a pour mask that grows out of the notch.
@MainActor
struct EdgeGlowPainter {
    let look: EdgeGlowLook
    let bounds: CGRect
    let notch: CGSize
    let scale: CGFloat

    /// Widest bloom to crisp core, in points for a Thin glow; opacity before intensity.
    private static let layers: [(width: CGFloat, blur: CGFloat, opacity: Float, core: Bool)] = [
        (16, 16, 0.32, false),
        (9, 8, 0.52, false),
        (4, 3, 0.7, false),
        (1.5, 0, 0.95, true),
    ]
    private static let pourWidth: CGFloat = 110
    private static let frameRate = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)

    func area(_ area: EdgeGlowArea, halves: [[CGPoint]]) -> CALayer {
        let thickness = look.settings.thickness.scale
        let length = EdgeGlowGeometry.length(halves[0])
        let lambda = max(length, EdgeGlowBands.minimumLength)
        let moving = look.stops.count > 1 && !look.still
        let lap = area.lap * look.settings.preset.lapFactor * lambda / (2 * length)
        let path = EdgeGlowGeometry.path(halves)

        let weighted = CALayer()
        weighted.frame = bounds
        weighted.mask = weightMask(area)
        let poured = CALayer()
        poured.frame = bounds
        if !look.still { poured.mask = pourMask(halves, width: Self.pourWidth * thickness * area.scale.width) }
        weighted.addSublayer(poured)

        for layer in Self.layers {
            poured.addSublayer(stroke(
                path,
                colors: layer.core ? look.core : look.stops,
                lineWidth: layer.width * thickness * area.scale.width,
                blur: layer.blur * thickness * area.scale.blur,
                opacity: min(1, layer.opacity * look.settings.intensity.factor),
                lambda: lambda,
                lap: moving ? lap : nil
            ))
        }
        return weighted
    }

    /// Night sky's stars: a sparse row of soft white dots that brighten once after the pour, the two sets staggered.
    func twinkle(_ area: EdgeGlowArea, halves: [[CGPoint]], second: Bool) -> CALayer {
        let thickness = look.settings.thickness.scale
        let gap: CGFloat = area == .notch ? 61 : 173
        let container = container(for: EdgeGlowGeometry.path(halves), lineWidth: 7 * thickness, blur: 1.5 * thickness)
        container.layer.opacity = 0
        let dots = shape(container.path, in: container.layer.bounds, color: CGColor(gray: 1, alpha: 1), lineWidth: 7 * thickness, blur: 1.5 * thickness)
        dots.lineCap = .round
        dots.lineDashPattern = [0, NSNumber(value: Double(gap))]
        dots.lineDashPhase = (second ? (area == .notch ? 30 : 86) : 0) + 17
        container.layer.addSublayer(dots)

        let timing = look.timing
        let peak = timing.reveal + (timing.total - timing.reveal) * (second ? 0.62 : 0.34)
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = [0, 0, 0.75, 0.1, 0]
        animation.keyTimes = [0, timing.reveal * 0.9, peak, min(peak + 0.12 * (timing.total + 1.4), timing.total), timing.total]
            .map { NSNumber(value: $0 / timing.total) }
        animation.duration = timing.total
        animation.preferredFrameRateRange = Self.frameRate
        container.layer.add(animation, forKey: "twinkle")
        return container.layer
    }

    /// Fades in over the first 0.3 s of the pour (all of a Still reveal), breathes once on a long hold, eases out.
    func envelope() -> CAAnimation {
        let timing = look.timing
        let fadeIn = look.still ? timing.reveal : 0.3
        let held = timing.reveal + timing.hold
        let breathe = !look.still && timing.hold >= 0.9
        let animation = CAKeyframeAnimation(keyPath: "opacity")
        animation.values = breathe ? [0, 1, 0.9, 1, 0] : [0, 1, 1, 0]
        animation.keyTimes = (breathe ? [0, fadeIn, timing.reveal + timing.hold / 2, held, timing.total] : [0, fadeIn, held, timing.total])
            .map { NSNumber(value: $0 / timing.total) }
        animation.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .linear)]
            + Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: breathe ? 2 : 1)
        animation.duration = timing.total
        animation.preferredFrameRateRange = Self.frameRate
        return animation
    }

    /// One of the four strokes: a blurred container framed to the path, holding one shape per colour band.
    /// The colour travels by moving every band's dash phase together, away from the notch.
    private func stroke(
        _ path: CGPath, colors: [SIMD3<Double>], lineWidth: CGFloat, blur: CGFloat, opacity: Float, lambda: CGFloat, lap: TimeInterval?
    ) -> CALayer {
        let container = container(for: path, lineWidth: lineWidth, blur: blur, cached: lap == nil)
        container.layer.opacity = opacity
        guard colors.count > 1 else {
            container.layer.addSublayer(shape(container.path, in: container.layer.bounds, color: EdgeGlowPaint.cgColor(colors[0]), lineWidth: lineWidth, blur: blur))
            return container.layer
        }
        let bandColors = EdgeGlowPaint.bands(colors, count: EdgeGlowBands.count)
        for (color, dash) in zip(bandColors, EdgeGlowBands.dashes(lambda: lambda, count: EdgeGlowBands.count)) {
            let band = shape(container.path, in: container.layer.bounds, color: EdgeGlowPaint.cgColor(color), lineWidth: lineWidth, blur: blur)
            band.lineDashPattern = [NSNumber(value: Double(dash.length)), NSNumber(value: Double(lambda - dash.length))]
            band.lineDashPhase = dash.phase
            if let lap {
                let travel = CABasicAnimation(keyPath: "lineDashPhase")
                travel.fromValue = dash.phase + lambda
                travel.toValue = dash.phase
                travel.duration = lap
                travel.repeatCount = .infinity
                travel.preferredFrameRateRange = Self.frameRate
                band.add(travel, forKey: "travel")
            }
            container.layer.addSublayer(band)
        }
        return container.layer
    }

    /// A layer framed to the path's bounds plus room for the blur (a full-screen frame would blur the whole screen),
    /// and the path moved into it. The window clips anything past the screen edge.
    private func container(for path: CGPath, lineWidth: CGFloat, blur: CGFloat, cached: Bool = true) -> (layer: CALayer, path: CGPath) {
        let pad = lineWidth / 2 + blur * 3
        let frame = path.boundingBoxOfPath.insetBy(dx: -pad, dy: -pad)
        var shift = CGAffineTransform(translationX: -frame.minX, y: -frame.minY)
        let layer = CALayer()
        layer.frame = frame
        if blur > 0 {
            layer.filters = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: blur]).map { [$0] }
            // Static light is blurred once and cached; travelling bands change every frame, where a cache only adds a pass.
            layer.shouldRasterize = cached
            layer.rasterizationScale = blur >= 8 ? max(1, scale / 2) : scale
        }
        return (layer, path.copy(using: &shift) ?? path)
    }

    private func shape(_ path: CGPath, in bounds: CGRect, color: CGColor, lineWidth: CGFloat, blur: CGFloat) -> CAShapeLayer {
        let shape = CAShapeLayer()
        shape.frame = bounds
        // The wide blurred strokes don't need full resolution under the blur.
        shape.contentsScale = blur >= 8 ? max(1, scale / 2) : scale
        shape.path = path
        shape.fillColor = nil
        shape.strokeColor = color
        shape.lineWidth = lineWidth
        shape.lineJoin = .round
        return shape
    }

    /// A wide stroke per half that grows out of the notch, quick out and settling as it arrives.
    private func pourMask(_ halves: [[CGPoint]], width: CGFloat) -> CALayer {
        let mask = CALayer()
        mask.frame = bounds
        for half in halves {
            let front = CAShapeLayer()
            front.frame = bounds
            front.path = EdgeGlowGeometry.path([half])
            front.fillColor = nil
            front.strokeColor = CGColor(gray: 0, alpha: 1)
            front.lineWidth = width
            front.lineJoin = .round
            let pour = CABasicAnimation(keyPath: "strokeEnd")
            pour.fromValue = 0
            pour.toValue = 1
            pour.duration = look.timing.reveal
            pour.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 0.84, 0.3, 1)
            pour.preferredFrameRateRange = Self.frameRate
            front.add(pour, forKey: "pour")
            mask.addSublayer(front)
        }
        return mask
    }

    private func weightMask(_ area: EdgeGlowArea) -> CALayer? {
        switch area {
        case .topBar:
            // Brightest under the notch, fading out toward the corners.
            let gradient = CAGradientLayer()
            gradient.frame = bounds
            gradient.startPoint = CGPoint(x: 0, y: 0.5)
            gradient.endPoint = CGPoint(x: 1, y: 0.5)
            gradient.colors = [0, 0.75, 1, 0.75, 0].map { CGColor(gray: 1, alpha: $0) }
            gradient.locations = [0, 0.3, 0.5, 0.7, 1]
            return gradient
        case .notch:
            // Full strength around the notch, dying out along the menu bar past its corners.
            // From the band's centre to its corner, so an open panel (tall, wide) is lit all round.
            let reach = hypot(notch.width / 2, notch.height / 2)
            let radius = reach + EdgeGlowGeometry.notchReach
            return radial(center: CGPoint(x: bounds.midX, y: bounds.maxY - notch.height / 2), radius: radius,
                          alphas: [1, 1, 0], locations: [0, (reach + 6) / radius, 1])
        default:
            guard look.still else { return nil }
            // Still has no pour to say where the light comes from, so it leans toward the notch instead.
            let reach = bounds.width * 0.76
            let radius = max(reach, hypot(bounds.width / 2, bounds.height))
            return radial(center: CGPoint(x: bounds.midX, y: bounds.maxY), radius: radius,
                          alphas: [1, 0.8, 0.28, 0.28], locations: [0, 0.45 * reach / radius, reach / radius, 1])
        }
    }

    private func radial(center: CGPoint, radius: CGFloat, alphas: [CGFloat], locations: [CGFloat]) -> CAGradientLayer {
        let gradient = CAGradientLayer()
        gradient.type = .radial
        gradient.frame = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        gradient.startPoint = CGPoint(x: 0.5, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.colors = alphas.map { CGColor(gray: 1, alpha: $0) }
        gradient.locations = locations.map { NSNumber(value: Double($0)) }
        return gradient
    }
}

enum EdgeGlowGeometry {
    /// How far the notch's light runs along the top edge past the notch, before its mask fades it out.
    static let notchReach: CGFloat = 48

    /// The area as two runs that leave the notch (or the top centre) in opposite directions, in screen-local
    /// points with y up. Both start at the same point, so a pour and the travelling colour mirror each other.
    /// How far the notch's light moves outward from the outline it traces: half the nominal stroke (7 pt for a Thin glow),
    /// so the whole stroke lies outside the hardware cutout instead of half of it being hidden inside.
    static func outset(thickness: CGFloat) -> CGFloat { 3.5 * thickness }

    /// Where the outset fades back to nothing, measured down from the top edge: the notch's top corners flare into the
    /// screen edge, so the light has to stay on the edge there instead of leaving it.
    static let outsetTaper: CGFloat = 8

    /// `run` pushed `distance` away from `centre` along its own normals, fading out within `outsetTaper` of `top`.
    /// Long segments are split first so a straight edge moves as one piece.
    static func outset(_ run: [CGPoint], by distance: CGFloat, about centre: CGPoint, top: CGFloat) -> [CGPoint] {
        guard distance > 0, run.count > 1 else { return run }
        var dense = [run[0]]
        for (a, b) in zip(run, run.dropFirst()) {
            let steps = max(1, Int((hypot(b.x - a.x, b.y - a.y) / 4).rounded(.up)))
            for step in 1...steps {
                let t = CGFloat(step) / CGFloat(steps)
                dense.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            }
        }
        return dense.indices.map { index in
            let p = dense[index]
            let before = dense[max(0, index - 1)], after = dense[min(dense.count - 1, index + 1)]
            let (tx, ty) = (after.x - before.x, after.y - before.y)
            let length = hypot(tx, ty)
            guard length > 0 else { return p }
            var normal = CGPoint(x: -ty / length, y: tx / length)
            if normal.x * (p.x - centre.x) + normal.y * (p.y - centre.y) < 0 { normal = CGPoint(x: -normal.x, y: -normal.y) }
            let fade = min(1, max(0, (top - p.y) / outsetTaper))
            return CGPoint(x: p.x + normal.x * distance * fade, y: p.y + normal.y * distance * fade)
        }
    }

    static func halves(_ area: EdgeGlowArea, outline: NSBezierPath, size: CGSize, barHeight: CGFloat, closedNotch: CGRect? = nil, closedShape: AnyShape = AnyShape(NotchShape()), outset distance: CGFloat = 0) -> [[CGPoint]]? {
        if area == .topBar {
            let y = size.height - barHeight
            let start = CGPoint(x: size.width / 2, y: y)
            return [[start, CGPoint(x: size.width, y: y)], [start, CGPoint(x: 0, y: y)]]
        }
        if area == .notch, let closedNotch { return closedShapeHalves(closedNotch, shape: closedShape, outset: distance) }
        guard let ring = ringHalves(outline: outline, midX: size.width / 2) else { return nil }
        guard area == .notch else { return ring }
        let top = outline.bounds.maxY
        let centre = CGPoint(x: size.width / 2, y: top - barHeight / 2)
        return ring.map { half in
            guard let rise = half.firstIndex(where: { $0.y >= top - 0.5 }) else { return half }
            // The notch's own outline moves out of the cutout; the run along the menu bar after it stays on the edge.
            let around = outset(Array(half[...rise]), by: distance, about: centre, top: top)
            let end = around.last ?? half[rise]
            let direction: CGFloat = end.x >= centre.x ? 1 : -1
            return truncate(around + [CGPoint(x: end.x + direction * notchReach, y: end.y)], to: length(around) + notchReach)
        }
    }

    /// The closed band's own outline (the shape it draws in `rect`) as two runs from the middle of its lower edge, round
    /// each bottom corner, up the side, then out along the top edge by `notchReach`.
    static func closedShapeHalves(_ rect: CGRect, shape: some Shape, outset distance: CGFloat = 0) -> [[CGPoint]] {
        var outline: [CGPoint] = []
        var current = CGPoint.zero
        shape.path(in: CGRect(origin: .zero, size: rect.size)).cgPath.applyWithBlock { ptr in
            let el = ptr.pointee
            let p = el.points
            switch el.type {
            case .moveToPoint, .addLineToPoint:
                current = p[0]
                outline.append(current)
            case .addQuadCurveToPoint:
                let (start, c, end) = (current, p[0], p[1])
                for step in 1...8 {
                    let t = CGFloat(step) / 8, u = 1 - t
                    outline.append(CGPoint(x: u * u * start.x + 2 * u * t * c.x + t * t * end.x, y: u * u * start.y + 2 * u * t * c.y + t * t * end.y))
                }
                current = end
            case .addCurveToPoint:
                let (start, c1, c2, end) = (current, p[0], p[1], p[2])
                for step in 1...8 {
                    let t = CGFloat(step) / 8, u = 1 - t
                    let b0 = u * u * u, b1 = 3 * u * u * t, b2 = 3 * u * t * t, b3 = t * t * t
                    outline.append(CGPoint(x: b0 * start.x + b1 * c1.x + b2 * c2.x + b3 * end.x, y: b0 * start.y + b1 * c1.y + b2 * c2.y + b3 * end.y))
                }
                current = end
            default: break
            }
        }
        // A shape that closes with a line back to its start would run the glow back along the top.
        if outline.count > 1, outline.last == outline.first { outline.removeLast() }
        // Local coordinates are y down from the band's top-left; the glow wants screen-local y up.
        let points = outline.map { CGPoint(x: rect.minX + $0.x, y: rect.maxY - $0.y) }
        guard let split = points.firstIndex(where: { $0.x >= rect.midX }), split > 0, let end = points.last else {
            return [[CGPoint(x: rect.midX, y: rect.minY)], [CGPoint(x: rect.midX, y: rect.minY)]]
        }
        let (a, b) = (points[split - 1], points[split])
        let t = b.x > a.x ? (rect.midX - a.x) / (b.x - a.x) : 0
        let start = CGPoint(x: rect.midX, y: a.y + t * (b.y - a.y))
        // Out from the band's centre, so the stroke sits outside the black (and the cutout inside it).
        let toTop = outset([start] + points[split...], by: distance, about: CGPoint(x: rect.midX, y: rect.midY), top: rect.maxY)
        let tip = toTop.last ?? end
        let run = truncate(toTop + [CGPoint(x: tip.x + notchReach, y: tip.y)], to: length(toTop) + notchReach)
        let mirrored = run.map { CGPoint(x: 2 * rect.midX - $0.x, y: $0.y) }
        return [run, mirrored]
    }

    /// The outline split at its centre line: from the highest crossing (the notch's lower edge, or the top centre)
    /// both ways round to the lowest (the bottom centre).
    static func ringHalves(outline: NSBezierPath, midX: CGFloat) -> [[CGPoint]]? {
        let points = polygon(outline.flattened)
        let count = points.count
        guard count >= 3 else { return nil }

        var crossings: [(index: Int, point: CGPoint)] = []
        for index in points.indices {
            let a = points[index], b = points[(index + 1) % count]
            // A vertex on the line counts once, as the start of the edge leaving it.
            guard a.x != b.x, b.x != midX, (a.x - midX) * (b.x - midX) <= 0 else { continue }
            let t = (midX - a.x) / (b.x - a.x)
            crossings.append((index, CGPoint(x: midX, y: a.y + t * (b.y - a.y))))
        }
        guard let top = crossings.max(by: { $0.point.y < $1.point.y }),
              let bottom = crossings.min(by: { $0.point.y < $1.point.y }),
              top.index != bottom.index else { return nil }

        var forward = [top.point]
        var index = (top.index + 1) % count
        while index != (bottom.index + 1) % count {
            forward.append(points[index])
            index = (index + 1) % count
        }
        forward.append(bottom.point)

        var backward = [top.point]
        index = top.index
        while index != bottom.index {
            backward.append(points[index])
            index = (index - 1 + count) % count
        }
        backward.append(bottom.point)
        return [forward, backward]
    }

    static func length(_ run: [CGPoint]) -> CGFloat {
        zip(run, run.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
    }

    static func truncate(_ run: [CGPoint], to limit: CGFloat) -> [CGPoint] {
        guard let first = run.first else { return [] }
        var out = [first]
        var left = limit
        for (a, b) in zip(run, run.dropFirst()) {
            let step = hypot(b.x - a.x, b.y - a.y)
            if step >= left {
                let t = step > 0 ? left / step : 0
                out.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
                return out
            }
            out.append(b)
            left -= step
        }
        return out
    }

    static func path(_ runs: [[CGPoint]]) -> CGPath {
        let path = CGMutablePath()
        for run in runs where !run.isEmpty {
            path.addLines(between: run)
        }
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
