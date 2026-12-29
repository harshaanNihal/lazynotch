import SwiftUI

/// Timers and alarms: type one, or take a usual length.
struct TimersCard: View {
    var store: TimerStore = .shared
    @State private var text = ""
    @State private var isUnclear = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ToolFrame(title: "Timers", icon: "timer", trailing: { EmptyView() }) {
            ToolField(prompt: "10 tea, or 7:30 call", text: $text)
                .onSubmit(add)
                .onChange(of: text) { isUnclear = false }
            if isUnclear {
                ToolNote(Text("Start with minutes, such as 10, or a time, such as 7:30."))
            } else {
                HStack(spacing: 14 * panelScale) {
                    ForEach([5, 10, 25, 60], id: \.self) { minutes in
                        PanelTextAction(title: "\(minutes) min", role: .quiet, size: .small) {
                            store.add(TimerPhrase(name: text.trimmingCharacters(in: .whitespaces), ends: Date().addingTimeInterval(Double(minutes) * 60), isAlarm: false))
                            text = ""
                        }
                    }
                }
            }
            ForEach(store.timers) { row($0) }
        }
    }

    private func add() {
        guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        guard let phrase = TimerPhrase.parse(text) else { return isUnclear = true }
        store.add(phrase)
        text = ""
    }

    private func row(_ timer: ToolTimer) -> some View {
        let title = TimerStore.title(timer), clock = timer.ends.formatted(date: .omitted, time: .shortened)
        return HStack(spacing: 7 * panelScale) {
            Image(systemName: timer.isAlarm ? "alarm" : "timer").panelIcon(size: 11, weight: .medium).foregroundColor(TerminalColors.secondaryText).frame(width: 18 * panelScale).accessibilityHidden(true)
            Text(verbatim: title).foregroundColor(TerminalColors.primaryText).lineLimit(1)
            Spacer(minLength: 8 * panelScale)
            Group {
                if timer.hasRung {
                    Text("Rang at \(clock)").foregroundColor(TerminalColors.secondaryText)
                } else if timer.isAlarm {
                    Text(verbatim: clock).foregroundColor(NightPalette.glowInk)
                } else {
                    Text(timerInterval: min(Date(), timer.ends)...timer.ends, countsDown: true).foregroundColor(NightPalette.glowInk).multilineTextAlignment(.trailing)
                }
            }
            .lineLimit(1)
            ToolIconButton(symbol: "xmark", label: String(localized: "Remove \(title)")) { store.remove(timer.id) }
        }
        .panelFont(size: 12) { $0.monospacedDigit() }
        .accessibilityElement(children: .contain)
    }
}
