import SwiftUI

/// NotchDeck's night palette: a black band continuing the hardware notch into a night field,
/// lime glow for live agents, and amber kept strictly for an agent that needs you.
enum NightPalette {
    static var ground: Color { ThemeStore.shared.resolved.palette.ground }
    static var groundLift: Color { ThemeStore.shared.resolved.palette.groundLift }
    static var well: Color { ThemeStore.shared.resolved.palette.well }
    static var glow: Color { ThemeStore.shared.resolved.palette.aliveFill }
    static var glowInk: Color { ThemeStore.shared.resolved.palette.aliveInk }
    static var needsYou: Color { ThemeStore.shared.resolved.palette.needsYouFill }
    static var slate: Color { ThemeStore.shared.resolved.palette.inkDim }
    static var slateDeep: Color { ThemeStore.shared.resolved.palette.slateDeep }
    static var ink: Color { ThemeStore.shared.resolved.palette.inkPrimary }

    /// The expanded panel: pure black under the notch, fading into the night field.
    static var panelBackground: LinearGradient {
        ThemeStore.shared.resolved.palette.panelBackground(panelHeight: NotchConstants.expandedPanelSize.height)
    }

    static func panelBackground(bandHeight: CGFloat, panelHeight: CGFloat) -> LinearGradient {
        ThemeStore.shared.resolved.palette.panelBackground(bandHeight: bandHeight, panelHeight: panelHeight)
    }
}

enum PetMood: Equatable {
    case needsYou, working, idle, asleep

    /// A session can be processing while its task still reads idle (between tool calls).
    init(task: NotchiTask, isProcessing: Bool = false) {
        if isProcessing, task == .idle || task == .sleeping {
            self = .working
            return
        }
        switch task {
        case .waiting: self = .needsYou
        case .working, .compacting: self = .working
        case .sleeping: self = .asleep
        case .idle: self = .idle
        }
    }

    var color: Color { color(in: ThemeStore.shared.resolved.palette) }

    func color(in palette: ThemePalette) -> Color {
        switch self {
        case .needsYou: palette.needsYouFill
        case .working: palette.aliveFill
        case .idle: palette.inkDim
        case .asleep: palette.slateDeep
        }
    }

    var inkColor: Color {
        let palette = ThemeStore.shared.resolved.palette
        switch self {
        case .needsYou: return palette.needsYouInk
        case .working: return palette.aliveInk
        case .idle: return palette.inkDim
        case .asleep: return palette.slateDeep
        }
    }

    func bandColor(in palette: ThemePalette) -> Color {
        switch self {
        case .needsYou: palette.bandNeedsYou
        case .working: palette.bandAlive
        case .idle: palette.bandSlate
        case .asleep: palette.bandSlateDeep
        }
    }

    var label: String {
        switch self {
        case .needsYou: String(localized: "needs you")
        case .working: String(localized: "busy")
        case .idle: String(localized: "resting")
        case .asleep: String(localized: "asleep")
        }
    }
}

/// One agent drawn as a small glowing creature: it breathes while working, naps when idle,
/// and bobs with a raised flag when it needs you.
struct GlowPet: View {
    let mood: PetMood
    var size: CGFloat = 22
    /// How many agents need you; above one, the badge shows the count instead of "!".
    var needsYouCount = 1
    /// Glow radius as a fraction of size; the closed-notch ear uses a tighter glow so the notch edge doesn't cut it.
    var glowSpread: CGFloat = 0.45
    /// Closed-notch ears always sit on `#000000` and read the band-safe palette roles.
    var onBand: Bool = false
    /// Draws from this pack instead of the live theme; gallery previews use it.
    var pack: ThemePack? = nil
    /// The agent's name; the monogram avatar shows its first letter.
    var label: String? = nil
    /// Session number shown beside the monogram letter when two names share a first letter.
    var labelNumber: Int? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    /// True when something on the creature actually moves; otherwise a 30fps timeline would redraw an identical frame.
    static func animates(mood: PetMood, style: AvatarStyle, glow: GlowStyle, motion: MotionStyle) -> Bool {
        guard motion != .still, mood != .asleep else { return false }
        let hasLiveEyes = (style == .glow || style == .orb) && mood == .working
        return glow != .off || hasLiveEyes || mood == .needsYou
    }

