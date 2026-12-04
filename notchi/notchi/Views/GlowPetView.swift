import SwiftUI

/// NotchDeck's night palette: a black band continuing the hardware notch into a night field,
/// lime glow for live agents, and amber kept strictly for an agent that needs you.
enum NightPalette {
    static let ground = Color(red: 0.039, green: 0.051, blue: 0.102)      // #0a0d1a
    static let groundLift = Color(red: 0.078, green: 0.102, blue: 0.2)    // #141a33
    static let well = Color(red: 0.086, green: 0.110, blue: 0.212)        // #161c36
    static let glow = Color(red: 0.914, green: 0.969, blue: 0.631)        // #e9f7a1
    static let needsYou = Color(red: 1.0, green: 0.706, blue: 0.329)      // #ffb454
    static let slate = Color(red: 0.427, green: 0.455, blue: 0.6)         // #6d7499
    static let slateDeep = Color(red: 0.227, green: 0.259, blue: 0.4)     // #3a4266
    static let ink = Color(red: 0.902, green: 0.910, blue: 0.949)         // #e6e8f2

    /// The expanded panel: pure black under the notch, fading into the night field.
    static let panelBackground = LinearGradient(
        stops: [
            .init(color: .black, location: 0),
            .init(color: .black, location: 0.08),
            .init(color: groundLift, location: 0.2),
            .init(color: ground, location: 0.55),
            .init(color: Color(red: 0.02, green: 0.024, blue: 0.047), location: 1),
        ],
        startPoint: .top,
        endPoint: .bottom
    )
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

    var color: Color {
        switch self {
        case .needsYou: NightPalette.needsYou
        case .working: NightPalette.glow
        case .idle: NightPalette.slate
        case .asleep: NightPalette.slateDeep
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    var body: some View {
        if reduceMotion || isAnimationPaused || mood == .asleep {
            pet(at: 0)
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30)) { context in
                pet(at: context.date.timeIntervalSinceReferenceDate)
            }
        }
    }

    private func pet(at t: Double) -> some View {
        let wave = { (period: Double) in sin(t * 2 * .pi / period) }
        let glow: Double = switch mood {
        case .needsYou: 0.75 + 0.2 * wave(1.6)
        case .working: 0.55 + 0.3 * wave(2.4)
        case .idle: 0.18 + 0.06 * wave(5)
        case .asleep: 0.06
        }
        let bob: CGFloat = mood == .needsYou ? CGFloat(-2.5 * wave(1.2)) * size / 22 : 0
        // A quick blink every few seconds; asleep eyes stay shut.
        let blinking = mood != .asleep && t.truncatingRemainder(dividingBy: 4.3) < 0.12

        return ZStack {
            RoundedRectangle(cornerRadius: size * 0.46, style: .continuous)
                .fill(mood.color)
                .frame(width: size, height: size * 0.86)
                .shadow(color: mood.color.opacity(glow), radius: size * glowSpread, y: size * glowSpread * 0.3)
                .overlay(eyes(closed: blinking || mood == .idle || mood == .asleep))

            if mood == .needsYou {
                Group {
                    if needsYouCount > 1 {
                        Text("\(min(needsYouCount, 9))")
                            .font(.system(size: size * 0.4, weight: .black, design: .rounded))
                    } else {
                        Image(systemName: "exclamationmark")
                            .font(.system(size: size * 0.36, weight: .black, design: .rounded))
                    }
                }
                    .foregroundStyle(NightPalette.ground)
                    .frame(width: size * 0.52, height: size * 0.52)
                    .background(Circle().fill(NightPalette.needsYou))
                    .offset(x: size * 0.5, y: -size * 0.5)
            }
        }
        .offset(y: bob)
        .frame(width: size * 1.3, height: size * 1.2)
        .accessibilityElement()
        .accessibilityLabel(mood.label)
    }

    private func eyes(closed: Bool) -> some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<2, id: \.self) { _ in
                Capsule()
                    .fill(NightPalette.ground)
                    .frame(width: size * 0.13, height: closed ? max(1, size * 0.04) : size * 0.2)
            }
        }
        .offset(y: -size * 0.04)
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
    /// Found by process scan, so presence only: no activity, approvals or reply.
    var isUnhooked = false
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
            HStack(alignment: .center, spacing: 0) {
                pageButton(
                    symbol: "chevron.left",
                    label: String(localized: "Show earlier agents"),
                    isVisible: scrollState.canScrollLeft
                ) {
                    scrollByPage(direction: -1, proxy: proxy)
                }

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

                pageButton(
                    symbol: "chevron.right",
                    label: String(localized: "Show more agents"),
                    isVisible: scrollState.canScrollRight
                ) {
                    scrollByPage(direction: 1, proxy: proxy)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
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

    private func pageButton(
        symbol: String,
        label: String,
        isVisible: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
                .frame(width: 20 * panelScale, height: 24 * panelScale)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(isVisible ? 1 : 0)
        .disabled(!isVisible)
        .allowsHitTesting(isVisible)
        .zIndex(1)
        .accessibilityLabel(label)
        .accessibilityHidden(!isVisible)
    }

    private func scrollByPage(direction: Int, proxy: ScrollViewProxy) {
        guard !members.isEmpty else { return }
        let baseIndex = direction < 0 ? scrollState.firstWholeIndex : scrollState.firstVisibleIndex
        let clampedBase = max(0, min(members.count - 1, baseIndex))
        let targetIndex = max(0, min(members.count - 1, clampedBase + direction * scrollState.visibleCount))
        let anchor: UnitPoint = direction > 0 && targetIndex == members.count - 1 ? .trailing : .leading
        if reduceMotion {
            proxy.scrollTo(members[targetIndex].id, anchor: anchor)
        } else {
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo(members[targetIndex].id, anchor: anchor)
            }
        }
    }

    private func creature(_ member: FlockMember) -> some View {
        let mood = member.mood
        let isSelected = member.id == selectedId
        // Length is time: the shadow under a creature grows with how long its session has run.
        let minutes = member.startedAt.map { Date().timeIntervalSince($0) / 60 } ?? 0
        let shadowWidth = 8 + min(minutes / 120, 1) * 30

        return Button(action: { onSelect(member.id) }) {
            VStack(spacing: 3 * panelScale) {
                GlowPet(mood: mood, size: (mood == .needsYou ? 34 : 22) * panelScale)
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
                            .foregroundColor(mood == .needsYou ? NightPalette.needsYou : NightPalette.ink)
                    }
                    if let collision = member.collision {
                        HStack(spacing: 2 * panelScale) {
                            Image(systemName: "link")
                                .panelIcon(size: 9, weight: .semibold)
                            Text(collision)
                                .panelFont(size: 10, weight: .medium)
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
                        Text(Self.sessionCaption(mood: mood, minutes: minutes, helperCount: member.helperCount))
                            .panelFont(size: 10)
                            .foregroundColor(mood == .needsYou && !showsNames ? NightPalette.needsYou : TerminalColors.secondaryText)
                            .monospacedDigit()
                    }
                }
                .lineLimit(1)
                .padding(.horizontal, 6 * panelScale)
                .padding(.vertical, 2 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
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
        bundle: Bundle = .main
    ) -> String {
        let base = minutes >= 1 ? "\(mood.label) · \(Int(minutes))m" : mood.label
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
