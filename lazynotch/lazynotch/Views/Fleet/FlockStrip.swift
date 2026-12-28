import SwiftUI

/// Splits the time capsule into one segment per plan step, keeping its total width, which still means time.
enum PlanSegments {
    static let gap: CGFloat = 1
    static let minimumWidth: CGFloat = 2

    /// Each segment's width, or nil when the steps can't each get `minimumWidth` and the capsule stays whole.
    static func width(steps: Int, total: CGFloat) -> CGFloat? {
        guard steps > 1 else { return nil }
        let width = (total - gap * CGFloat(steps - 1)) / CGFloat(steps)
        return width >= minimumWidth ? width : nil
    }
}

/// The time capsule under a creature. With a plan, done steps are solid, later ones a 1pt line,
/// and the current one breathes on the working creature's glow wave.
private struct TimeCapsule: View {
    let color: Color
    let width: CGFloat
    let plan: PlanProgress?
    let breathes: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let plan, let segment = PlanSegments.width(steps: plan.total, total: width) {
            let currentStep = plan.current == nil ? nil : plan.completed
            TimelineView(.animation(minimumInterval: 1.0 / 20, paused: !breathes || currentStep == nil)) { context in
                let breath = breathes ? 0.75 + 0.25 * sin(context.date.timeIntervalSinceReferenceDate * 2 * .pi / 2.4) : 1
                HStack(spacing: PlanSegments.gap) {
                    ForEach(0..<plan.total, id: \.self) { step in
                        Capsule()
                            .fill(color)
                            .frame(width: segment, height: step < plan.completed || step == currentStep ? 2 : 1)
                            .opacity(step == currentStep ? breath : 1)
                    }
                }
            }
            .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: plan.completed)
        } else {
            Capsule()
                .fill(color)
                .frame(width: width, height: 2)
        }
    }
}

private struct FootAnchorKey: PreferenceKey {
    static let defaultValue: [String: Anchor<CGPoint>] = [:]