    /// The needs-you bob: lively springs quickly, calm drifts slowly, still does not move.
    static func bob(for motion: MotionStyle) -> (amplitude: CGFloat, period: Double) {
        switch motion {
        case .lively: (2.5, 1.2)
        case .calm: (1.8, 1.8)
        case .still: (0, 1)
        }
    }

    var body: some View {
        let resolved = ThemeStore.shared.resolved
        let moves = Self.animates(
            mood: mood, style: pack?.avatar ?? resolved.avatar,
            glow: pack?.glow ?? resolved.glow, motion: pack?.motion ?? resolved.motion
        )
        if reduceMotion || isAnimationPaused || !moves {
            pet(at: 0, still: true)
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                pet(at: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func pet(at t: Double, still: Bool = false) -> some View {
        let resolved = ThemeStore.shared.resolved
        let palette = pack?.palette ?? resolved.palette
        let style = pack?.avatar ?? resolved.avatar
        let glowStyle = pack?.glow ?? resolved.glow
        let corners = pack?.corners ?? resolved.corners
        let bodyColor = onBand ? mood.bandColor(in: palette) : mood.color(in: palette)
        let accentForeground = onBand ? palette.bandOnAccent : palette.onAccent
        let badgeColor = onBand ? palette.bandNeedsYou : palette.needsYouFill
        let ringColor = onBand ? nil : palette.avatarRing
        let typography = pack?.typography ?? resolved.typography
        let surface = onBand ? palette.bandBlack : palette.ground

        let wave = { (period: Double) in sin(t * 2 * .pi / period) }
        let strength: Double = switch glowStyle {
        case .off: 0
        case .soft: 1
        case .bright: 1.4
        }
        let baseGlow: Double = switch mood {
        case .needsYou: 0.75 + 0.2 * wave(1.6)
        case .working: 0.55 + 0.3 * wave(2.4)
        case .idle: 0.18 + 0.06 * wave(5)
        case .asleep: 0.06
        }
        let glow = strength * baseGlow
        let bobMotion = Self.bob(for: pack?.motion ?? resolved.motion)
        let bob: CGFloat = mood == .needsYou ? CGFloat(-bobMotion.amplitude * wave(bobMotion.period)) * size / 22 : 0
        // A quick blink every few seconds; asleep eyes stay shut.
        let blinking = mood != .asleep && !still && t.truncatingRemainder(dividingBy: 4.3) < 0.12
        let eyesClosed = blinking || mood == .idle || mood == .asleep

        let bodyShape: AnyShape = switch style {
        case .glow: AnyShape(RoundedRectangle(cornerRadius: size * 0.46, style: .continuous))
        case .monogram: AnyShape(RoundedRectangle(cornerRadius: corners.radius(size * 0.3), style: .continuous))
        case .orb, .dot, .sunDisc: AnyShape(Circle())
        }
        // Dot and sun disc read mood by form: solid working, hollow idle, small asleep, large needs-you.
        let discScale: CGFloat = switch mood {
        case .needsYou: 1.15
        case .working, .idle: 1
        case .asleep: 0.6
        }
        // Asleep reads by shape too: the glow body settles flat, the orb and monogram shrink.
        let asleepGlow = style == .glow && mood == .asleep
        let monogramScale: CGFloat = mood == .asleep ? discScale : 1
        let orbScale: CGFloat = switch mood {
        case .asleep: discScale
        case .idle: 0.9
        default: 1
        }
        let bodyFrame: CGSize = switch style {
        case .glow: CGSize(width: size, height: size * (asleepGlow ? 0.7 : 0.86))
        case .monogram: CGSize(width: size * monogramScale, height: size * 0.86 * monogramScale)
        case .orb: CGSize(width: size * 0.9 * orbScale, height: size * 0.9 * orbScale)
        case .dot: CGSize(width: size * 0.62 * discScale, height: size * 0.62 * discScale)
        case .sunDisc: CGSize(width: size * 0.9 * discScale, height: size * 0.9 * discScale)
        }
        let hollow = mood == .idle && (style == .dot || style == .sunDisc || style == .monogram)
            || mood == .asleep && style == .monogram
        let dim = mood == .asleep && (style == .dot || style == .sunDisc || style == .monogram) ? 0.55 : 1.0
        let ringWidth = style == .monogram ? 1.5 : max(1.5, size * 0.09)

        // A resting orb is a flat pebble: no specular highlight.
        let fill: AnyShapeStyle = style == .orb && mood != .idle
            ? AnyShapeStyle(RadialGradient(
                colors: [bodyColor.mix(with: .white, by: 0.35), bodyColor, bodyColor.mix(with: .black, by: 0.25)],
                center: UnitPoint(x: 0.35, y: 0.3),
                startRadius: 0,
                endRadius: size * 0.65
            ))
            : AnyShapeStyle(bodyColor)

        return ZStack {
            Group {
                if hollow {
                    bodyShape.stroke(bodyColor, lineWidth: ringWidth).padding(ringWidth / 2)
                } else {
                    bodyShape.fill(fill)
                }
            }
                .frame(width: bodyFrame.width, height: bodyFrame.height)
                .mask { if style == .sunDisc && !hollow { sunBands } else { Color.black } }
                .opacity(dim)
                .shadow(color: bodyColor.opacity(glow * dim), radius: size * glowSpread, y: size * glowSpread * 0.3)
                .overlay {
                    if let ringColor, !hollow {
                        bodyShape.stroke(ringColor, lineWidth: 1)
                    }
                }
                .overlay {
                    switch style {
                    case .glow, .orb:
                        eyes(closed: eyesClosed, color: accentForeground)
                    case .monogram:
                        if let letter = label?.trimmingCharacters(in: .whitespaces).first {
                            let solid = mood == .working || mood == .needsYou
                            let glyph = size * 0.5 * monogramScale
                            (Text(String(letter).uppercased()).font(typography.font(size: glyph, weight: .bold))
                                + Text(labelNumber.map { String(min($0, 99)) } ?? "").font(typography.font(size: glyph * 0.6, weight: .bold)))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(width: bodyFrame.width - 2 * ringWidth)
                                .foregroundStyle(solid ? accentForeground : palette.inkDimText.opacity(mood == .asleep ? 0.55 : 1))
                        }
                    case .dot, .sunDisc:
                        EmptyView()
                    }
                }
                // Anchored at the bottom: the flatter asleep body sinks to the same baseline.
                .offset(y: asleepGlow ? size * 0.08 : 0)

            if mood == .needsYou {
                Group {
                    if needsYouCount > 1 {
                        Text("\(min(needsYouCount, 9))")
                            .font(typography.font(size: size * 0.4, weight: .black))
                    } else {
                        Image(systemName: "exclamationmark")
                            .font(typography.font(size: size * 0.36, weight: .black))
                    }
                }
                    .foregroundStyle(accentForeground)
                    .frame(width: size * 0.52, height: size * 0.52)
                    .background {
                        // Knocks the badge out of the creature so the two stay separate at 15pt.
                        if ringColor == nil { Circle().fill(surface).padding(-1) }
                        Circle().fill(badgeColor)
                    }
                    .overlay {
                        if let ringColor {
                            Circle().stroke(ringColor, lineWidth: 1)
                        }
                    }
                    .offset(x: size * 0.5, y: -size * 0.5)
            }
        }
        .offset(y: bob)
        .frame(width: size * 1.3, height: size * 1.2)
        .accessibilityElement()
        .accessibilityLabel(mood.label)
    }

    /// Three cuts across the lower half of the disc: a rising-sun silhouette.
    private var sunBands: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack(alignment: .top) {
                Rectangle().fill(.black)
                ForEach([(0.56, 0.05), (0.7, 0.07), (0.85, 0.09)], id: \.0) { top, height in
                    Rectangle()
                        .frame(height: max(1, h * height))
                        .offset(y: h * top)
                        .blendMode(.destinationOut)
                }
            }
            .compositingGroup()
        }
    }

    private func eyes(closed: Bool, color: Color) -> some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<2, id: \.self) { _ in
                Capsule()
                    .fill(color)
                    .frame(width: size * 0.13, height: closed ? max(1, size * 0.04) : size * 0.2)
            }
        }
        .offset(y: -size * 0.04)
    }
}

