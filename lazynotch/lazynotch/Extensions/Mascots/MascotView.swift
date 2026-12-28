import SwiftUI

/// The creature a mascot draws instead of the theme's avatar. It fits a `size` square standing on the
/// bottom edge; wider or taller art spills out of the square, which is not clipped.
struct MascotView: View {
    let kind: MascotKind
    let mood: PetMood
    var size: CGFloat = 22
    var emotion: MascotEmotion.Kind = .neutral
    var compacting = false
    /// The mood colour the drawn mascots (Bot, Owl) are filled with.
    var color: Color = .white
    /// The colour of their eyes and screen.
    var eye: Color = .black
    var thinking = false
    /// A drop of sweat on the crab.
    var sweating = false
    /// What a face wears; other kinds ignore it.
    var accessory: MascotAccessory? = MascotSettings.shared.worn

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    /// Reduce Motion or the Still motion style: frame 0, no bob, no drift.
    private var held: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }

    var body: some View {
        content
            .frame(width: size, height: size, alignment: .bottom)
    }

    @ViewBuilder
    private var content: some View {
        switch kind {
        case .claude, .codex, .devin:
            if let family = kind.upstreamFamily { upstream(family) }
        case .gopherPixel:
            gopher(working: ("g_typing", 10), needs: ("g_victorious", 1), idle: ("g_at-peace", 1), asleep: ("g_sleeping", 1), blinks: false)
        case .gopher2bit:
            gopher(working: ("g2_run", 10), needs: ("g2_jump", 10), idle: ("g2_idle", 1), asleep: ("g2_blink", 1), blinks: true)
        case .ferris:
            ferris
        case .bot, .owl:
            drawn
        case .faceOrb, .faceCat, .faceDog, .faceHamster:
            MascotFaceView(
                kind: kind, mood: mood, look: MascotFaceArt.look(mood: mood, emotion: emotion, thinking: thinking),
                size: size, still: held || isAnimationPaused || mood == .asleep, accessory: accessory
            )
        case .crab:
            crab
        }
    }

    private var task: MascotSheets.Task { Self.task(mood: mood, compacting: compacting) }

    static func task(mood: PetMood, compacting: Bool) -> MascotSheets.Task {
        switch mood {
        case .working: compacting ? .compacting : .working
        case .needsYou: .waiting
        case .idle: .idle
        case .asleep: .sleeping
        }
    }

    /// How far the art rises above its `size` square. An upstream waiting sheet draws its "!" above the body
    /// (63 rows against the 40-row idle body), so callers reserve this much headroom.
    static func overhang(
        kind: MascotKind, mood: PetMood, size: CGFloat,
        emotion: MascotEmotion.Kind = .neutral, compacting: Bool = false,
        accessory: MascotAccessory? = MascotSettings.shared.worn
    ) -> CGFloat {
        if kind.isFace {
            let s = size * MascotFaceArt.bodyScale
            // The body centre sits half a body above the bottom edge of the square.
            return max(0, MascotFaceArt.extent(kind, wearing: accessory).up * s + s / 2 - size)
        }
        guard let family = kind.upstreamFamily,
              let key = MascotSheets.upstreamKey(family: family, task: task(mood: mood, compacting: compacting), emotion: emotion),
              let sheet = MascotSheets.sheet(forKey: key),
              let reference = MascotSheets.sheet(forKey: "\(family)_idle_neutral") else { return 0 }
        return max(0, CGFloat(sheet.bodyHeight - reference.bodyHeight) * size / CGFloat(reference.bodyHeight))
    }

    // MARK: Upstream sheets

    /// The bob is about a point at ear size, so 15 fps reads as smooth; the sprite frames only change at 3-4 fps.
    static func tickInterval(fps: Double, bobAmplitude: Double) -> TimeInterval {
        bobAmplitude > 0 ? 1 / 15 : 1 / fps
    }

    @ViewBuilder
    private func upstream(_ family: String) -> some View {
        if let key = MascotSheets.upstreamKey(family: family, task: task, emotion: emotion),
           let sheet = MascotSheets.sheet(forKey: key),
           let reference = MascotSheets.sheet(forKey: "\(family)_idle_neutral") {
            let fps = MascotSheets.fps(key: key, task: task)
            let bob = MascotSheets.bob(for: task)
            let scale = size / CGFloat(reference.bodyHeight)
            // Non-bobbing art only changes with its own frames, so the timeline ticks at the sheet's own rate.
            TimelineView(.animation(minimumInterval: Self.tickInterval(fps: fps, bobAmplitude: bob.amplitude), paused: isAnimationPaused || held)) { context in
                let t = held ? 0 : context.date.timeIntervalSinceReferenceDate
                MascotStrip(
                    asset: MascotSheets.assetName(forKey: key), sheet: sheet, scale: scale,
                    frame: held ? 0 : Int(t * fps) % sheet.frames
                )
                .offset(y: held ? 0 : bobOffset(at: context.date, duration: bob.period, amplitude: bob.amplitude * size / 22))
            }
        }
    }

    // MARK: Gophers

    private func gopher(
        working: (String, Double), needs: (String, Double), idle: (String, Double), asleep: (String, Double), blinks: Bool
    ) -> some View {
        let pick = switch mood {
        case .working: working
        case .needsYou: needs
        case .idle: idle
        case .asleep: asleep
        }
        let sheet = MascotSheets.all[pick.0]
        return TimelineView(.animation(minimumInterval: 1 / pick.1, paused: isAnimationPaused || held || (sheet?.frames ?? 1) < 2)) { context in
            if let sheet {
                let t = held ? 0 : context.date.timeIntervalSinceReferenceDate
                // A resting 2-bit gopher stands still and blinks for the last 8% of a 3.4 second cycle.
                let frame = blinks && mood == .idle
                    ? (t.truncatingRemainder(dividingBy: 3.4) / 3.4 >= 0.92 ? 1 : 0)
                    : Int(t * pick.1) % sheet.frames
                MascotStrip(asset: pick.0, sheet: sheet, scale: size / CGFloat(sheet.bodyHeight), frame: frame)
            }
        }
    }

    // MARK: Ferris

    private var ferris: some View {
        let name = switch mood {
        case .working: "ferris_happy"
        case .needsYou: "ferris_gesture"
        case .idle, .asleep: "ferris_plain"
        }
        let sheet = MascotSheets.all[name]
        let aspect = sheet.map { CGFloat($0.width) / CGFloat($0.height) } ?? 1
        let width = min(size * aspect, size * 1.6)
        return TimelineView(.animation(minimumInterval: 1 / 30, paused: isAnimationPaused || held || mood == .asleep || mood == .needsYou)) { context in
            let t = held ? 0 : context.date.timeIntervalSinceReferenceDate
            Image(name)
                .resizable()
                .scaledToFit()
                .frame(width: width, height: width / aspect)
                .scaleEffect(mood == .idle ? 1 + 0.0175 * (1 - cos(t * 2 * .pi / 4.8)) : 1, anchor: .bottom)
                .offset(x: mood == .working ? CGFloat(sin(t * 2 * .pi / 0.84)) * size * 0.08 : 0)
        }
        .rotationEffect(.degrees(mood == .asleep ? -10 : 0), anchor: .bottom)
        .offset(y: mood == .asleep ? size * 0.06 : 0)
        .opacity(mood == .asleep ? 0.72 : 1)
    }

    // MARK: Crab

    private var crab: some View {
        let fps = MascotCrab.fps(mood: mood, thinking: thinking)
        let still = held || isAnimationPaused || mood == .asleep
        return TimelineView(.animation(minimumInterval: 1 / fps, paused: still)) { context in
            let frame = still ? 0 : Int(context.date.timeIntervalSinceReferenceDate * fps)
            Canvas { gc, canvas in
                MascotCrab.draw(
                    gc, canvas: canvas, size: size,
                    pose: MascotCrab.pose(mood: mood, emotion: emotion, thinking: thinking, frame: frame),
                    sweating: sweating && mood != .asleep, color: color, eye: eye
                )
            }
            .frame(width: size * 2, height: size * 2)
            // The crab is drawn in the middle of its canvas, so the canvas is centred on the square, not stood on its bottom.
            .frame(width: size, height: size)
        }
    }

    // MARK: Bot and Owl

    private var drawn: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: isAnimationPaused || held || mood == .asleep)) { context in
            let t = held ? 0 : context.date.timeIntervalSinceReferenceDate
            let px = size / 20
            Canvas { gc, canvas in
                // The art's origin is its body centre; y = 10 is the feet, standing on the bottom edge.
                gc.translateBy(x: canvas.width / 2, y: canvas.height - 10 * px)
                gc.scaleBy(x: px, y: px)
                let pen = MascotPen(gc: gc, body: color, eye: eye, t: t)
                if kind == .bot { MascotArt.bot(pen, mood) } else { MascotArt.owl(pen, mood) }
            }
            .frame(width: size * 2, height: size * 2)
        }
    }
}

