import SwiftUI

struct SettingsAppearanceView: View {
    @Binding var path: [SettingsScreen]
    @AppStorage(AppSettings.showSpriteWhenIdleKey) private var showSpriteWhenIdle = true
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @AppStorage(AppSettings.hideInFullscreenKey) private var hideInFullscreen = false
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = false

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

            SettingsToggleRow(icon: "pip.exit", title: "Show ears when no agent is running", isOn: showSpriteWhenIdle, action: { showSpriteWhenIdle.toggle() })

            SettingsToggleRow(icon: "arrow.triangle.branch", title: "Show Git branch & PR", isOn: showGitBranchAndPullRequest, action: { showGitBranchAndPullRequest.toggle() })

            SettingsToggleRow(icon: "eye.slash", title: "Hide in fullscreen apps", isOn: hideInFullscreen, action: { hideInFullscreen.toggle() })

            SettingsToggleRow(icon: "text.line.first.and.arrowtriangle.forward", title: "Live ears: show agent name and status beside the notch", isOn: liveEars, action: { liveEars.toggle() })

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            EdgeGlowSettingsView()

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            NotchLayoutSettingsView()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
    }
}

private struct EdgeGlowSettingsView: View {
    @AppStorage(AppSettings.edgeGlowEnabledKey) private var enabled = false
    @AppStorage(AppSettings.edgeGlowOnNeedsYouKey) private var onNeedsYou = true
    @AppStorage(AppSettings.edgeGlowOnFinishedKey) private var onFinished = false
    @AppStorage(AppSettings.edgeGlowOnFailedKey) private var onFailed = false
    @AppStorage(AppSettings.edgeGlowOnlyWhenMutedKey) private var onlyWhenMuted = false
    @AppStorage(AppSettings.edgeGlowColorModeKey) private var colorMode = EdgeGlowColorMode.mood
    @AppStorage(AppSettings.edgeGlowIntensityKey) private var intensity = EdgeGlowIntensity.normal
    @AppStorage(AppSettings.edgeGlowThicknessKey) private var thickness = EdgeGlowThickness.thin
    @AppStorage(AppSettings.edgeGlowDurationKey) private var duration = EdgeGlowDuration.short
    @AppStorage(AppSettings.edgeGlowAllScreensKey) private var allScreens = false
    @State private var previewStatus = EarReadout.Status.needsYou
    @State private var previewTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(icon: "rays", title: "Edge glow", isOn: enabled, action: {
                enabled.toggle()
                if enabled { schedulePreview() }
            })

            previewRow