    static func reduce(value: inout [String: Anchor<CGPoint>], nextValue: () -> [String: Anchor<CGPoint>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// A Mist Ink thread sagging just under the ground between two creatures on the same file, the link glyph at its middle.
/// It draws in on select; Reduce Motion fades it in without the draw, Still shows it at once.
private struct TetherThread: View {
    let from: CGPoint
    let to: CGPoint

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @State private var drawn: CGFloat = 0
    @State private var shown = false

    var body: some View {
        // Starts below the time capsules so it can't read as their length, and sags into the gap above the names.
        let drop = 2 * panelScale
        let start = CGPoint(x: from.x, y: from.y + drop)
        let end = CGPoint(x: to.x, y: to.y + drop)
        let sag = 4 * panelScale
        let control = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2 + sag)
        let middle = CGPoint(x: control.x, y: control.y - sag / 2)
        ZStack {
            Path { path in
                path.move(to: start)
                path.addQuadCurve(to: end, control: control)
            }
            .trim(from: 0, to: drawn)
            .stroke(TerminalColors.secondaryText, style: StrokeStyle(lineWidth: 1, lineCap: .round))
            Image(systemName: "link")
                .panelIcon(size: 8, weight: .semibold)
                .foregroundColor(TerminalColors.red)
                .position(middle)
                .opacity(drawn)
        }
        .opacity(shown ? 1 : 0)
        .onAppear {
            let style = ThemeStore.shared.resolved.motion
            if let draw = Motion.select(style, reduceMotion: reduceMotion) {
                shown = true
                withAnimation(draw) { drawn = 1 }
            } else {
                drawn = 1
                withAnimation(style == .still ? nil : .easeInOut(duration: 0.25)) { shown = true }
            }
        }
    }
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
                            .fill(NightPalette.slate)
                            .frame(width: dot * panelScale, height: dot * panelScale)
                            .opacity(page == current ? 0 : 1)
                            .overlay {
                                if needsYou.indices.contains(page), needsYou[page] {
                                    Circle()
                                        .stroke(PetMood.needsYou.color, lineWidth: 1)
                                        .frame(width: (dot + 3) * panelScale, height: (dot + 3) * panelScale)
                                }
                            }
                            .frame(width: 24 * panelScale, height: 24 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    // The 24pt hit square overlaps its neighbours by 5pt each side so the dots keep their 14pt pitch.
                    .padding(.horizontal, -((24 - pitch) / 2) * panelScale)
                    .accessibilityLabel(String(localized: "Page \(page + 1) of \(count)"))
                    .accessibilityValue(needsYou.indices.contains(page) && needsYou[page] ? String(localized: "an agent needs you") : "")
                    .accessibilityAddTraits(page == current ? .isSelected : [])
                }
            }
            // Taller hit area without growing the row: the 24pt frame overhangs 8pt above and below.
            .padding(.vertical, -8 * panelScale)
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
    /// Shared with the empty state, so its sleeping creature can travel up into the first column.
    var jarNamespace: Namespace.ID? = nil
    /// The agents editing the collision banner's file: a thread joins them in place of their captions.
    var tether: [String] = []
    /// Bumped when the pointer enters the collision banner; tethered creatures hop once.
    var hop = 0
    /// One line of small creatures with their names, for a page whose height belongs to a conversation.
    var compact = false

    static let jarLandingId = "sleeping-jar"

    /// One name per agent per viewport: a lone session already titles the feed below.
    private var showsNames: Bool { members.count > 1 }

    @Environment(\.panelScale) private var panelScale
    @Environment(\.hatchNamespace) private var hatchNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var scrollState = ScrollState()
    /// The moods the strip last drew from. Until `onChange` catches up, a pending beat draws its first frame,
    /// so the update that changes the mood never shows the post-beat look.
    @State private var seen: [String: PetMood] = [:]
    /// Beats whose column-level hold is still running, by member id.
    @State private var beats: [String: CreatureBeat] = [:]
    @State private var beatTasks: [String: Task<Void, Never>] = [:]
    @State private var raking: Set<String> = []
    @State private var rakeTasks: [String: Task<Void, Never>] = [:]
    /// The creature a dragged screenshot would land on.
    @State private var screenDropId: String?

    private static let columnIdealWidth: CGFloat = 75
    private static let columnMaxWidth: CGFloat = 96
    private static let edgeFadeWidth: CGFloat = 14
    /// How far a creature's glow reaches past the viewport; the mask leaves this much room so an edge with nothing hidden doesn't cut it.
    static let glowBleed: CGFloat = 40

    /// The overflow row's horizontal mask over a frame `bleed` wider than the viewport on each side. A scrollable edge is
    /// cut at the viewport and faded over `fade`; an edge with nothing hidden is open, fading to clear across the bleed.
    static func maskStops(width: CGFloat, bleed: CGFloat, fade: CGFloat, canScrollLeft: Bool, canScrollRight: Bool) -> [Gradient.Stop] {
        let total = max(width + 2 * bleed, 1)
        let left = bleed / total, right = (bleed + width) / total
        return [
            .init(color: .clear, location: 0),
            .init(color: canScrollLeft ? .clear : .black, location: left),
            .init(color: .black, location: left + fade / total),
            .init(color: .black, location: right - fade / total),
            .init(color: canScrollRight ? .clear : .black, location: right),
            .init(color: .clear, location: 1),
        ]
    }

    private struct ScrollState: Equatable {
        var canScrollLeft = false
        var canScrollRight = true
        var visibleCount = 1
        var firstVisibleIndex = 0
        var firstWholeIndex = 0
    }

    var body: some View {
        // Captions count minutes from `Date()`, so the strip redraws once a minute to keep them true on a pinned panel.
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            if compact {
                compactRow
            } else {
                ViewThatFits(in: .horizontal) {
                    centredRow
                    overflowRow
                }
            }
        }
        .padding(.top, (6 + (compact ? 0 : Self.headroom(for: members))) * panelScale)
        .padding(.bottom, (compact ? 2 : 4) * panelScale)
        .onAppear { seen = moods }
        .onDisappear(perform: cancelMomentTasks)
        .onChange(of: moods) { old, new in moodsChanged(from: old, to: new) }
    }

