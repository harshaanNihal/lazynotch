import SwiftUI

extension MacControlState {
    var hasButtons: Bool {
        switch self {
        case .asking, .done(_, canUndo: true): true
        default: false
        }
    }
}

/// The closed notch grown to hold the list, the card or the last word.
struct MacControlBandView: View {
    static let minimumWidth: CGFloat = 330
    private static let longTextHeight: CGFloat = 140

    let state: MacControlState
    let width: CGFloat
    let notchHeight: CGFloat
    var approve: () -> Void = {}
    var refuse: () -> Void = {}
    var setAutoSend: (Bool) -> Void = { _ in }
    var undo: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var isStill: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }
    private var alive: Color { ThemeStore.shared.resolved.palette.bandAlive }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                GlowPet(mood: .working, size: 15, onBand: true)
                Spacer()
            }
            .padding(.leading, 17)
            .frame(height: notchHeight)
            content
                .padding(.horizontal, 20)
        }
        .padding(.bottom, 10)
        .frame(width: width)
        .background(VoiceEdge(amplitude: 0, time: 0).fill(.black))
        .foregroundColor(ThemeStore.shared.resolved.palette.bandInk)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .idle: EmptyView()
        case .thinking(let request):
            quiet(request)
            Text("Reading the window…").panelFont(size: 12)
            stopKey
        case .working(let request, let lines):
            quiet(request)
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    step(line, isCurrent: !line.isDone && lines.prefix(index).allSatisfy(\.isDone))
                }
            }
            stopKey
        case .asking(let card):
            asking(card)
        case .done(let text, let canUndo):
            message(text)
            if canUndo { button("Undo", isMain: false, action: undo).frame(width: 140) }
        case .message(let text):
            message(text)
        }
    }

    private func quiet(_ text: String) -> some View {
        Text(verbatim: text)
            .panelFont(size: 10.5)
            .opacity(0.65)
            .lineLimit(2)
            .multilineTextAlignment(.center)
    }

    private func message(_ text: String) -> some View {
        Text(verbatim: text)
            .panelFont(size: 12)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func step(_ line: MacControlStepLine, isCurrent: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: line.isDone ? "checkmark" : isCurrent ? "circle.fill" : "circle")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(line.isDone || isCurrent ? alive : nil)
                .frame(width: 12)
            Text(verbatim: line.text)
                .panelFont(size: 11.5)
                .opacity(isCurrent ? 1 : 0.65)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue(line.isDone ? Text("Done") : Text(verbatim: ""))
    }

    private var stopKey: some View {
        HStack(spacing: 4) {
            escCap
            Text("Stop").opacity(0.65)
        }
        .panelFont(size: 10)
    }

    private var escCap: some View {
        Text(verbatim: "esc")
            .padding(.horizontal, 6)
            .background(RoundedRectangle(cornerRadius: 4).fill(.white.opacity(0.14)))
    }

    // MARK: - The card

    @ViewBuilder
    private func asking(_ card: MacControlCard) -> some View {
        cardText(card)
        HStack(spacing: 8) {
            button(card.isSend ? "Don't send" : "Don't do it", isMain: false, action: refuse)
            yes(card)
        }
        HStack(spacing: 6) {
            Text("or hold right Option and right Command").opacity(0.65)
            escCap
            Text(card.isSend && card.sendsAt == nil ? "Don't send" : "Stop").opacity(0.65)
        }
        .panelFont(size: 10)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        if card.isSend {
            Button { setAutoSend(!card.isAutoSendOn) } label: {
                HStack(spacing: 6) {
                    ToggleSwitch(isOn: card.isAutoSendOn)
                    Text("Auto-send")
                }
            }
            .buttonStyle(.plain)
            .accessibilityValue(card.isAutoSendOn ? Text("On") : Text("Off"))
            .panelFont(size: 10)
        }
    }

    /// Long text scrolls inside the card and says that it does.
    @ViewBuilder
    private func cardText(_ card: MacControlCard) -> some View {
        let rows = VStack(alignment: .leading, spacing: 3) {
            row(String(localized: "In"), card.app)
            ForEach(Array(card.rows.enumerated()), id: \.offset) { row($0.element.label, $0.element.text) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        let length = card.rows.reduce(0) { $0 + $1.text.count + 40 * $1.text.filter(\.isNewline).count }
        VStack(spacing: 3) {
            if length > 220 {
                ScrollView { rows }
                    .scrollIndicators(.visible)
                    .frame(height: Self.longTextHeight)
                    .background(RoundedRectangle(cornerRadius: 9).fill(.white.opacity(0.09)))
                Text("Scroll to see all of it")
                    .panelFont(size: 10)
                    .opacity(0.65)
            } else {
                rows.background(RoundedRectangle(cornerRadius: 9).fill(.white.opacity(0.09)))
            }
        }
    }

    private func row(_ label: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: label)
                .opacity(0.65)
                .frame(width: 66, alignment: .leading)
            Text(verbatim: text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .panelFont(size: 11.5)
        .accessibilityElement(children: .combine)
    }

    private func button(_ title: LocalizedStringKey, isMain: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            label(Text(title), isMain: isMain)
                .background(RoundedRectangle(cornerRadius: 8).fill(isMain ? alive : .white.opacity(0.14)))
        }
        .buttonStyle(.plain)
    }

    private func label(_ text: Text, isMain: Bool) -> some View {
        text
            .panelFont(size: 11, weight: .semibold, tabular: true)
            .foregroundColor(isMain ? .black : nil)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
    }

    /// The real button's name. Counting down, it empties toward the send; with motion off, a number says it.
    private func yes(_ card: MacControlCard) -> some View {
        Button(action: approve) {
            if let at = card.sendsAt {
                let total = MacControlStore.autoSend / .seconds(1)
                TimelineView(.periodic(from: at.addingTimeInterval(-total), by: isStill ? 1 : 0.05)) { context in
                    let left = max(0, at.timeIntervalSince(context.date))
                    label(Text("Sending in \(max(1, Int(left.rounded(.up))))"), isMain: true)
                        .background {
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    alive
                                    if !isStill {
                                        Color.black.opacity(0.35)
                                            .frame(width: geometry.size.width * min(1, left / total))
                                            .frame(maxWidth: .infinity, alignment: .trailing)
                                    }
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                }
                .accessibilityLabel(Text(verbatim: card.button))
            } else {
                label(Text(verbatim: card.button), isMain: true)
                    .background(RoundedRectangle(cornerRadius: 8).fill(alive))
            }
        }
        .buttonStyle(.plain)
    }
}

/// The bright frame on the item a step is about to touch.
struct MacControlFrameView: View {
    var body: some View {
        let alive = ThemeStore.shared.resolved.palette.bandAlive
        RoundedRectangle(cornerRadius: 7)
            .strokeBorder(alive, lineWidth: 2)
            .background(RoundedRectangle(cornerRadius: 7).strokeBorder(alive.opacity(0.25), lineWidth: 5))
            .accessibilityHidden(true)
    }
}
