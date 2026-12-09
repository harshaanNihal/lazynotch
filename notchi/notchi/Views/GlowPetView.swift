import SwiftUI

/// NotchDeck's night palette: a black band continuing the hardware notch into a night field,
/// lime glow for live agents, and amber kept strictly for an agent that needs you.
enum NightPalette {
    static var ground: Color { ThemeStore.shared.resolved.palette.ground }
    static var well: Color { ThemeStore.shared.resolved.palette.well }
    static var glow: Color { ThemeStore.shared.resolved.palette.aliveFill }
    static var glowInk: Color { ThemeStore.shared.resolved.palette.aliveInk }
    static var needsYou: Color { ThemeStore.shared.resolved.palette.needsYouFill }
    static var slate: Color { ThemeStore.shared.resolved.palette.inkDim }
    static var slateDeep: Color { ThemeStore.shared.resolved.palette.slateDeep }
    static var ink: Color { ThemeStore.shared.resolved.palette.inkPrimary }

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
    /// The flock strip masks the creature at its baseline, so a needs-you sun disc can rise from behind it.
    var risesFromBaseline = false
    /// Night's glow reveal order for a creature that does not need you: 1 is the first column after needs-you.
    var revealRank = 1
    /// When this agent began waiting; a needs-you badge shows a 1pt arc that closes over its first five minutes.
    var waitingSince: Date? = nil
    /// The agent this creature stands for. With it, an enabled mascot is drawn in place of the theme avatar.
    var mascotSlot: MascotSlot? = nil
    var emotion: MascotEmotion.Kind = .neutral
    var compacting = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.glowReveal) private var glowReveal
    /// Bumped on each mood change that plays a beat; the keyframes restart from it.
    @State private var beat = 0
    /// The mood the last beat left, so the split-flap can draw the old face.
    @State private var beatFrom: PetMood = .working
    /// The mood `onChange` last saw. Until it catches up, a pending beat draws its first frame,
    /// so the update that changes the mood never shows the post-beat look.
    @State private var seenMood: PetMood?

    /// Gallery previews carry a pack and no mascot slot, so they keep the theme avatar.
    private var mascot: MascotKind? { pack == nil ? MascotSettings.shared.kind(for: mascotSlot) : nil }

    /// An avatar style picked for this agent's slot; it draws in the live palette.
    private var slotAvatar: AvatarStyle? { pack == nil ? MascotSettings.shared.avatar(for: mascotSlot) : nil }

    /// True when something on the creature actually moves; otherwise a 30fps timeline would redraw an identical frame.
    static func animates(
        mood: PetMood, style: AvatarStyle, glow: GlowStyle, motion: MotionStyle,
        packId: String = "", size: CGFloat = 22
    ) -> Bool {
        guard motion != .still, mood != .asleep else { return false }
        let hasLiveEyes = (style == .glow || style == .orb) && mood == .working
        return glow != .off || hasLiveEyes || mood == .needsYou
            || CreatureDrift(style: style, mood: mood, packId: packId, size: size) != nil
    }

    /// A resting creature's glow drifts over seconds, so it needs far fewer frames than a working or waiting one.
    static func defaultInterval(for mood: PetMood) -> Double {
        switch mood {
        case .idle: 1.0 / 8
        case .working: 1.0 / 20
        case .needsYou, .asleep: 1.0 / 30
        }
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
        let style = pack?.avatar ?? slotAvatar ?? resolved.avatar
        let motion = pack?.motion ?? resolved.motion
        let packId = pack?.id ?? resolved.packId
        let moves = Self.animates(
            mood: mood, style: style, glow: pack?.glow ?? resolved.glow, motion: motion,
            packId: packId, size: size
        )
        let still = reduceMotion || isAnimationPaused || !moves
        let interval = CreatureDrift(style: style, mood: mood, packId: packId, size: size)?.frameInterval ?? Self.defaultInterval(for: mood)
        let pending = seenMood.flatMap { beat(from: $0, to: mood, style: style, packId: packId) } != nil && beatsPlay(motion: motion)
        // The needs-you badge waits for the flip or the sunrise to land.
        let badgeWait = style == .sunDisc ? CreatureSignature.riseDuration : CreatureSignature.flipDuration

        // One timeline, paused rather than swapped out when still, so the morphing dot and the flip keep their identity across moods.
        KeyframeAnimator(initialValue: CreatureBeatFrame(), trigger: beat) { frame in
            TimelineView(.animation(minimumInterval: interval, paused: still)) { context in
                pet(
                    at: still ? 0 : context.date.timeIntervalSinceReferenceDate,
                    still: still,
                    beat: pending ? .start : frame,
                    from: pending ? seenMood ?? beatFrom : beatFrom
                )
            }
        } keyframes: { _ in
            KeyframeTrack(\.flare) {
                LinearKeyframe(0, duration: 0.1)
                LinearKeyframe(1, duration: 0.075, timingCurve: .easeOut)
                LinearKeyframe(0, duration: 0.175, timingCurve: .easeIn)
            }
            KeyframeTrack(\.amber) {
                MoveKeyframe(1)
                LinearKeyframe(1, duration: CreatureSignature.relitHold)
                MoveKeyframe(0)
            }
            KeyframeTrack(\.flip) {
                MoveKeyframe(0)
                LinearKeyframe(1, duration: CreatureSignature.flipDuration)
            }
            KeyframeTrack(\.badge) {
                MoveKeyframe(0)
                LinearKeyframe(0, duration: badgeWait)
                LinearKeyframe(1, duration: 0.2, timingCurve: .easeOut)
            }
            KeyframeTrack(\.rise) {
                MoveKeyframe(0)
                LinearKeyframe(1, duration: CreatureSignature.riseDuration, timingCurve: CreatureSignature.riseCurve)
            }
        }
        .onAppear { seenMood = mood }
        .onChange(of: mood) { old, new in
            seenMood = new
            guard beatsPlay(motion: motion), beat(from: old, to: new, style: style, packId: packId) != nil else { return }
            beatFrom = old
            beat += 1
        }
    }

    /// The sunrise needs the strip's baseline mask; anywhere else the sun disc keeps the plain pop.
    private func beat(from old: PetMood, to new: PetMood, style: AvatarStyle, packId: String) -> CreatureBeat? {
        CreatureBeat(from: old, to: new, style: style, packId: packId).flatMap { $0 == .sunrise && !risesFromBaseline ? nil : $0 }
    }

    private func beatsPlay(motion: MotionStyle) -> Bool {
        !reduceMotion && !isAnimationPaused && motion != .still
    }

    private func pet(at t: Double, still: Bool, beat: CreatureBeatFrame, from oldMood: PetMood) -> some View {
        let resolved = ThemeStore.shared.resolved
        let palette = pack?.palette ?? resolved.palette
        let style = pack?.avatar ?? slotAvatar ?? resolved.avatar
        let typography = pack?.typography ?? resolved.typography
        let accentForeground = onBand ? palette.bandOnAccent : palette.onAccent
        let badgeColor = onBand ? palette.bandNeedsYou : palette.needsYouFill
        let ringColor = onBand ? nil : palette.avatarRing
        let surface = onBand ? palette.bandBlack : palette.ground
        let motion = pack?.motion ?? resolved.motion
        let calm = reduceMotion || isAnimationPaused

        let bobMotion = Self.bob(for: motion)
        let bob: CGFloat = mood == .needsYou && mascot?.upstreamFamily == nil ? CGFloat(-bobMotion.amplitude * sin(t * 2 * .pi / bobMotion.period)) * size / 22 : 0
        // Relit: the answered creature keeps its needs-you colour until the drop's midpoint, then cuts to lime.
        let shown: PetMood = style == .glow && mood == .working && beat.amber > 0.5 ? .needsYou : mood
        let flipping = style == .monogram && mood == .needsYou && beat.flip < 1 && mascot == nil
        let flare = style == .glow ? beat.flare : 0
        let rise = risesFromBaseline && style == .sunDisc && mood == .needsYou ? beat.rise : 1
        // The dot clicks its badge out; every other style keeps the plain fade.
        let click: Animation? = Motion.select(motion, reduceMotion: calm) == nil ? nil : .timingCurve(0.2, 0.9, 0.3, 1, duration: 0.12)
        let badgeTransition: AnyTransition = style == .dot
            ? .asymmetric(insertion: click.map { AnyTransition.scale(scale: 0.3).animation($0) } ?? .identity, removal: .opacity)
            : .opacity

        return ZStack {
            Group {
                if flipping {
                    SplitFlap(
                        progress: beat.flip,
                        seam: surface,
                        newFace: face(mood, at: t, still: still, flare: 0),
                        oldFace: face(oldMood, at: t, still: still, flare: 0)
                    )
                } else if let mascot {
                    mascotFace(mascot, at: t)
                } else {
                    face(shown, at: t, still: still, flare: flare, rise: rise)
                        .offset(y: (1 - rise) * size * 1.45)
                }
            }
            // The flip and the dot cut colour at frame 0; they must not inherit the strip's pop spring.
            .transaction { if style == .monogram || style == .dot { $0.animation = nil } }

            // The offset sits outside the transition, so the dot's badge scales about its own centre.
            ZStack {
            // The upstream sheets draw their own amber "!"; the badge stays only to carry a count.
            if mood == .needsYou && (mascot?.upstreamFamily == nil || needsYouCount > 1) {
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
                    .overlay {
                        if let waitingSince {
                            BlockedArc(since: waitingSince, color: badgeColor)
                                .padding(-(size * 0.1 + 1))
                        }
                    }
                    .opacity(style == .monogram || style == .sunDisc ? beat.badge : 1)
                    .transition(badgeTransition)
            }
            }
            .offset(x: size * 0.5, y: -size * 0.5)
        }
        .offset(y: bob)
        .frame(width: size * 1.3, height: size * 1.2)
        .accessibilityElement()
        .accessibilityLabel(mood.label)
    }

    /// The creature's body in one mood, without the badge or bob.
    private func face(_ mood: PetMood, at t: Double, still: Bool, flare: Double, rise: Double = 1) -> some View {
        let resolved = ThemeStore.shared.resolved
        let palette = pack?.palette ?? resolved.palette
        let style = pack?.avatar ?? slotAvatar ?? resolved.avatar
        let glowStyle = pack?.glow ?? resolved.glow
        let corners = pack?.corners ?? resolved.corners
        let motion = pack?.motion ?? resolved.motion
        let packId = pack?.id ?? resolved.packId
        let calm = reduceMotion || isAnimationPaused
        let settledColor = onBand ? mood.bandColor(in: palette) : mood.color(in: palette)
        // The rising sun turns from the working gold to its needs-you colour as it clears the horizon.
        let bodyColor = rise < 1 ? PetMood.working.color(in: palette).mix(with: settledColor, by: rise) : settledColor
        let accentForeground = onBand ? palette.bandOnAccent : palette.onAccent
        let ringColor = onBand ? nil : palette.avatarRing
        // The asleep body is a deep slate that cannot reach 3:1 alone, so a dusk-slate ring carries its shape.
        let asleepRing: Color? = mood == .asleep ? (onBand ? palette.bandSlate : palette.inkDim) : nil
        let typography = pack?.typography ?? resolved.typography
        let drift = still ? nil : CreatureDrift(style: style, mood: mood, packId: packId, size: size)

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
        let glow = strength * baseGlow * CreatureSignature.revealStrength(progress: glowReveal, rank: mood == .needsYou ? 0 : revealRank)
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
        // The dot is drawn at its resting size and swells by scale, so the morph can spring it.
        let bodyFrame: CGSize = switch style {
        case .glow: CGSize(width: size, height: size * (asleepGlow ? 0.7 : 0.86))
        case .monogram: CGSize(width: size * monogramScale, height: size * 0.86 * monogramScale)
        case .orb: CGSize(width: size * 0.9 * orbScale, height: size * 0.9 * orbScale)
        case .dot: CGSize(width: size * 0.62, height: size * 0.62)
        case .sunDisc: CGSize(width: size * 0.9 * discScale, height: size * 0.9 * discScale)
        }
        let hollow = mood == .idle && (style == .dot || style == .sunDisc || style == .monogram)
            || mood == .asleep && style == .monogram
        let dim = mood == .asleep && (style == .dot || style == .sunDisc) ? 0.55 : 1.0
        let ringWidth = style == .monogram ? 1.5 : max(1.5, size * 0.09)
        let dotHole: CGFloat = hollow ? max(0, 1 - ringWidth / (size * 0.31)) : 0
        let bands = CreatureSignature.compressed(drift == .horizon ? CreatureSignature.horizonBands(at: t) : SunBand.resting, rise: rise)
        let scan = drift == .scanLine ? CreatureSignature.scanLine(at: t) : nil

        // A resting orb is a flat pebble: no specular highlight.
        let fill: AnyShapeStyle = style == .orb && mood != .idle
            ? AnyShapeStyle(RadialGradient(
                colors: [bodyColor.mix(with: .white, by: 0.35), bodyColor, bodyColor.mix(with: .black, by: 0.25)],
                center: drift == .leafLight ? CreatureSignature.leafLight(at: t) : UnitPoint(x: 0.35, y: 0.3),
                startRadius: 0,
                endRadius: size * 0.65
            ))
            : AnyShapeStyle(bodyColor)

        return Group {
            if style == .dot {
                MorphingDot(color: bodyColor, hole: dotHole, motion: motion, reduceMotion: calm)
            } else if hollow {
                bodyShape.stroke(mood == .asleep ? asleepRing ?? bodyColor : bodyColor, lineWidth: ringWidth).padding(ringWidth / 2)
            } else {
                bodyShape.fill(fill)
            }
        }
            .frame(width: bodyFrame.width, height: bodyFrame.height)
            .mask { if style == .sunDisc && !hollow { sunBands(bands) } else { Color.black } }
            .opacity(dim)
            .shadow(color: bodyColor.opacity(glow * dim), radius: size * glowSpread, y: size * glowSpread * 0.3)
            .background {
                // Relit's flare: one wider glow layer at a fixed blur whose opacity keyframes, never an animated radius.
                if flare > 0 {
                    bodyShape.fill(bodyColor)
                        .frame(width: bodyFrame.width, height: bodyFrame.height)
                        .blur(radius: size * glowSpread / 2)
                        .scaleEffect(1.3)
                        .offset(y: size * glowSpread * 0.3)
                        .opacity(0.8 * flare * strength)
                }
            }
            .overlay {
                if let ring = ringColor ?? asleepRing, !hollow {
                    bodyShape.stroke(ring, lineWidth: 1)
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
                            .foregroundStyle(solid ? accentForeground : palette.inkDimText)
                    }
                case .dot, .sunDisc:
                    EmptyView()
                }
            }
            .overlay(alignment: .top) {
                // Lab's scan line: a lighter hairline of the alive colour, clipped to the tile.
                if let scan {
                    Rectangle()
                        .fill(bodyColor.mix(with: .white, by: 0.45))
                        .frame(height: 1)
                        .opacity(scan.opacity)
                        .offset(y: scan.y * bodyFrame.height - 0.5)
                        .frame(width: bodyFrame.width, height: bodyFrame.height, alignment: .top)
                        .clipShape(bodyShape)
                }
            }
            // The dot's colour and glow cut at frame 0; only its size springs, on `pop`.
            .transaction { if style == .dot { $0.animation = nil } }
            .scaleEffect(style == .dot ? discScale : 1)
            .animation(style == .dot ? Motion.pop(motion, reduceMotion: calm) : nil, value: style == .dot ? discScale : 1)
            // Anchored at the bottom: the flatter asleep body sinks to the same baseline.
            .offset(y: asleepGlow ? size * 0.08 : 0)
    }

    /// A mascot stands where the avatar would, with the same mood glow behind it.
    private func mascotFace(_ kind: MascotKind, at t: Double) -> some View {
        let resolved = ThemeStore.shared.resolved
        let palette = pack?.palette ?? resolved.palette
        let color = onBand ? mood.bandColor(in: palette) : mood.color(in: palette)
        let strength: Double = switch resolved.glow {
        case .off: 0
        case .soft: 1
        case .bright: 1.4
        }
        let wave = { (period: Double) in sin(t * 2 * .pi / period) }
        let baseGlow: Double = switch mood {
        case .needsYou: 0.75 + 0.2 * wave(1.6)
        case .working: 0.55 + 0.3 * wave(2.4)
        case .idle: 0.18 + 0.06 * wave(5)
        case .asleep: 0.06
        }
        let glow = strength * baseGlow * CreatureSignature.revealStrength(progress: glowReveal, rank: mood == .needsYou ? 0 : revealRank)
        return MascotView(
            kind: kind, mood: mood, size: size, emotion: emotion, compacting: compacting,
            color: color, eye: onBand ? palette.bandOnAccent : palette.onAccent
        )
        .shadow(color: color.opacity(glow), radius: size * glowSpread, y: size * glowSpread * 0.3)
    }

    /// Three cuts across the lower half of the disc: a rising-sun silhouette.
    private func sunBands(_ bands: [SunBand]) -> some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack(alignment: .top) {
                Rectangle().fill(.black)
                ForEach(bands.indices, id: \.self) { i in
                    Rectangle()
                        .frame(height: max(1, h * bands[i].height))
                        .offset(y: h * bands[i].top)
                        .opacity(bands[i].opacity)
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
    /// When a needs-you session began waiting; nil for agents seen only through Herdr or a process scan.
    var waitingSince: Date? = nil
    var mascotSlot: MascotSlot? = nil
    var emotion: MascotEmotion.Kind = .neutral
    var compacting = false
    var caption: String? = nil
    var collision: String? = nil
    /// The collision caption for a column too narrow for `collision`.
    var collisionShort: String? = nil
    var helperCount: Int = 0
    var planFraction: String? = nil
    /// The agent's todo list, which splits its time capsule into steps.
    var plan: PlanProgress? = nil
    /// Found by process scan, so presence only: no activity, approvals or reply.
    var isUnhooked = false
}

/// A 1pt arc that closes around a needs-you badge over the first five minutes of waiting, in 10s steps, then stays full.
/// The steps are the same with Reduce Motion: nothing eases.
struct BlockedArc: View {
    let since: Date
    let color: Color

    static let span: TimeInterval = 300
    static let step: TimeInterval = 10

    /// How much of the circle is drawn after `waited` seconds.
    static func fraction(waited: TimeInterval) -> Double {
        min(1, (max(0, waited) / step).rounded(.down) * step / span)
    }

    var body: some View {
        if Date().timeIntervalSince(since) >= Self.span {
            arc(1)
        } else {
            TimelineView(.periodic(from: since, by: Self.step)) { context in
                arc(Self.fraction(waited: context.date.timeIntervalSince(since)))
            }
        }
    }

    private func arc(_ fraction: Double) -> some View {
        Circle()
            .trim(from: 0, to: fraction)
            .stroke(color, style: StrokeStyle(lineWidth: 1, lineCap: .round))
            .rotationEffect(.degrees(-90))
            .accessibilityHidden(true)
    }
}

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
                            .frame(width: pitch * panelScale, height: 20 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(String(localized: "Page \(page + 1) of \(count)"))
                    .accessibilityValue(needsYou.indices.contains(page) && needsYou[page] ? String(localized: "an agent needs you") : "")
                    .accessibilityAddTraits(page == current ? .isSelected : [])
                }
            }
            // Taller hit area without growing the row: the 20pt frame overhangs 6pt above and below.
            .padding(.vertical, -6 * panelScale)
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
    @State private var raking: Set<String> = []
    /// The creature a dragged screenshot would land on.
    @State private var screenDropId: String?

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
        // Captions count minutes from `Date()`, so the strip redraws once a minute to keep them true on a pinned panel.
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            ViewThatFits(in: .horizontal) {
                centredRow
                overflowRow
            }
        }
        .padding(.top, 6 * panelScale)
        .padding(.bottom, 4 * panelScale)
        .onAppear { seen = moods }
        .onChange(of: moods) { old, new in moodsChanged(from: old, to: new) }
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
            if FlockMoment.rakes(from: was, to: mood, packId: resolved.packId) {
                raking.insert(id)
                Task {
                    try? await Task.sleep(for: .seconds(FlockMoment.rakeTotal + 0.1))
                    raking.remove(id)
                }
            }
        }
    }

    /// Keeps the column on the beat's terms until it ends; the flip then hands over to the pop, the others just cut.
    private func hold(_ beat: CreatureBeat, for id: String) {
        beats[id] = beat
        Task {
            try? await Task.sleep(for: .seconds(beat.duration))
            let pop = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
            withAnimation(beat == .flip ? pop : nil) { beats[id] = nil }
        }
    }

    /// Needs-you first, then the rest left to right.
    private func revealRank(_ member: FlockMember) -> Int {
        guard member.mood != .needsYou else { return 0 }
        return members.prefix { $0.id != member.id }.filter { $0.mood != .needsYou }.count + 1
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
                        index >= starts[page] && index < starts[page] + scrollState.visibleCount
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
        let risesFromBaseline = resolved.packId == "neo-mirai"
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
                    // The sunrise replaces the pop's scale: the disc is already full size behind the baseline.
                    .transaction { if sunrising { $0.animation = nil } }
                    .frame(width: 22 * 1.3 * panelScale * petScale, height: 22 * 1.2 * panelScale * petScale, alignment: .bottom)
                    .modifier(MatchedLanding(id: landsJar ? Self.jarLandingId : nil, namespace: jarNamespace))
                    .modifier(MatchedLanding(
                        id: DispatchStore.shared.flightActive && DispatchStore.shared.hatchedSession?.id == member.id ? DispatchStore.hatchLandingId : nil,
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
                    if FlockMoment.liftsShadow(packId: resolved.packId) {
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
                            .panelFont(size: 11, weight: .semibold)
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
                        Text(Self.sessionCaption(mood: mood, minutes: captionMinutes, helperCount: member.helperCount, planFraction: member.planFraction))
                            .panelFont(size: 10)
                            .foregroundColor(tint == .needsYou && !showsNames ? resolved.palette.needsYouInk : TerminalColors.secondaryText)
                            .monospacedDigit()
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
        .buttonStyle(.plain)
        .modifier(ScreenDropTarget(member: member, targetId: $screenDropId))
        .accessibilityLabel(
            [
                member.title,
                mood.label,
                member.caption,
                member.helperCount > 0 ? Self.helperAccessibilityLabel(count: member.helperCount) : nil,
                member.isUnhooked ? String(localized: "no hooks") : nil,
                member.plan.map { String(localized: "step \(min($0.completed + 1, $0.total)) of \($0.total)") },
                member.collision,
            ]
                .compactMap { $0 }
                .joined(separator: ", ")
        )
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

    static func sessionCaption(
        mood: PetMood,
        minutes: Double,
        helperCount: Int = 0,
        planFraction: String? = nil,
        bundle: Bundle = .main
    ) -> String {
        let label = mood == .working ? (planFraction ?? mood.label) : mood.label
        let base = minutes >= 1 ? "\(label) · \(Duration.seconds(Int(minutes) * 60).formatted(.units(allowed: [.minutes], width: .narrow)))" : label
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
