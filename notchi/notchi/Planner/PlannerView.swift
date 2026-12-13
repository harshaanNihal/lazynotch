import AppKit
import SwiftUI

struct PlannerView: View {
    @AppStorage(PlannerSection.storageKey) private var section: PlannerSection = .today
    @Environment(\.panelScale) private var panelScale

    private let store = PlannerStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            // One row for every section, so the switch never moves when the section changes.
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                kicker
                Spacer(minLength: 0)
                DaySectionSwitch()
            }
            .dayInset()
            Group {
                switch section {
                case .today:
                    PlannerTodayView(store: store)
                case .focus:
                    PlannerFocusView()
                case .notes:
                    PlannerNotesView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .task { await store.refresh() }
    }

    @ViewBuilder
    private var kicker: some View {
        switch section {
        case .today:
            TimelineView(.everyMinute) { context in
                Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .panelKicker()
            }
        case .focus:
            Text("Session").panelKicker()
        case .notes:
            let count = PlannerNotes.wordCount(in: PlannerNotes.shared.text)
            Text(String(localized: "\(count) words", comment: "Notes kicker: live word count, pluralised by count"))
                .panelKicker()
                .monospacedDigit()
        }
    }
}

/// Day's inside edge padding. `ExpandedPanelView` already pads Day by `hostPadding`, so Day adds the rest of the shared 22pt inset.
enum DayInset {
    static let hostPadding: CGFloat = 12

    static func value(panelScale: CGFloat) -> CGFloat {
        max(0, PanelMetrics.contentInset(panelScale: panelScale) - hostPadding)
    }
}

private struct DayInsetModifier: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    let edges: Edge.Set

    func body(content: Content) -> some View {
        content.padding(edges, DayInset.value(panelScale: panelScale))
    }
}

extension View {
    func dayInset(_ edges: Edge.Set = .horizontal) -> some View {
        modifier(DayInsetModifier(edges: edges))
    }
}

/// Day's section switch: compact options at the right end of Day's top row, ⌘1/2/3 from anywhere on Day.
struct DaySectionSwitch: View {
    @AppStorage(PlannerSection.storageKey) private var section: PlannerSection = .today

    var body: some View {
        QuietTabs(
            items: PlannerSection.allCases.map { QuietTabItem(id: $0, title: $0.localizedTitle) },
            selection: $section,
            size: .compact
        )
        .fixedSize()
        .layoutPriority(1)
        .background {
            ForEach(Array(PlannerSection.allCases.enumerated()), id: \.element) { index, item in
                Button("") { section = item }
                    .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// A Day section's headline row: the serif headline on the left, an optional action on the right.
struct DayMasthead<Content: View, Trailing: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let trailing: () -> Trailing

    init(@ViewBuilder content: @escaping () -> Content, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.content = content
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
            trailing()
        }
        .dayInset()
    }
}

// MARK: - Shared pieces

struct PlannerSectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: () -> Trailing

    init(title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            Text(title)
                .panelKicker()
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing()
        }
        .dayInset()
        .padding(.bottom, 4)
    }
}

struct PlannerEmptyLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.dimmedText)
            .dayInset()
            .padding(.vertical, 4)
    }
}

struct PlannerAccessDeniedView: View {
    let message: LocalizedStringKey
    let privacyAnchor: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(message)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            PanelTextAction(title: "Open System Settings") {
                guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(privacyAnchor)") else { return }
                NSWorkspace.shared.open(url)
            }
        }
    }
}

struct UndoToast: View {
    @Environment(\.panelScale) private var panelScale
    let text: LocalizedStringKey
    let textWeight: Font.Weight
    let undoLabel: String
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 8 * panelScale) {
            Text(text)
                .panelFont(size: 11, weight: textWeight, transform: { $0.monospacedDigit() })
                .foregroundColor(TerminalColors.secondaryText)
            PanelTextAction(title: "Undo", role: .normal, size: .small, accessibilityLabel: undoLabel, action: undo)
        }
    }
}