/// Numbers for monograms whose first letters collide, so "N1" and "N2" tell two sessions apart.
enum MonogramLabel {
    /// Reuses the "#N" session number in a title; otherwise ranks the title among its colliding names.
    static func numbers(for titles: [String]) -> [Int?] {
        let letters = titles.map { $0.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } }
        return titles.indices.map { i in
            guard let letter = letters[i], letters.filter({ $0 == letter }).count > 1 else { return nil }
            if let range = titles[i].range(of: " #", options: .backwards), let n = Int(titles[i][range.upperBound...]) {
                return n
            }
            let rank = titles.indices.filter { j in
                letters[j] == letter && (titles[j], j) < (titles[i], i)
            }.count
            return rank + 1
        }
    }
}

/// One creature in the flock: a hooked session or an agent seen only through Herdr.
struct FlockMember: Identifiable {
    let id: String
    let title: String
    let mood: PetMood
    let startedAt: Date?
    var caption: String? = nil
    var collision: String? = nil
    var helperCount: Int = 0
    var planFraction: String? = nil
    /// Found by process scan, so presence only: no activity, approvals or reply.
    var isUnhooked = false
}

/// Pagination dots whose active pill stretches: the leading edge springs stiffly, the trailing edge lags.
private struct PageDots: View {
    let count: Int
    let current: Int
    let needsYou: [Bool]
    let onSelect: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @State private var leading: CGFloat?
    @State private var trailing: CGFloat?

