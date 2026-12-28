import SwiftUI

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
    /// Draws from this theme instead of the live one, with no mascot; previews use it.
    var theme: ResolvedTheme? = nil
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
    /// The faces and the crab show these; every other creature ignores them.
    var thinking = false
    var sweating = false
    /// A drawn mascot's colour when the moment says more than the mood, like an unseen finish.
    var tint: Color? = nil
    /// The badge's size as a fraction of the creature's; a large creature needs a smaller one.
    var badgeScale: CGFloat = 1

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

    /// What this creature draws with: the theme (the slot's avatar pick applied, drawn in the live palette)
    /// and the mascot standing in for the avatar, if any. A preview theme keeps the theme avatar.
    private struct Look {
        let theme: ResolvedTheme
        let mascot: MascotKind?
    }

    private var look: Look {
        let base = theme ?? ThemeStore.shared.resolved
        switch theme == nil ? MascotSettings.shared.choice(for: mascotSlot, inNotch: onBand) : .theme {
        case .mascot(let kind): return Look(theme: base, mascot: kind)
        case .avatar(let style): return Look(theme: base.withAvatar(style), mascot: nil)
        case .theme: return Look(theme: base, mascot: base.mascot)
        }
    }

    /// The mood glow's opacity: the theme's strength, the mood's wave, and Night's reveal order.
    private func glowOpacity(_ mood: PetMood, glow: GlowStyle, at t: Double) -> Double {
        let wave = { (period: Double) in sin(t * 2 * .pi / period) }
        let breath: (lo: Double, hi: Double, wave: Double) = switch mood {
        // A long wait holds steady at 0.85 of full instead of breathing.
        case .needsYou: (0.55, 0.95, Self.isLongWait(since: waitingSince, at: Date(timeIntervalSinceReferenceDate: t)) ? 0.5 : wave(1.6))
        case .working: (0.25, 0.85, wave(2.4))
        case .idle: (0.12, 0.24, wave(5))
        case .asleep: (0.06, 0.06, 0)
        }
        let baseGlow = glow.opacity(lo: breath.lo, hi: breath.hi, wave: breath.wave)
        return baseGlow * CreatureSignature.revealStrength(progress: glowReveal, rank: mood == .needsYou ? 0 : revealRank)
    }

    /// After `BlockedArc.span` the full arc already says "long wait", so the creature stops bobbing and its glow holds steady.
    static func isLongWait(since: Date?, at date: Date) -> Bool {
        since.map { date.timeIntervalSince($0) >= BlockedArc.span } ?? false
    }

    /// True when something on the creature actually moves; otherwise a 30fps timeline would redraw an identical frame.
    static func animates(
        mood: PetMood, style: AvatarStyle, glow: GlowStyle, motion: MotionStyle,
        packId: String = "", size: CGFloat = 22, mascotOwnsAlert: Bool? = nil
    ) -> Bool {
        guard motion != .still, mood != .asleep else { return false }
        // A drawn mascot animates on its own timeline; here only the glow and the needs-you bob are left.
        if let mascotOwnsAlert {
            return glow != .off || (mood == .needsYou && !mascotOwnsAlert)
        }
        let hasLiveEyes = (style == .glow || style == .orb) && mood == .working
        return glow != .off || hasLiveEyes || mood == .needsYou
            || CreatureDrift(style: style, mood: mood, packId: packId, size: size) != nil
    }

    /// A resting creature's glow drifts over seconds, so it needs far fewer frames than a working or waiting one.
    static func defaultInterval(for mood: PetMood) -> Double {
        switch mood {
        case .idle: 1.0 / 4
        case .working: 1.0 / 12
        case .needsYou, .asleep: 1.0 / 30
        }
    }

    /// The 15pt ear's needs-you bob and glow read the same at 15fps, and it is on screen far longer than the panel's.
    static func frameInterval(drift: Double?, mood: PetMood, onBand: Bool) -> Double {
        let base = drift ?? defaultInterval(for: mood)
        return onBand && mood == .needsYou ? max(base, 1.0 / 15) : base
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
        let look = self.look
        let style = look.theme.avatar
        let motion = look.theme.motion
        let packId = look.theme.packId
        let moves = Self.animates(
            mood: mood, style: style, glow: look.theme.glow, motion: motion,
            packId: packId, size: size, mascotOwnsAlert: look.mascot.map { $0.drawsOwnAlert }
        )
        let still = reduceMotion || isAnimationPaused || !moves
        let interval = Self.frameInterval(
            drift: CreatureDrift(style: style, mood: mood, packId: packId, size: size)?.frameInterval, mood: mood, onBand: onBand
        )
        let pending = seenMood.flatMap { beat(from: $0, to: mood, style: style, packId: packId) } != nil && beatsPlay(motion: motion)
        // The needs-you badge waits for the flip or the sunrise to land.
        let badgeWait = style == .sunDisc ? CreatureSignature.riseDuration : CreatureSignature.flipDuration

        // One timeline, paused rather than swapped out when still, so the morphing dot and the flip keep their identity across moods.
        KeyframeAnimator(initialValue: CreatureBeatFrame(), trigger: beat) { frame in
            TimelineView(.animation(minimumInterval: interval, paused: still)) { context in
                pet(
                    look,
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

    private func pet(_ look: Look, at t: Double, still: Bool, beat: CreatureBeatFrame, from oldMood: PetMood) -> some View {
        let theme = look.theme
        let mascot = look.mascot
        let palette = theme.palette
        let style = theme.avatar
        let typography = theme.typography
        let accentForeground = onBand ? palette.bandOnAccent : palette.onAccent
        let badgeColor = onBand ? palette.bandNeedsYou : palette.needsYouFill
        let ringColor = onBand ? nil : palette.avatarRing
        let surface = onBand ? palette.bandBlack : palette.ground
        let motion = theme.motion
        let calm = reduceMotion || isAnimationPaused
        let ownsAlert = mascot?.drawsOwnAlert == true
        let badgeSize = size * badgeScale

        let bobMotion = Self.bob(for: motion)
        let bob: CGFloat = mood == .needsYou && !ownsAlert && !Self.isLongWait(since: waitingSince, at: Date(timeIntervalSinceReferenceDate: t)) ? CGFloat(-bobMotion.amplitude * sin(t * 2 * .pi / bobMotion.period)) * size / 22 : 0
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
                        newFace: face(mood, theme, at: t, still: still, flare: 0),
                        oldFace: face(oldMood, theme, at: t, still: still, flare: 0)
                    )
                } else if let mascot {
                    mascotFace(mascot, theme, at: t)
                } else if let creature = theme.creature {
                    packCreature(creature, theme, at: t)
                } else {
                    face(shown, theme, at: t, still: still, flare: flare, rise: rise)
                        .offset(y: (1 - rise) * size * 1.45)
                }
            }
            // The flip and the dot cut colour at frame 0; they must not inherit the strip's pop spring.
            .transaction { if style == .monogram || style == .dot { $0.animation = nil } }

            // The offset sits outside the transition, so the dot's badge scales about its own centre.
            ZStack {
            // The upstream sheets draw their own amber "!"; the badge stays only to carry a count.
            if mood == .needsYou && (!ownsAlert || needsYouCount > 1) {
                Group {
                    if needsYouCount > 1 {
                        Text("\(min(needsYouCount, 9))")
                            .font(typography.font(size: badgeSize * 0.4, weight: .black))
                    } else {
                        Image(systemName: "exclamationmark")
                            .font(typography.font(size: badgeSize * 0.36, weight: .black))
                    }
                }
                    .foregroundStyle(accentForeground)
                    .frame(width: badgeSize * 0.52, height: badgeSize * 0.52)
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
                                .padding(-(badgeSize * 0.1 + 1))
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
    private func face(_ mood: PetMood, _ theme: ResolvedTheme, at t: Double, still: Bool, flare: Double, rise: Double = 1) -> some View {
        let palette = theme.palette
        let style = theme.avatar
        let corners = theme.corners
        let motion = theme.motion
        let packId = theme.packId
        let calm = reduceMotion || isAnimationPaused
        let settledColor = onBand ? mood.bandColor(in: palette) : mood.color(in: palette)
        // The rising sun turns from the working gold to its needs-you colour as it clears the horizon.
        let bodyColor = rise < 1 ? PetMood.working.color(in: palette).mix(with: settledColor, by: rise) : settledColor
        let accentForeground = onBand ? palette.bandOnAccent : palette.onAccent
        let ringColor = onBand ? nil : palette.avatarRing
        // The asleep body is a deep slate that cannot reach 3:1 alone, so a dusk-slate ring carries its shape.
        let asleepRing: Color? = mood == .asleep ? (onBand ? palette.bandSlate : palette.inkDim) : nil
        let typography = theme.typography
        let drift = still ? nil : CreatureDrift(style: style, mood: mood, packId: packId, size: size)

        let glow = glowOpacity(mood, glow: theme.glow, at: t)
        // A quick blink every few seconds; asleep eyes stay shut.
        let blinking = mood != .asleep && !still && t.truncatingRemainder(dividingBy: 4.3) < 0.12
        // Compacting is busy but not progressing: a working creature holds its eyes shut, a shape-only cue.
        let eyesClosed = blinking || mood == .idle || mood == .asleep || (compacting && mood == .working)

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
                        .opacity(0.8 * flare * theme.glow.strength)
                }
            }
            .overlay {
                if let ring = ringColor ?? asleepRing, !hollow {
                    // The dot is scaled after this overlay, so its ring is drawn wider to land at 1pt (asleep it was 0.6pt).
                    bodyShape.stroke(ring, lineWidth: style == .dot ? 1 / discScale : 1)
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
    private func mascotFace(_ kind: MascotKind, _ theme: ResolvedTheme, at t: Double) -> some View {
        let palette = theme.palette
        let color = onBand ? mood.bandColor(in: palette) : mood.color(in: palette)
        var mascot = MascotView(
            kind: kind, mood: mood, size: size, emotion: emotion, compacting: compacting,
            palette: palette, onBand: onBand, thinking: thinking, sweating: sweating
        )
        if let tint { mascot.color = tint }
        return mascot
        .shadow(color: color.opacity(glowOpacity(mood, glow: theme.glow, at: t)), radius: size * glowSpread, y: size * glowSpread * 0.3)
    }

    /// A pack's own creature stands where the avatar would, clipped to its frame, with the same mood glow behind it.
    /// The context carries resolved colours, so the pack cannot recolour amber or a band role.
    private func packCreature(_ creature: ThemeCreature, _ theme: ResolvedTheme, at t: Double) -> some View {
        let palette = theme.palette
        let color = onBand ? mood.bandColor(in: palette) : mood.color(in: palette)
        let context = ThemeCreatureContext(
            mood: mood, size: size, color: color,
            ink: onBand ? palette.bandOnAccent : palette.onAccent,
            outline: onBand ? nil : palette.avatarRing,
            surface: onBand ? palette.bandBlack : palette.ground,
            label: label, phase: t
        )
        return creature.body(context)
            .frame(width: size, height: size)
            .clipped()
            .shadow(color: color.opacity(glowOpacity(mood, glow: theme.glow, at: t)), radius: size * glowSpread, y: size * glowSpread * 0.3)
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

extension GlowPet {
    /// A session's creature in its real mood, with no name or letter.
    init(nameless session: SessionData, size: CGFloat) {
        self.init(
            mood: PetMood(task: session.state.task, isProcessing: session.isProcessing),
            size: size, waitingSince: session.waitingSince,
            mascotSlot: MascotSlot(session.provider), emotion: session.mascotEmotion,
            compacting: session.state.task == .compacting
        )
    }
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

extension GlowPet {
    /// A session's creature, in the mood it is in now.
    init(session: SessionData, size: CGFloat) {
        self.init(
            mood: PetMood(task: session.task, isProcessing: session.isProcessing), size: size,
            mascotSlot: MascotSlot(session.provider), emotion: session.mascotEmotion
        )
    }
}
