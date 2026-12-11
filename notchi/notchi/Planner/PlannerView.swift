import AppKit
import SwiftUI

struct PlannerView: View {
    @AppStorage(PlannerSection.storageKey) private var section: PlannerSection = .today
    @Environment(\.panelScale) private var panelScale

    private let store = PlannerStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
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
}

/// Day's section switch: compact options at the right end of each section's masthead row, ⌘1/2/3 from anywhere on Day.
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

/// A Day section's masthead row: optional kicker and serif headline on the left, the section switch on the right.
struct DayMasthead<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
            DaySectionSwitch()
        }
        .padding(.horizontal, 6)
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
        .padding(.horizontal, 6)
        .padding(.bottom, 4)
    }
}

struct PlannerEmptyLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.dimmedText)
            .padding(.horizontal, 6)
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
