import AppKit
import SwiftUI

struct PlannerView: View {
    @AppStorage(PlannerSection.storageKey) private var section: PlannerSection = .today
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    private let store = PlannerStore.shared

    var body: some View {
        Group {
            // On cards each section draws its own head, with the switch in it.
            if cardPage == nil { classic } else { sectionView }
        }
        .task { await store.refresh() }
    }

    private var classic: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            // One row for every section, so the switch never moves when the section changes.
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                kicker
                Spacer(minLength: 0)
                DaySectionSwitch()
            }
            sectionView
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private var sectionView: some View {
        switch section {
        case .today:
            PlannerTodayView(store: store)
        case .focus:
            PlannerFocusView()
        case .notes:
            PlannerNotesView()
        }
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
            Text(FocusMasthead.kicker(sessionsToday: FocusTimer.shared.completedFocusSessionsToday)).panelKicker()
        case .notes:
            let count = PlannerNotes.wordCount(in: PlannerNotes.shared.text)
            Text(String(localized: "\(count) words", comment: "Notes kicker: live word count, pluralised by count"))
                .panelKicker()
                .monospacedDigit()
        }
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
    }
}

// MARK: - Cards

/// The head of a Day main card: the headline, and the section switch in the same place in every section.
struct DayCardHead: View {
    let title: String
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
            Text(title)
                .panelFont(size: 18, weight: .semibold, design: ThemeStore.shared.resolved.typography.headlineFollowsPack ? nil : .serif) { $0.monospacedDigit() }
                .foregroundStyle(NightPalette.ink)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            DaySectionSwitch()
        }
    }
}

struct DaySideTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .panelFont(size: 13, weight: .semibold) { $0.monospacedDigit() }
            .foregroundColor(TerminalColors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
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
        .padding(.bottom, 4)
    }
}

struct PlannerEmptyLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.dimmedText)
            .padding(.vertical, 4)
    }
}

struct PlannerAccessDeniedView: View {
    let message: LocalizedStringKey
    let privacyAnchor: String
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(message)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(privacyAnchor)") else { return }
                NSWorkspace.shared.open(url)
            } label: {
                PanelTextActionLabel(title: "Open System Settings", wraps: cardPage != nil, trailing: { EmptyView() })
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(Text("Open System Settings"))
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
