import SwiftUI

/// The days a month's page shows: whole weeks, from the week of the 1st to the week of the last day.
nonisolated enum MonthGrid {
    static func start(of date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func days(of month: Date, calendar: Calendar = .current) -> [Date] {
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        let lead = (calendar.component(.weekday, from: interval.start) - calendar.firstWeekday + 7) % 7
        guard let start = calendar.date(byAdding: .day, value: -lead, to: interval.start), let count = calendar.dateComponents([.day], from: start, to: interval.end).day else { return [] }
        return (0..<(count + 6) / 7 * 7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    /// The short weekday names, starting with the day the week starts on here.
    static func weekdays(calendar: Calendar = .current) -> [String] {
        let names = calendar.veryShortStandaloneWeekdaySymbols, first = calendar.firstWeekday - 1
        return Array(names[first...] + names[..<first])
    }

    static func events(_ events: [PlannerEvent], on day: Date, calendar: Calendar = .current) -> [PlannerEvent] {
        guard let end = calendar.date(byAdding: .day, value: 1, to: day) else { return [] }
        // An event with no length still belongs to the day it starts on.
        return events.filter { $0.start < end && ($0.end > day || $0.start >= day) }
    }
}

/// A month to page through, a dot on each day with something in it, and the picked day's events under it.
struct MonthCalendarView: View {
    let store: PlannerStore
    let now: Date
    @State private var month: Date
    @State private var picked: Date
    @State private var events: [PlannerEvent] = []
    @Environment(\.panelScale) private var panelScale

    private static let shownEvents = 5
    private var calendar: Calendar { .current }

    init(store: PlannerStore, now: Date) {
        self.store = store
        self.now = now
        _month = State(initialValue: MonthGrid.start(of: now))
        _picked = State(initialValue: Calendar.current.startOfDay(for: now))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            HStack(spacing: 2 * panelScale) {
                Text(month, format: .dateTime.month(.wide).year())
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if !calendar.isDate(month, equalTo: now, toGranularity: .month) {
                    PanelTextAction(title: "Today", role: .quiet, size: .small) { show(now) }
                        .padding(.trailing, 6 * panelScale)
                }
                arrow("chevron.left", String(localized: "Previous month"), -1)
                arrow("chevron.right", String(localized: "Next month"), 1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 1 * panelScale) {
                ForEach(Array(MonthGrid.weekdays().enumerated()), id: \.offset) { _, name in
                    Text(verbatim: name).panelFont(size: 10, weight: .medium).foregroundColor(TerminalColors.secondaryText).accessibilityHidden(true)
                }
                ForEach(MonthGrid.days(of: month), id: \.self) { day($0) }
            }
            pickedDay
        }
        .task(id: [month.timeIntervalSince1970, Double(store.reloads)]) {
            let month = month
            let found = await store.events(inMonthOf: month)
            if month == self.month { events = found }
        }
    }

    private func show(_ date: Date) {
        month = MonthGrid.start(of: date)
        picked = calendar.startOfDay(for: date)
    }

    private func arrow(_ symbol: String, _ label: String, _ by: Int) -> some View {
        Button {
            guard let next = calendar.date(byAdding: .month, value: by, to: month) else { return }
            show(calendar.isDate(next, equalTo: now, toGranularity: .month) ? now : next)
        } label: {
            Image(systemName: symbol)
                .panelIcon(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
                .frame(width: 24 * panelScale, height: 24 * panelScale)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(label)
        .accessibilityLabel(label)
    }

    private func day(_ day: Date) -> some View {
        let isToday = calendar.isDate(day, inSameDayAs: now), isPicked = day == picked
        let isOutside = !calendar.isDate(day, equalTo: month, toGranularity: .month)
        let count = MonthGrid.events(events, on: day).count
        return Button { picked = day } label: {
            VStack(spacing: 1 * panelScale) {
                Text(day, format: .dateTime.day())
                    .panelFont(size: 12, weight: isToday ? .bold : .regular) { $0.monospacedDigit() }
                    .foregroundColor(isToday ? NightPalette.glowInk : isOutside ? TerminalColors.dimmedText : TerminalColors.primaryText)
                Circle().fill(count > 0 ? TerminalColors.secondaryText : .clear).frame(width: 3 * panelScale, height: 3 * panelScale)
            }
            .frame(maxWidth: .infinity, minHeight: 24 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).fill(isPicked ? cardLift : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(Text(day, format: .dateTime.weekday(.wide).day().month(.wide)))
        .accessibilityValue(count > 0 ? Text("\(count) events") : Text(verbatim: ""))
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }

    @ViewBuilder
    private var pickedDay: some View {
        let list = MonthGrid.events(events, on: picked)
        Text(picked, format: .dateTime.weekday(.wide).day().month(.wide))
            .panelFont(size: 11, weight: .semibold)
            .foregroundColor(TerminalColors.secondaryText)
        if list.isEmpty { PlannerEmptyLabel(text: "Nothing on this day") }
        ForEach(list.prefix(Self.shownEvents)) { event in
            Button { store.openInCalendar(event) } label: {
                HStack(spacing: 8 * panelScale) {
                    Circle().fill(event.color ?? TerminalColors.secondaryText).frame(width: 6 * panelScale, height: 6 * panelScale)
                    Text(verbatim: event.title).panelFont(size: 12).foregroundColor(TerminalColors.primaryText).lineLimit(1)
                    Spacer(minLength: 8 * panelScale)
                    (event.isAllDay ? Text("All day") : Text(event.start, format: .dateTime.hour().minute()))
                        .panelFont(size: 11) { $0.monospacedDigit() }.foregroundColor(TerminalColors.secondaryText)
                }
                .frame(minHeight: 24 * panelScale)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
        }
        if list.count > Self.shownEvents {
            Text("and \(list.count - Self.shownEvents) more").panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
        }
    }
}