/// A window onto one frame of a sprite sheet, drawn with hard pixel edges and standing on its baseline.
struct MascotStrip: View {
    let asset: String
    let sheet: MascotSheet
    let scale: CGFloat
    let frame: Int

    var body: some View {
        let w = CGFloat(sheet.width) * scale
        let h = CGFloat(sheet.height) * scale
        Image(asset)
            .resizable()
            .interpolation(.none)
            .frame(width: w * CGFloat(sheet.frames), height: h)
            .offset(x: -w * CGFloat(frame))
            .frame(width: w, height: h, alignment: .leading)
            .clipped()
            // The rows below the body hang under the baseline.
            .offset(y: CGFloat(sheet.height - sheet.bodyBottom) * scale)
    }
}

/// Upstream's piecewise-cubic ease-in-out bob: lingers at the peaks like `.easeInOut`.
func bobOffset(at date: Date, duration: Double, amplitude: CGFloat) -> CGFloat {
    guard amplitude > 0 else { return 0 }
    let phase = (date.timeIntervalSinceReferenceDate / duration).truncatingRemainder(dividingBy: 1.0)
    let inFirstHalf = phase < 0.5
    let u = inFirstHalf ? phase * 2 : (phase - 0.5) * 2
    let eased = u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2
    return (inFirstHalf ? 1 - 2 * eased : -1 + 2 * eased) * amplitude
}

extension MascotView {
    /// A mascot in the mood colours of `palette`, on the closed-notch band when `onBand`.
    init(
        kind: MascotKind, mood: PetMood, size: CGFloat, emotion: MascotEmotion.Kind, compacting: Bool,
        palette: ThemePalette, onBand: Bool, thinking: Bool = false, sweating: Bool = false
    ) {
        self.init(
            kind: kind, mood: mood, size: size, emotion: emotion, compacting: compacting,
            color: onBand ? mood.bandColor(in: palette) : mood.color(in: palette),
            eye: onBand ? palette.bandOnAccent : palette.onAccent,
            thinking: thinking, sweating: sweating
        )
    }
}
