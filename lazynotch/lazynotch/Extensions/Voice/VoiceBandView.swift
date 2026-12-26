import SwiftUI

/// The closed notch grown a line taller: the creature, the seconds, the words, and a lower edge that moves with
/// the voice.
struct VoiceBandView: View {
    let store: VoiceStore
    let bandWidth: CGFloat
    let notchHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isGrown = false

    private var isStill: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        let height = isGrown || isStill ? notchHeight + extraHeight : notchHeight
        ZStack(alignment: .top) {
            TimelineView(.animation(paused: isStill || amplitude == 0)) { context in
                let time = isStill ? 0 : context.date.timeIntervalSinceReferenceDate
                let amplitude = isStill ? 0 : amplitude
                ZStack {
                    VoiceEdge(amplitude: amplitude, time: time).fill(.black)
                    VoiceEdge(amplitude: amplitude, time: time, isLineOnly: true)
                        .stroke(palette.bandAlive, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                        .opacity(lineOpacity)
                }
            }
            VStack(spacing: 0) {
                HStack {
                    GlowPet(mood: .working, size: 15, onBand: true)
                    Spacer()
                    rightEar
                }
                .padding(.leading, 17)
                .padding(.trailing, 13)
                .frame(height: notchHeight)
                Group {
                    if let question = store.shownQuestion, !isMessage {
                        answerLines(question)
                    } else if let agent = store.shownAgent, !isMessage {
                        agentLines(agent)
                    } else {
                        line
                            .frame(width: bandWidth - 48, height: VoiceBandPanel.lineHeight - 6)
                    }
                }
                .opacity(isGrown || isStill ? 1 : 0)
            }
        }
        .frame(width: bandWidth, height: height, alignment: .top)
        .foregroundColor(palette.bandInk)
        .animation(isStill ? nil : .spring(response: 0.3, dampingFraction: 0.8), value: extraHeight)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            withAnimation(isStill ? nil : .spring(response: 0.3, dampingFraction: 0.8)) { isGrown = true }
        }
        .accessibilityElement(children: .combine)
    }

    private var isMessage: Bool {
        if case .message = store.state { true } else { false }
    }

    private var extraHeight: CGFloat {
        if store.shownQuestion != nil, !isMessage { return VoiceBandPanel.answerHeight }
        guard store.shownAgent != nil, !isMessage else { return VoiceBandPanel.lineHeight }
        return switch store.state {
        case .sending, .delivering: VoiceBandPanel.countdownHeight
        default: VoiceBandPanel.agentHeight
        }
    }

    /// Who it is for, the words, and while counting down how to stop it.
    @ViewBuilder
    private func agentLines(_ agent: VoiceAgent) -> some View {
        recipient(agent)
            .frame(width: bandWidth - 48, height: 16)
            .padding(.top, 1)
        words
            .frame(width: bandWidth - 48, height: 20)
            .padding(.top, 2)
        if case .sending(_, let until) = store.state {
            countdown(until: until)
        }
    }

    @ViewBuilder
    private func answerLines(_ question: VoiceQuestion) -> some View {
        let isSent = if case .sent = store.state { true } else { false }
        HStack(spacing: 4) {
            (isSent ? Text("Sent to") : Text("Answering"))
                .opacity(0.65)
            Text(verbatim: question.name)
                .fontWeight(.semibold)
                .truncationMode(.middle)
        }
        .lineLimit(1)
        .panelFont(size: 10.5)
        .frame(width: bandWidth - 48, height: 16)
        .padding(.top, 1)
        Text(verbatim: question.question)
            .panelFont(size: 11)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .frame(width: bandWidth - 48, height: 30)
            .padding(.top, 2)
        words
            .frame(width: bandWidth - 48, height: 20)
            .padding(.top, 2)
        if case .sending(_, let until) = store.state {
            countdown(until: until)
        }
    }

    private func recipient(_ agent: VoiceAgent) -> some View {
        var isSent = false
        if case .sent = store.state { isSent = true }
        return HStack(spacing: 4) {
            (isSent ? Text("Sent to") : Text("To"))
                .opacity(0.65)
            Text(verbatim: agent.name)
                .fontWeight(.semibold)
                .truncationMode(.middle)
                .layoutPriority(-1)
            if agent.isFinished, !isSent {
                Text("· finished")
                    .opacity(0.65)
            }
        }
        .lineLimit(1)
        .panelFont(size: 10.5)
    }

    @ViewBuilder
    private func countdown(until: Date?) -> some View {
        let total = VoiceStore.countdown / .seconds(1)
        TimelineView(.periodic(from: until?.addingTimeInterval(-total) ?? .now, by: 0.1)) { context in
            HStack(spacing: 12) {
                if let until {
                    Text("Sending in \(max(1, Int(until.timeIntervalSince(context.date).rounded(.up))))")
                        .opacity(0.65)
                } else {
                    HStack(spacing: 4) {
                        Text(verbatim: "return")
                            .padding(.horizontal, 6)
                            .background(RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.14)))
                        Text("Send")
                            .opacity(0.65)
                    }
                }
                HStack(spacing: 4) {
                    Text(verbatim: "esc")
                        .padding(.horizontal, 6)
                        .background(RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.14)))
                    Text("Stop")
                        .opacity(0.65)
                }
            }
            .panelFont(size: 10, tabular: true)
        }
        .frame(height: 16)
        .padding(.top, 1)
        if let until, !isStill {
            TimelineView(.animation) { context in
                Capsule()
                    .fill(ThemeStore.shared.resolved.palette.bandAlive)
                    .scaleEffect(x: min(1, max(0, until.timeIntervalSince(context.date) / total)))
            }
            .frame(width: bandWidth - 48, height: 2)
            .padding(.top, 4)
            .accessibilityHidden(true)
        }
    }

    private var amplitude: CGFloat {
        switch store.state {
        case .listening(_, let level, _): 2 + CGFloat(level) * 9
        case .finishing: 2.5
        default: 0
        }
    }

    private var lineOpacity: Double {
        switch store.state {
        case .starting, .listening: 1
        case .finishing: 0.45
        default: 0
        }
    }

    @ViewBuilder
    private var rightEar: some View {
        Group {
            switch store.state {
            case .listening(_, _, let startedAt):
                TimelineView(.periodic(from: startedAt, by: 1)) { context in
                    Text(Self.clock(context.date.timeIntervalSince(startedAt)))
                }
            case .finishing: Text(Self.clock(store.length))
            case .done, .sent:
                Image(systemName: "checkmark")
                    .foregroundColor(ThemeStore.shared.resolved.palette.bandAlive)
                    .accessibilityHidden(true)
            default: EmptyView()
            }
        }
        .panelFont(size: 11, weight: .semibold, tabular: true)
    }

    @ViewBuilder
    private var line: some View {
        if case .message(let text) = store.state {
            Text(text)
                .panelFont(size: 11)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        } else {
            words
        }
    }

    /// Centred while it fits; after that the newest words stay and the oldest fade out to the left.
    private var words: some View {
        let width = bandWidth - 48
        let waiting = store.isControlling ? String(localized: "What should I do?") : String(localized: "Listening…")
        let text = store.heard.isEmpty ? waiting : store.heard
        return Text(text)
            .panelFont(size: 12)
            .lineLimit(1)
            .fixedSize()
            .frame(minWidth: width)
            // Without this the line above is held to the band's width, and the newest words are cut off.
            .fixedSize()
            .frame(width: width, alignment: .trailing)
            .animation(isStill ? nil : .easeOut(duration: 0.18), value: text)
            .mask(LinearGradient(
                stops: [.init(color: .clear, location: 0), .init(color: .black, location: 34 / width)],
                startPoint: .leading, endPoint: .trailing
            ))
            .opacity(store.state == .starting ? 0 : isDimmed ? 0.65 : 1)
    }

    private var isDimmed: Bool {
        switch store.state {
        case .done, .finishing, .delivering, .sent: true
        default: false
        }
    }

    static func clock(_ seconds: TimeInterval) -> String {
        Duration.seconds(Int(max(0, seconds))).formatted(.time(pattern: .minuteSecond))
    }
}

