import SwiftUI

struct SettingsAppearanceView: View {
    @Binding var path: [SettingsScreen]
    @AppStorage(AppSettings.showSpriteWhenIdleKey) private var showSpriteWhenIdle = true
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @AppStorage(AppSettings.edgeFlashEnabledKey) private var edgeFlashEnabled = false
    @AppStorage(AppSettings.hideInFullscreenKey) private var hideInFullscreen = false

    init(path: Binding<[SettingsScreen]> = .constant([])) {
        _path = path
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            Button(action: { path.append(.themes) }) {
                SettingsRowView(icon: "swatchpalette", title: "Theme") {
                    HStack(spacing: 6) {
                        Text(verbatim: ThemeStore.shared.currentPack.displayName)
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                        Image(systemName: "chevron.right")
                            .panelFont(size: 9, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Theme"))
            .accessibilityValue(ThemeStore.shared.currentPack.displayName)

            PanelSizeSettingsView()

            MainUsageBarSettingsView()

            NotchlessShapeSettingsView()

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            Button(action: { showSpriteWhenIdle.toggle() }) {
                SettingsRowView(icon: "pip.exit", title: "Show ears when no agent is running") {
                    ToggleSwitch(isOn: showSpriteWhenIdle)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Show ears when no agent is running"))
            .accessibilityValue(showSpriteWhenIdle ? String(localized: "On") : String(localized: "Off"))

            Button(action: { showGitBranchAndPullRequest.toggle() }) {
                SettingsRowView(icon: "arrow.triangle.branch", title: "Show Git branch & PR") {
                    ToggleSwitch(isOn: showGitBranchAndPullRequest)
                }
            }
            .buttonStyle(.plain)

            Button(action: { edgeFlashEnabled.toggle() }) {
                SettingsRowView(icon: "bolt", title: "Flash the screen edge") {
                    ToggleSwitch(isOn: edgeFlashEnabled)
                }
            }
            .buttonStyle(.plain)

            Button(action: { hideInFullscreen.toggle() }) {
                SettingsRowView(icon: "eye.slash", title: "Hide in fullscreen apps") {
                    ToggleSwitch(isOn: hideInFullscreen)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Hide in fullscreen apps"))
            .accessibilityValue(hideInFullscreen ? String(localized: "On") : String(localized: "Off"))

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            NotchLayoutSettingsView()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
    }
}

private struct NotchlessShapeSettingsView: View {
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false
    @State private var isExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "capsule",
                title: "On screens without a notch",
                value: usePill ? String(localized: "Pill") : String(localized: "Notch"),
                isExpanded: isExpanded
            ) {
                isExpanded.toggle()
            }
            .accessibilityLabel(String(localized: "On screens without a notch"))
            .accessibilityValue(usePill ? String(localized: "Pill") : String(localized: "Notch"))

            if isExpanded {
                SettingsPicker(rowCount: 2) {
                    SettingsPickerOption(title: String(localized: "Notch"), isSelected: !usePill) {
                        usePill = false
                        isExpanded = false
                    }
                    SettingsPickerOption(title: String(localized: "Pill"), isSelected: usePill) {
                        usePill = true
                        isExpanded = false
                    }
                }
            }
        }
        .animation(.spring(response: 0.3), value: isExpanded)
    }
}

private struct PanelSizeSettingsView: View {
    @AppStorage(AppSettings.expandedPanelScaleKey) private var scaleRaw = ExpandedPanelScale.automatic.rawValue
    @State private var isExpanded = false

    private var scale: ExpandedPanelScale { ExpandedPanelScale(rawValue: scaleRaw) ?? .automatic }

    private func resolvedName(for option: ExpandedPanelScale) -> String {
        option.resolved(visibleScreenHeight: NotchPanelManager.shared.visibleScreenHeight).displayName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "arrow.up.left.and.arrow.down.right",
                title: "Panel size",
                value: scale.displayName,
                isExpanded: isExpanded
            ) {
                isExpanded.toggle()
            }

            if isExpanded {
                SettingsPicker(rowCount: ExpandedPanelScale.allCases.count) {
                    ForEach(ExpandedPanelScale.allCases) { option in
                        SettingsPickerOption(
                            title: option.displayName,
                            isSelected: scale == option,
                            hint: option == .automatic ? resolvedName(for: option) : nil
                        ) {
                            AppSettings.expandedPanelScale = option
                            isExpanded = false
                        }
                    }
                }
            }
        }
        .animation(.spring(response: 0.3), value: isExpanded)
    }
}

private struct MainUsageBarSettingsView: View {
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var periodRaw = MainUsageBarPeriod.session.rawValue
    @State private var isExpanded = false

    private var period: MainUsageBarPeriod { AppSettings.mainUsageBarPeriod(fromRaw: periodRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "chart.bar.xaxis",
                title: "Main usage bar",
                value: period.displayName,
                isExpanded: isExpanded
            ) {
                isExpanded.toggle()
            }

            if isExpanded {
                SettingsPicker(rowCount: MainUsageBarPeriod.allCases.count) {
                    ForEach(MainUsageBarPeriod.allCases) { option in
                        SettingsPickerOption(title: option.displayName, isSelected: period == option) {
                            AppSettings.mainUsageBarPeriod = option
                            isExpanded = false
                        }
                    }
                }
            }
        }
        .animation(.spring(response: 0.3), value: isExpanded)
    }
}

private struct NotchLayoutSettingsView: View {
    private enum Side { case left, right }

    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.ring.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.latest.rawValue
    @State private var isLeftExpanded = false
    @State private var isRightExpanded = false

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .ring }
    private var right: NotchSlotContent { NotchSlotContent(rawValue: rightRaw) ?? .latest }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            sideRow(.left, icon: "rectangle.lefthalf.filled", title: "Notch left", isExpanded: $isLeftExpanded)
            sideRow(.right, icon: "rectangle.righthalf.filled", title: "Notch right", isExpanded: $isRightExpanded)
        }
        .animation(.spring(response: 0.3), value: isLeftExpanded)
        .animation(.spring(response: 0.3), value: isRightExpanded)
    }

    @ViewBuilder
    private func sideRow(_ side: Side, icon: String, title: LocalizedStringKey, isExpanded: Binding<Bool>) -> some View {
        let selection = side == .left ? left : right
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: icon,
                title: title,
                value: selection.displayName,
                isExpanded: isExpanded.wrappedValue
            ) {
                isExpanded.wrappedValue.toggle()
            }

            if isExpanded.wrappedValue {
                picker(side)
            }
        }
    }

    private func picker(_ side: Side) -> some View {
        SettingsPicker(rowCount: NotchSlotContent.allCases.count) {
            ForEach(NotchSlotContent.allCases) { option in
                optionRow(side, option: option)
            }
        }
    }

    private func optionRow(_ side: Side, option: NotchSlotContent) -> some View {
        let selection = side == .left ? left : right
        let other = side == .left ? right : left
        let isSelected = selection == option
        return SettingsPickerOption(
            title: option.displayName,
            isSelected: isSelected,
            hint: pickHint(option: option, isSelected: isSelected, other: other)
        ) {
            select(option, for: side)
        }
    }

    private func pickHint(option: NotchSlotContent, isSelected: Bool, other: NotchSlotContent) -> String? {
        guard !isSelected else { return nil }
        if option == other, other != .nothing { return String(localized: "Swap") }
        if NotchSlotContent.conflict(option, other) { return String(localized: "Replace") }
        return nil
    }

    private func select(_ option: NotchSlotContent, for side: Side) {
        switch side {
        case .left:
            AppSettings.notchLeftContent = option
            isLeftExpanded = false
        case .right:
            AppSettings.notchRightContent = option
            isRightExpanded = false
        }
    }

}