    private let pitch: CGFloat = 14
    private let dot: CGFloat = 5

    var body: some View {
        let style = ThemeStore.shared.resolved.motion
        ZStack(alignment: .leading) {
            HStack(spacing: 0) {
                ForEach(0..<count, id: \.self) { page in
                    Button { onSelect(page) } label: {
                        Circle()
                            .fill(NightPalette.slate.opacity(0.5))
                            .frame(width: dot * panelScale, height: dot * panelScale)
                            .opacity(page == current ? 0 : 1)
                            .overlay {
                                if needsYou.indices.contains(page), needsYou[page] {
                                    Circle()
                                        .stroke(PetMood.needsYou.color, lineWidth: 1)
                                        .frame(width: (dot + 3) * panelScale, height: (dot + 3) * panelScale)
                                }
                            }
                            .frame(width: pitch * panelScale, height: 16 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Page \(page + 1) of \(count)"))
                    .accessibilityAddTraits(page == current ? .isSelected : [])
                }
            }
            // Taller hit area without growing the row: the 16pt frame overhangs 4pt above and below.
            .padding(.vertical, -4 * panelScale)
            Capsule()
                .fill(NightPalette.ink.opacity(0.7))
                .frame(
                    width: max(dot * panelScale, (trailing ?? 0) - (leading ?? 0)),
                    height: dot * panelScale
                )
                .offset(x: leading ?? 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onAppear { settle(animated: false, style: style) }
        .onChange(of: current) { settle(animated: true, style: style) }
        .onChange(of: panelScale) { settle(animated: false, style: style) }
    }

    private func settle(animated: Bool, style: MotionStyle) {
        let slot = pitch * panelScale
        let pillWidth = 14 * panelScale
        let start = CGFloat(current) * slot + (slot - pillWidth) / 2
        let damping: Double = style == .lively ? 0.85 : 1
        let paged = animated && Motion.select(style, reduceMotion: reduceMotion) != nil
        withAnimation(paged ? .spring(response: 0.25, dampingFraction: damping) : nil) { leading = start }
        withAnimation(paged ? .spring(response: 0.45, dampingFraction: damping) : nil) { trailing = start + pillWidth }
    }
}

/// Every live agent as a creature on one baseline, the one that needs you larger and raised.
struct FlockStrip: View {
    let members: [FlockMember]
    let selectedId: String?
    let onSelect: (String) -> Void

    /// One name per agent per viewport: a lone session already titles the feed below.
    private var showsNames: Bool { members.count > 1 }

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollState = ScrollState()

    private static let columnIdealWidth: CGFloat = 75
    private static let columnMaxWidth: CGFloat = 96
    private static let edgeFadeWidth: CGFloat = 14

    private struct ScrollState: Equatable {
        var canScrollLeft = false
        var canScrollRight = true
        var visibleCount = 1
        var firstVisibleIndex = 0
        var firstWholeIndex = 0
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            centredRow
            overflowRow
        }
        .padding(.top, 6 * panelScale)
        .padding(.bottom, 4 * panelScale)
    }

    private var centredRow: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(members) { member in
                creature(member)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var overflowRow: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                ScrollView(.horizontal) {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(members) { member in
                            creature(member)
                                .id(member.id)
                        }
                    }
                }
                .scrollIndicators(.never)
                .scrollClipDisabled()
                .onScrollGeometryChange(for: ScrollState.self) { geo in
                    let offsetX = geo.contentOffset.x + geo.contentInsets.leading
                    let contentWidth = geo.contentSize.width
                    let viewportWidth = geo.containerSize.width
                    let columnWidth = Self.columnIdealWidth * panelScale
                    return ScrollState(
                        canScrollLeft: offsetX > 1,
                        canScrollRight: contentWidth == 0 || offsetX + viewportWidth < contentWidth - 1,
                        visibleCount: max(1, Int(floor(viewportWidth / columnWidth))),
                        firstVisibleIndex: max(0, Int(floor((offsetX + 1) / columnWidth))),
                        firstWholeIndex: max(0, Int(ceil(max(0, offsetX - 1) / columnWidth)))
                    )
                } action: { _, newState in
                    if scrollState != newState {
                        scrollState = newState
                    }
                }
                // Fade only edges that have hidden content while keeping vertical room for glow and raised badges.
                .padding(.vertical, 24 * panelScale)
                .mask {
                    GeometryReader { geo in
                        let fade = min(Self.edgeFadeWidth * panelScale, geo.size.width / 4)
                        let leadingStop = fade / max(geo.size.width, 1)
                        let trailingStop = 1 - leadingStop
                        LinearGradient(
                            stops: [
                                .init(color: scrollState.canScrollLeft ? .clear : .black, location: 0),
                                .init(color: .black, location: leadingStop),
                                .init(color: .black, location: trailingStop),
                                .init(color: scrollState.canScrollRight ? .clear : .black, location: 1),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    }
                }
                .padding(.vertical, -24 * panelScale)
            }
            .fixedSize(horizontal: false, vertical: true)
                pageDots(proxy: proxy)
            }
            .onAppear {
                if let firstId = members.first?.id {
                    proxy.scrollTo(firstId, anchor: .leading)
                }
            }
            .onChange(of: members.first?.id) { _, newFirstId in
                guard let newFirstId else { return }
                if reduceMotion {
                    proxy.scrollTo(newFirstId, anchor: .leading)
                } else {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(newFirstId, anchor: .leading)
                    }
                }
            }
        }
        .onDisappear { scrollState = ScrollState() }
    }