            if enabled {
                SettingsToggleRow(icon: "hand.raised", title: "When an agent needs you", isOn: onNeedsYou, action: {
                    onNeedsYou.toggle()
                    if onNeedsYou { schedulePreview(.needsYou) }
                })
                SettingsToggleRow(icon: "checkmark.circle", title: "When an agent finishes", isOn: onFinished, action: {
                    onFinished.toggle()
                    if onFinished { schedulePreview(.done) }
                })
                SettingsToggleRow(icon: "exclamationmark.triangle", title: "When an agent fails", isOn: onFailed, action: {
                    onFailed.toggle()
                    if onFailed { schedulePreview(.failed) }
                })
                SettingsToggleRow(icon: "speaker.slash", title: "Only when sounds are muted", isOn: onlyWhenMuted, action: { onlyWhenMuted.toggle() })

                choice("Color", icon: "paintpalette", $colorMode, name: \.label, hint: "Needs you and failures keep their own colors.")
                choice("Intensity", icon: "sun.max", $intensity, name: \.label)
                choice("Thickness", icon: "lineweight", $thickness, name: \.label)
                choice("Duration", icon: "timer", $duration, name: \.label)
                choice("Screens", icon: "display.2", $allScreens, options: [false, true]) {
                    $0 ? String(localized: "All screens") : String(localized: "Notch screen")
                }
            }
        }
        .onChange(of: colorMode) { schedulePreview() }
        .onChange(of: intensity) { schedulePreview() }
        .onChange(of: thickness) { schedulePreview() }
        .onChange(of: duration) { schedulePreview() }
        .onChange(of: allScreens) { schedulePreview() }
        .onChange(of: previewStatus) { schedulePreview() }
    }

    private var previewRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "play.circle", title: "Preview as") {
                PanelPillButton(title: "Preview", systemImage: "play.fill") { schedulePreview(delay: 0) }
            }
            .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: [EarReadout.Status.needsYou, .done, .failed],
                selection: $previewStatus,
                name: {
                    switch $0 {
                    case .needsYou: String(localized: "Needs you")
                    case .done: String(localized: "Finished")
                    case .failed: String(localized: "Failed")
                    }
                },
                title: "Preview as"
            )
        }
    }

    /// Debounced so dragging through segments plays once; a newer change cancels the pending one.
    private func schedulePreview(_ status: EarReadout.Status? = nil, delay: Double = 0.35) {
        previewTask?.cancel()
        let status = status ?? previewStatus
        previewTask = Task { @MainActor in
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            EdgeGlowController.shared.preview(status)
        }
    }

    private func choice<Option: Hashable & CaseIterable>(
        _ title: LocalizedStringKey, icon: String, _ selection: Binding<Option>,
        name: KeyPath<Option, String>, hint: LocalizedStringKey? = nil
    ) -> some View where Option.AllCases == [Option] {
        choice(title, icon: icon, selection, options: Option.allCases, hint: hint) { $0[keyPath: name] }
    }

    private func choice<Option: Hashable>(
        _ title: LocalizedStringKey, icon: String, _ selection: Binding<Option>,
        options: [Option], hint: LocalizedStringKey? = nil, name: @escaping (Option) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: icon, title: title) { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(options: options, selection: selection, name: name, title: title, hint: hint)
        }
    }
}

private struct NotchlessShapeSettingsView: View {
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "capsule", title: "On screens without a notch") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: [false, true],
                selection: Binding(get: { usePill }, set: { usePill = $0 }),
                name: { $0 ? String(localized: "Pill") : String(localized: "Notch") },
                title: "On screens without a notch"
            )
        }
    }
}

private struct PanelSizeSettingsView: View {
    @AppStorage(AppSettings.expandedPanelScaleKey) private var scaleRaw = ExpandedPanelScale.automatic.rawValue

    private var scale: ExpandedPanelScale { ExpandedPanelScale(rawValue: scaleRaw) ?? .automatic }

    private var automaticName: String {
        ExpandedPanelScale.automatic.resolved(visibleScreenHeight: NotchPanelManager.shared.visibleScreenHeight).displayName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "arrow.up.left.and.arrow.down.right", title: "Panel size") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: ExpandedPanelScale.allCases,
                selection: Binding(get: { scale }, set: { AppSettings.expandedPanelScale = $0 }),
                name: { $0.displayName },
                title: "Panel size",
                hint: "Automatic picks \(automaticName) on this screen."
            )
        }
    }
}

private struct MainUsageBarSettingsView: View {
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var periodRaw = MainUsageBarPeriod.session.rawValue

    private var period: MainUsageBarPeriod { AppSettings.mainUsageBarPeriod(fromRaw: periodRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "chart.bar.xaxis", title: "Main usage bar") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: MainUsageBarPeriod.allCases,
                selection: Binding(get: { period }, set: { AppSettings.mainUsageBarPeriod = $0 }),
                name: { $0.displayName },
                title: "Main usage bar"
            )
        }
    }
}

private struct NotchLayoutSettingsView: View {
    private enum Side { case left, right }

    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.ring.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.latest.rawValue
    @State private var isLeftExpanded = false
    @State private var isRightExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .ring }
    private var right: NotchSlotContent { NotchSlotContent(rawValue: rightRaw) ?? .latest }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            sideRow(.left, icon: "rectangle.lefthalf.filled", title: "Notch left", isExpanded: $isLeftExpanded)
            sideRow(.right, icon: "rectangle.righthalf.filled", title: "Notch right", isExpanded: $isRightExpanded)
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isLeftExpanded)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isRightExpanded)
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