    /// Points (unscaled) the strip adds above its 6pt margin so an upstream mascot's own "!" stays clear of the tab row.
    /// The raised needs-you creature is 34/22 larger and lifted 6pt; its art rises above its square by `MascotView.overhang`.
    static func headroom(for members: [FlockMember], settings: MascotSettings = .shared) -> CGFloat {
        var columnTop: CGFloat = 0
        var artTop: CGFloat = 0
        for member in members {
            let raised = member.mood == .needsYou
            let scale: CGFloat = raised ? 34.0 / 22 : 1
            let lift: CGFloat = raised ? 6 : 0
            columnTop = max(columnTop, lift + 22 * 1.2 * scale)
            guard case .mascot(let kind) = settings.choice(for: member.mascotSlot) else { continue }
            let over = MascotView.overhang(kind: kind, mood: member.mood, size: 22, emotion: member.emotion, compacting: member.compacting, accessory: settings.accessory)
            artTop = max(artTop, lift + (22 * 1.1 + over) * scale)
        }
        return max(0, ceil(artTop - columnTop - 6))
    }

    private var moods: [String: PetMood] {
        Dictionary(members.map { ($0.id, $0.mood) }, uniquingKeysWith: { first, _ in first })
    }

    private var playsMoments: Bool {
        !reduceMotion && !isAnimationPaused && ThemeStore.shared.resolved.motion != .still
    }

    /// The beat a member's column is holding for: a running one, or one the mood change just started.
    private func beat(for member: FlockMember) -> CreatureBeat? {
        guard playsMoments else { return nil }
        if let running = beats[member.id] { return running }
        let resolved = ThemeStore.shared.resolved
        return seen[member.id].flatMap { CreatureBeat(from: $0, to: member.mood, style: resolved.avatar, packId: resolved.packId) }
    }

    private func moodsChanged(from old: [String: PetMood], to new: [String: PetMood]) {
        defer { seen = new }
        guard playsMoments else { return }
        let resolved = ThemeStore.shared.resolved
        for (id, mood) in new {
            guard let was = old[id] else { continue }
            if let beat = CreatureBeat(from: was, to: mood, style: resolved.avatar, packId: resolved.packId) {
                hold(beat, for: id)
            }
            if FlockMoment.rakes(from: was, to: mood, moments: resolved.moments) {
                rakeTasks[id]?.cancel()
                raking.insert(id)
                rakeTasks[id] = Task {
                    try? await Task.sleep(for: .seconds(FlockMoment.rakeTotal + 0.1))
                    guard !Task.isCancelled else { return }
                    raking.remove(id)
                    rakeTasks[id] = nil
                }
            }
        }
    }

    /// Keeps the column on the beat's terms until it ends; the flip then hands over to the pop, the others just cut.
    private func hold(_ beat: CreatureBeat, for id: String) {
        beatTasks[id]?.cancel()
        beats[id] = beat
        beatTasks[id] = Task {
            try? await Task.sleep(for: .seconds(beat.duration))
            guard !Task.isCancelled else { return }
            let pop = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
            withAnimation(beat == .flip ? pop : nil) { beats[id] = nil }
            beatTasks[id] = nil
        }
    }

    private func cancelMomentTasks() {
        beatTasks.values.forEach { $0.cancel() }
        beatTasks.removeAll()
        rakeTasks.values.forEach { $0.cancel() }
        rakeTasks.removeAll()
    }

    /// Needs-you first, then the rest left to right.
    private func revealRank(_ member: FlockMember) -> Int {
        guard member.mood != .needsYou else { return 0 }
        return members.prefix { $0.id != member.id }.filter { $0.mood != .needsYou }.count + 1
    }