    @ViewBuilder
    private func pageDots(proxy: ScrollViewProxy) -> some View {
        let starts = Self.pageStarts(count: members.count, visible: scrollState.visibleCount)
        if starts.count > 1 {
            let current = scrollState.canScrollRight
                ? Self.currentPage(starts: starts, firstWhole: scrollState.firstWholeIndex)
                : starts.count - 1
            PageDots(
                count: starts.count,
                current: current,
                needsYou: starts.indices.map { page in
                    page != current && members.indices.contains { index in
                        index >= starts[page] && index < starts[page] + scrollState.visibleCount
                            && members[index].mood == .needsYou
                    }
                }
            ) { page in
                let isLast = page == starts.count - 1
                let target = members[isLast ? members.count - 1 : starts[page]].id
                let anchor: UnitPoint = isLast ? .trailing : .leading
                if reduceMotion {
                    proxy.scrollTo(target, anchor: anchor)
                } else {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        proxy.scrollTo(target, anchor: anchor)
                    }
                }
            }
            .padding(.top, 2 * panelScale)
        }
    }

    /// First member index of each page; the last page is pulled back so it is always full.
    static func pageStarts(count: Int, visible: Int) -> [Int] {
        let visible = max(1, visible)
        guard count > visible else { return [0] }
        let pages = (count + visible - 1) / visible
        return (0..<pages).map { min($0 * visible, count - visible) }
    }

    static func currentPage(starts: [Int], firstWhole: Int) -> Int {
        starts.indices.min { abs(starts[$0] - firstWhole) < abs(starts[$1] - firstWhole) } ?? 0
    }

    private func monogramNumber(for member: FlockMember) -> Int? {
        members.firstIndex { $0.id == member.id }.flatMap { MonogramLabel.numbers(for: members.map(\.title))[$0] }
    }

    private func creature(_ member: FlockMember) -> some View {
        let mood = member.mood
        let isSelected = member.id == selectedId
        // Length is time: the shadow under a creature grows with how long its session has run.
        let minutes = member.startedAt.map { Date().timeIntervalSince($0) / 60 } ?? 0
        let shadowWidth = 8 + min(minutes / 120, 1) * 30
        let petScale: CGFloat = mood == .needsYou ? 34.0 / 22 : 1

        return Button(action: { onSelect(member.id) }) {
            VStack(spacing: 3 * panelScale) {
                // Drawn at the resting size and scaled, so ring, eyes and badge text grow with the pop;
                // an animated `size` would step the font and stroke values.
                GlowPet(mood: mood, size: 22 * panelScale, label: member.title, labelNumber: monogramNumber(for: member))
                    .scaleEffect(petScale, anchor: .bottom)
                    .frame(width: 22 * 1.3 * panelScale * petScale, height: 22 * 1.2 * panelScale * petScale, alignment: .bottom)
                    .padding(.bottom, (mood == .needsYou ? 6 : 0) * panelScale)
                // The shared ground line under every creature's feet, with its time shadow on it.
                ZStack {
                    Rectangle()
                        .fill(NightPalette.slateDeep.opacity(0.5))
                        .frame(height: 1)
                    Capsule()
                        .fill(mood.color.opacity(0.35))
                        .frame(width: shadowWidth * panelScale, height: 2)
                }
                VStack(spacing: 0) {
                    if showsNames {
                        Text(member.title)
                            .panelFont(size: 11, weight: .semibold)
                            .truncationMode(.middle)
                            .foregroundColor(mood == .needsYou ? ThemeStore.shared.resolved.palette.needsYouInk : NightPalette.ink)
                    }
                    if let collision = member.collision {
                        // Wide type can't fit "same file": fall back to "file", then to the link icon alone.
                        ViewThatFits(in: .horizontal) {
                            collisionLabel(collision)
                            collisionLabel(collision.split(separator: " ").last.map(String.init))
                            collisionLabel(nil)
                        }
                        .foregroundColor(TerminalColors.red)
                    } else if let caption = member.caption {
                        HStack(spacing: 2 * panelScale) {
                            if member.isUnhooked {
                                Image(systemName: "bolt.horizontal.circle")
                                    .panelIcon(size: 9, weight: .medium)
                                    .help(String(localized: "No hooks: presence only"))
                            }
                            Text(caption)
                                .panelFont(size: 10)
                                .monospacedDigit()
                        }
                        .foregroundColor(TerminalColors.secondaryText)
                    } else {
                        Text(Self.sessionCaption(mood: mood, minutes: minutes, helperCount: member.helperCount, planFraction: member.planFraction))
                            .panelFont(size: 10)
                            .foregroundColor(mood == .needsYou && !showsNames ? ThemeStore.shared.resolved.palette.needsYouInk : TerminalColors.secondaryText)
                            .monospacedDigit()
                    }
                }
                .lineLimit(1)
                .padding(.horizontal, 6 * panelScale)
                .padding(.vertical, 2 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
                        .fill(isSelected ? NightPalette.well : .clear)
                )
            }
            .frame(
                idealWidth: Self.columnIdealWidth * panelScale,
                maxWidth: Self.columnMaxWidth * panelScale
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            [
                member.title,
                mood.label,
                member.caption,
                member.helperCount > 0 ? Self.helperAccessibilityLabel(count: member.helperCount) : nil,
                member.isUnhooked ? String(localized: "no hooks") : nil,
                member.collision,
            ]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
    }

    private func collisionLabel(_ text: String?) -> some View {
        HStack(spacing: 2 * panelScale) {
            Image(systemName: "link")
                .panelIcon(size: 9, weight: .semibold)
            if let text {
                Text(text)
                    .panelFont(size: 10, weight: .medium)
            }
        }
        .fixedSize()
    }

    static func helperCaptionSuffix(count: Int, bundle: Bundle = .main) -> String {
        String(localized: "+\(count)", bundle: bundle)
    }

    static func helperAccessibilityLabel(count: Int, bundle: Bundle = .main) -> String {
        String(localized: "\(count) helpers running", bundle: bundle)
    }

    static func sessionCaption(
        mood: PetMood,
        minutes: Double,
        helperCount: Int = 0,
        planFraction: String? = nil,
        bundle: Bundle = .main
    ) -> String {
        let label = mood == .working ? (planFraction ?? mood.label) : mood.label
        let base = minutes >= 1 ? "\(label) · \(Int(minutes))m" : label
        guard helperCount > 0 else { return base }
        return "\(base) · \(helperCaptionSuffix(count: helperCount, bundle: bundle))"
    }
}

#Preview {
    HStack(spacing: 20) {
        GlowPet(mood: .needsYou, size: 34)
        GlowPet(mood: .working)
        GlowPet(mood: .idle)
        GlowPet(mood: .asleep)
    }
    .padding(30)
    .background(NightPalette.ground)
}