/// The closed notch's outline with a wavy lower edge; `isLineOnly` is that edge alone.
struct VoiceEdge: Shape {
    var amplitude: CGFloat
    var time: TimeInterval
    var isLineOnly = false

    func path(in rect: CGRect) -> Path {
        let flare: CGFloat = 6
        let corner: CGFloat = 14
        let width = rect.width
        let height = rect.height
        let span = width - 2 * (corner + flare)
        var path = Path()
        if isLineOnly {
            path.move(to: CGPoint(x: corner + flare, y: height))
        } else {
            path.move(to: .zero)
            path.addQuadCurve(to: CGPoint(x: flare, y: flare), control: CGPoint(x: flare, y: 0))
            path.addLine(to: CGPoint(x: flare, y: height - corner))
            path.addQuadCurve(to: CGPoint(x: flare + corner, y: height), control: CGPoint(x: flare, y: height))
        }
        for x in stride(from: corner + flare, through: width - corner - flare, by: 3) where span > 0 {
            let u = (x - corner - flare) / span
            // Zero at both ends, so the edge meets the corners.
            let envelope = pow(max(0, sin(.pi * u)), 0.8)
            let wave = 0.5 + 0.5 * sin(u * 19 + time * 9) * cos(u * 7 - time * 4)
            path.addLine(to: CGPoint(x: x, y: height + amplitude * envelope * wave))
        }
        path.addLine(to: CGPoint(x: width - corner - flare, y: height))
        if !isLineOnly {
            path.addQuadCurve(to: CGPoint(x: width - flare, y: height - corner), control: CGPoint(x: width - flare, y: height))
            path.addLine(to: CGPoint(x: width - flare, y: flare))
            path.addQuadCurve(to: CGPoint(x: width, y: 0), control: CGPoint(x: width - flare, y: 0))
            path.closeSubpath()
        }
        return path
    }
}