    private var compactRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 2 * panelScale) {
                    ForEach(members) { member in
                        chip(member).id(member.id)
                    }
                }
                // With the strip's own 12pt, the first creature lands on the shared content inset.
                .padding(.horizontal, 4 * panelScale)
            }
            .scrollIndicators(.never)
            // A badge or a mascot's bubble stands above its creature, and the mask below leaves it that room.
            .scrollClipDisabled()
            .onScrollGeometryChange(for: ScrollState.self) { geo in
                ScrollState(
                    canScrollLeft: geo.contentOffset.x > 5,
                    canScrollRight: geo.contentOffset.x + geo.containerSize.width < geo.contentSize.width - 5
                )
            } action: { _, new in
                if scrollState != new { scrollState = new }
            }
            .mask {
                GeometryReader { geo in
                    LinearGradient(
                        // With no bleed the outermost pair sits on the edge stops and would darken an open edge.
                        stops: Array(Self.maskStops(
                            width: geo.size.width, bleed: 0, fade: min(Self.edgeFadeWidth * panelScale, geo.size.width / 4),
                            canScrollLeft: scrollState.canScrollLeft, canScrollRight: scrollState.canScrollRight
                        ).dropFirst().dropLast()),
                        startPoint: .leading, endPoint: .trailing
                    )
                    .padding(.vertical, -10 * panelScale)
                }
            }
            .onAppear { if let selectedId { proxy.scrollTo(selectedId, anchor: .center) } }
            .onChange(of: selectedId) { _, id in
                guard let id else { return }
                withAnimation(playsMoments ? .easeInOut(duration: 0.25) : nil) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func chip(_ member: FlockMember) -> some View {
        let isSelected = member.id == selectedId
        let since = member.mood == .needsYou ? member.waitingSince : member.startedAt
        return Button(action: { onSelect(member.id) }) {
            HStack(spacing: 5 * panelScale) {
                GlowPet(
                    mood: member.mood, size: 14 * panelScale, label: member.title, labelNumber: monogramNumber(for: member),
                    waitingSince: member.waitingSince,
                    mascotSlot: member.mascotSlot, emotion: member.emotion, compacting: member.compacting
                )
                .modifier(MatchedLanding(id: members.count == 1 ? Self.jarLandingId : nil, namespace: jarNamespace))
                .overlay(alignment: .topTrailing) {
                    if let unseen = member.unseen {
                        UnseenMark(finish: unseen, color: unseen == .failed ? TerminalColors.red : NightPalette.slate)
                    }
                }
                if showsNames {
                    Text(member.title)
                        .panelFont(size: 11, weight: isSelected ? .heavy : .semibold)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundColor(nameColor(tint: member.mood, isSelected: isSelected, resolved: ThemeStore.shared.resolved))
                        .frame(maxWidth: Self.columnMaxWidth * panelScale)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .padding(.horizontal, 6 * panelScale)
            .frame(height: 24 * panelScale)
            .background(
                RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
                    .fill((isSelected && showsNames) || screenDropId == member.id ? NightPalette.well : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .modifier(ScreenDropTarget(member: member, targetId: $screenDropId))
        .accessibilityLabel(Self.creatureAccessibilityLabel(
            member: member, mood: member.mood, captionMinutes: since.map { Date().timeIntervalSince($0) / 60 } ?? 0
        ))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var centredRow: some View {
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(members) { member in
                // Only a lone creature lands the jar: the first column changes whenever needs-you reorders the flock.
                creature(member, landsJar: members.count == 1)
            }
        }
        .overlayPreferenceValue(FootAnchorKey.self, tetherThreads)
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
                    // In the scroll content, so a thread to another page runs into the edge fade.
                    .overlayPreferenceValue(FootAnchorKey.self, tetherThreads)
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
                // Fade only edges that have hidden content. An edge with none lets the glow bleed past the viewport and fade out there.
                .padding(.vertical, Self.glowBleed * panelScale)
                .mask {
                    GeometryReader { geo in
                        let bleed = Self.glowBleed * panelScale
                        let fade = min(Self.edgeFadeWidth * panelScale, geo.size.width / 4)
                        LinearGradient(
                            stops: Self.maskStops(
                                width: geo.size.width, bleed: bleed, fade: fade,
                                canScrollLeft: scrollState.canScrollLeft, canScrollRight: scrollState.canScrollRight
                            ),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width + 2 * bleed)
                        .offset(x: -bleed)
                    }
                }
                .padding(.vertical, -Self.glowBleed * panelScale)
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
                withAnimation(playsMoments ? .easeInOut(duration: 0.25) : nil) {
                    proxy.scrollTo(newFirstId, anchor: .leading)
                }
            }
            .onChange(of: selectedId) { _, newSelectedId in
                // Arrow keys can select a creature on a hidden page.
                guard let newSelectedId, members.contains(where: { $0.id == newSelectedId }) else { return }
                withAnimation(playsMoments ? .easeInOut(duration: 0.25) : nil) {
                    proxy.scrollTo(newSelectedId, anchor: nil)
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
                        // The last page is pulled back over the one before it; agents already on screen don't count.
                        let onScreen = index >= starts[current] && index < starts[current] + scrollState.visibleCount
                        return !onScreen && index >= starts[page] && index < starts[page] + scrollState.visibleCount
                            && members[index].mood == .needsYou
                    }
                }
            ) { page in
                let isLast = page == starts.count - 1
                let target = members[isLast ? members.count - 1 : starts[page]].id
                let anchor: UnitPoint = isLast ? .trailing : .leading
                withAnimation(playsMoments ? .easeInOut(duration: 0.25) : nil) {
                    proxy.scrollTo(target, anchor: anchor)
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

    /// Three or more agents on one file chain left to right, one thread per neighbouring pair.
    private func tetherThreads(_ feet: [String: Anchor<CGPoint>]) -> some View {
        GeometryReader { proxy in
            let points = members.compactMap { member in feet[member.id].map { (member.id, proxy[$0]) } }
            ForEach(Array(zip(points, points.dropFirst())), id: \.0.0) { from, to in
                TetherThread(from: from.1, to: to.1)
                    .id("\(from.0)|\(to.0)")
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func monogramNumber(for member: FlockMember) -> Int? {
        members.firstIndex { $0.id == member.id }.flatMap { MonogramLabel.numbers(for: members.map(\.title))[$0] }
    }

    private func creature(_ member: FlockMember, landsJar: Bool = false) -> some View {
        let mood = member.mood
        let isSelected = member.id == selectedId
        // Length is time: the shadow under a creature grows with how long its session has run.
        let minutes = member.startedAt.map { Date().timeIntervalSince($0) / 60 } ?? 0
        let shadowWidth = 8 + min(minutes / 120, 1) * 30
        // A needs-you caption counts the wait, not the session's age.
        let captionMinutes = mood == .needsYou ? member.waitingSince.map { Date().timeIntervalSince($0) / 60 } ?? 0 : minutes
        let resolved = ThemeStore.shared.resolved
        let held = beat(for: member)
        // Relit holds the name, caption and capsule in amber until the creature cuts to lime; the flip's pop waits for it to land.
        let tint: PetMood = held == .relit ? .needsYou : mood
        let raised = mood == .needsYou && held != .flip
        let petScale: CGFloat = raised ? 34.0 / 22 : 1
        let risesFromBaseline = resolved.avatar == .sunDisc
        let sunrising = held == .sunrise
        let isTethered = tether.contains(member.id)
        let hops = isTethered && playsMoments

        return Button(action: { onSelect(member.id) }) {
            VStack(spacing: 3 * panelScale) {
                // Drawn at the resting size and scaled, so ring, eyes and badge text grow with the pop;
                // an animated `size` would step the font and stroke values.
                GlowPet(
                    mood: mood, size: 22 * panelScale, label: member.title, labelNumber: monogramNumber(for: member),
                    risesFromBaseline: risesFromBaseline, revealRank: revealRank(member),
                    waitingSince: member.waitingSince,
                    mascotSlot: member.mascotSlot, emotion: member.emotion, compacting: member.compacting
                )
                    .scaleEffect(petScale, anchor: .bottom)
                    .overlay(alignment: .topTrailing) {
                        if let unseen = member.unseen {
                            UnseenMark(finish: unseen, color: unseen == .failed ? TerminalColors.red : NightPalette.slate)
                                .padding(.top, 2 * panelScale)
                        }
                    }
                    // The sunrise replaces the pop's scale: the disc is already full size behind the baseline.
                    .transaction { if sunrising { $0.animation = nil } }
                    .frame(width: 22 * 1.3 * panelScale * petScale, height: 22 * 1.2 * panelScale * petScale, alignment: .bottom)
                    .modifier(MatchedLanding(id: landsJar ? Self.jarLandingId : nil, namespace: jarNamespace))
                    .modifier(MatchedLanding(
                        id: ExtensionID.dispatch.isOn() && DispatchStore.shared.flightActive && DispatchStore.shared.hatchedSession?.id == member.id ? DispatchStore.hatchLandingId : nil,
                        namespace: hatchNamespace
                    ))
                    .padding(.bottom, (raised ? 6 : 0) * panelScale)
                    // Everything below the baseline is hidden until the sun has cleared it.
                    .mask {
                        if risesFromBaseline {
                            Rectangle().padding(EdgeInsets(
                                top: -60 * panelScale, leading: -60 * panelScale,
                                bottom: sunrising ? -3 * panelScale : -60 * panelScale, trailing: -60 * panelScale
                            ))
                        } else {
                            Rectangle().padding(-60 * panelScale)
                        }
                    }
                    .keyframeAnimator(initialValue: CGFloat(0), trigger: hop) { pet, lift in
                        pet.offset(y: hops ? lift : 0)
                    } keyframes: { _ in
                        CubicKeyframe(-4 * panelScale, duration: 0.12)
                        SpringKeyframe(0, duration: 0.28, spring: .snappy)
                    }
                // The shared ground line under every creature's feet, with its time shadow on it.
                ZStack {
                    Rectangle()
                        .fill(NightPalette.slateDeep.opacity(0.5))
                        .frame(height: 1)
                    // Resting and asleep tones are dim, so they run full to hold 3:1 against the ground.
                    TimeCapsule(
                        color: (tint == .asleep ? PetMood.idle : tint).inkColor.opacity(tint == .idle || tint == .asleep ? 1 : 0.75),
                        width: shadowWidth * panelScale,
                        plan: member.plan,
                        breathes: playsMoments && mood == .working
                    )
                }
                .overlay {
                    if resolved.moments.contains(.liftShadow) {
                        // A soft ink ellipse that stays on the baseline while the orb lifts, wider and fainter at rest.
                        Circle()
                            .fill(RadialGradient(
                                colors: [NightPalette.ink, NightPalette.ink.opacity(0)],
                                center: .center, startRadius: 0, endRadius: 10 * panelScale
                            ))
                            .frame(width: 20 * panelScale, height: 20 * panelScale)
                            .scaleEffect(x: mood == .needsYou ? 1.6 : 1, y: 0.2)
                            .opacity(mood == .needsYou ? 0.14 : 0)
                    }
                }
                .anchorPreference(key: FootAnchorKey.self, value: .center) { isTethered ? [member.id: $0] : [:] }
                .overlay {
                    if raking.contains(member.id) {
                        RakedArcs(color: PetMood.needsYou.color)
                            // The column's width bounds the arcs so they never cross a neighbour's caption.
                            .mask { Rectangle().padding(.vertical, -40 * panelScale) }
                    }
                }
                VStack(spacing: 0) {
                    if showsNames {
                        Text(member.title)
                            // The selected name is also heavier: the well behind it is only 1.1:1 against the panel.
                            .panelFont(size: 11, weight: isSelected && selectedId != nil && members.count > 1 ? .heavy : .semibold)
                            .truncationMode(.middle)
                            .foregroundColor(nameColor(tint: tint, isSelected: isSelected, resolved: resolved))
                    }
                    if let collision = member.collision, !isTethered {
                        // Wide type can't fit "same file": fall back to "file", then to the link icon alone.
                        ViewThatFits(in: .horizontal) {
                            collisionLabel(collision)
                            collisionLabel(member.collisionShort)
                            collisionLabel(nil)
                        }
                        .frame(height: captionHeight)
                        .foregroundColor(TerminalColors.secondaryText)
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
                        .frame(height: captionHeight)
                        .foregroundColor(TerminalColors.secondaryText)
                    } else {
                        // Only the status word is a kicker; "· 12m" stays lowercase so it can't read as millions.
                        let narrow = showsNames && mood == .needsYou
                        let caption = Self.sessionCaption(mood: mood, minutes: captionMinutes, helperCount: member.helperCount, planFraction: member.planFraction, narrow: narrow)
                        Text(caption)
                            .panelFont(size: 10)
                            .monospacedDigit()
                            .foregroundColor(tint == .needsYou && !showsNames ? resolved.palette.needsYouInk : TerminalColors.secondaryText)
                        .frame(height: captionHeight)
                    }
                }
                .lineLimit(1)
                .padding(.horizontal, 6 * panelScale)
                .padding(.vertical, 2 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
                        .fill(isSelected || screenDropId == member.id ? NightPalette.well : .clear)
                )
            }
            .frame(
                idealWidth: Self.columnIdealWidth * panelScale,
                maxWidth: Self.columnMaxWidth * panelScale
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .modifier(ScreenDropTarget(member: member, targetId: $screenDropId))
        .accessibilityLabel(Self.creatureAccessibilityLabel(member: member, mood: mood, captionMinutes: captionMinutes))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// With a selection, unselected names step back to Mist Ink so the selected one reads; amber stays for needs-you.
    private func nameColor(tint: PetMood, isSelected: Bool, resolved: ResolvedTheme) -> Color {
        if tint == .needsYou { return resolved.palette.needsYouInk }
        return selectedId != nil && !isSelected ? TerminalColors.secondaryText : NightPalette.ink
    }

    /// One caption height for every column, so the link glyph cannot step the shared baseline.
    private var captionHeight: CGFloat { 13 * panelScale }

    private func collisionLabel(_ text: String?) -> some View {
        HStack(spacing: 2 * panelScale) {
            Image(systemName: "link")
                .panelIcon(size: 9, weight: .semibold)
                .foregroundColor(TerminalColors.red)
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

    static func creatureAccessibilityLabel(
        member: FlockMember,
        mood: PetMood,
        captionMinutes: Double,
        bundle: Bundle = .main
    ) -> String {
        let duration: String? = if member.caption == nil, captionMinutes >= 1 {
            Duration.seconds(Int(captionMinutes) * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .wide, maximumUnitCount: 1))
        } else {
            nil
        }
        return [
            member.title,
            mood.label,
            member.caption ?? duration,
            member.unseen.map(UnseenMark.accessibilityLabel),
            member.helperCount > 0 ? helperAccessibilityLabel(count: member.helperCount, bundle: bundle) : nil,
            member.isUnhooked ? String(localized: "no hooks", bundle: bundle) : nil,
            member.plan.map { String(localized: "step \(min($0.completed + 1, $0.total)) of \($0.total)", bundle: bundle) },
            member.collision,
        ]
            .compactMap { $0 }
            .joined(separator: ", ")
    }

    private static let captionDuration = Duration.UnitsFormatStyle.units(allowed: [.days, .hours, .minutes], width: .narrow, maximumUnitCount: 1)

    static func sessionCaption(
        mood: PetMood,
        minutes: Double,
        helperCount: Int = 0,
        planFraction: String? = nil,
        narrow: Bool = false,
        bundle: Bundle = .main
    ) -> String {
        // Narrow needs-you columns have no room for the status word: only the wait.
        if narrow, mood == .needsYou {
            return minutes >= 1 ? Duration.seconds(Int(minutes) * 60).formatted(Self.captionDuration) : String(localized: "now", bundle: bundle)
        }
        let label = mood == .working ? (planFraction ?? mood.label) : mood.label
        let base = minutes >= 1 ? "\(label) · \(Duration.seconds(Int(minutes) * 60).formatted(Self.captionDuration))" : label
        guard helperCount > 0 else { return base }
        return "\(base) · \(helperCaptionSuffix(count: helperCount, bundle: bundle))"
    }
}
