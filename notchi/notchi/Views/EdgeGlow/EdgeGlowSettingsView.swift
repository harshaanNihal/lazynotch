import SwiftUI

struct EdgeGlowSettingsView: View {
    @AppStorage(AppSettings.edgeGlowEnabledKey) private var enabled = false
    @AppStorage(AppSettings.edgeGlowOnNeedsYouKey) private var onNeedsYou = true
    @AppStorage(AppSettings.edgeGlowOnFinishedKey) private var onFinished = false
    @AppStorage(AppSettings.edgeGlowOnFailedKey) private var onFailed = false
    @AppStorage(AppSettings.edgeGlowOnlyWhenMutedKey) private var onlyWhenMuted = false
    @AppStorage(AppSettings.edgeGlowAreasKey) private var areas = EdgeGlowArea.screen
    @AppStorage(AppSettings.edgeGlowPresetKey) private var preset = EdgeGlowPreset.mood
    @AppStorage(AppSettings.edgeGlowIntensityKey) private var intensity = EdgeGlowIntensity.normal
    @AppStorage(AppSettings.edgeGlowThicknessKey) private var thickness = EdgeGlowThickness.thin
    @AppStorage(AppSettings.edgeGlowDurationKey) private var duration = EdgeGlowDuration.short
    @AppStorage(AppSettings.edgeGlowAllScreensKey) private var allScreens = false
    @State private var previewStatus = EarReadout.Status.needsYou
    @State private var previewTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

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

                areaPicker
                presetGrid
                choice("Intensity", icon: "sun.max", $intensity, name: \.label)
                choice("Thickness", icon: "lineweight", $thickness, name: \.label)
                choice("Duration", icon: "timer", $duration, name: \.label)
                choice("Screens", icon: "display.2", $allScreens, options: [false, true]) {
                    $0 ? String(localized: "All screens") : String(localized: "Notch screen")
                }
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: areas)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: preset)
        .onChange(of: areas) { schedulePreview() }
        // Presets only colour a finish, so picking one previews a finish; amber for every preset would look broken.
        .onChange(of: preset) {
            previewStatus = .done
            schedulePreview(.done)
        }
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

    /// Chips, not a segmented choice: any mix of areas can be on, and the last one can't be turned off.
    private var areaPicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "rectangle.dashed", title: "Where") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 2) {
                ForEach(EdgeGlowArea.pickerOrder, id: \.rawValue) { area in
                    let isOn = areas.contains(area)
                    let shape = RoundedRectangle(cornerRadius: themedRadius(8))
                    Button {
                        if !isOn || areas != area { areas.formSymmetricDifference(area) }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: isOn ? "checkmark" : "plus")
                                .panelIcon(size: 9)
                            Text(area.label).panelFont(size: 11, weight: .medium).lineLimit(1)
                        }
                        .foregroundColor(isOn ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        .padding(.horizontal, 8 * panelScale)
                        .frame(height: 24 * panelScale)
                        .background(shape.fill(isOn ? NightPalette.well : .clear))
                        .contentShape(shape)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(area.label)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            Text("Pick one or more.").panelFont(size: 10).foregroundColor(TerminalColors.dimmedText)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Where"))
    }

    private var presetGrid: some View {
        let palette = ThemeStore.shared.resolved.palette
        return VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "paintpalette", title: "Color") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)], spacing: 4) {
                ForEach(EdgeGlowPreset.allCases, id: \.self) { option in
                    let isSelected = option == preset
                    let shape = RoundedRectangle(cornerRadius: themedRadius(8))
                    Button { preset = option } label: {
                        HStack(spacing: 6) {
                            Text(option.label)
                                .panelFont(size: 11, weight: .medium)
                                .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.secondaryText)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            HStack(spacing: 2) {
                                ForEach(Array(option.swatches(palette).enumerated()), id: \.offset) { _, color in
                                    Circle().fill(color).frame(width: 8 * panelScale, height: 8 * panelScale)
                                }
                            }
                            .accessibilityHidden(true)
                        }
                        .padding(.horizontal, 8 * panelScale)
                        .frame(height: 26 * panelScale)
                        .background(shape.fill(isSelected ? NightPalette.well : .clear))
                        .overlay(shape.stroke(NightPalette.well, lineWidth: 1))
                        .contentShape(shape)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(option.label)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            Text("Needs you and failures keep their own colors.").panelFont(size: 10).foregroundColor(TerminalColors.dimmedText)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Color"))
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
        name: KeyPath<Option, String>
    ) -> some View where Option.AllCases == [Option] {
        choice(title, icon: icon, selection, options: Option.allCases) { $0[keyPath: name] }
    }

    private func choice<Option: Hashable>(
        _ title: LocalizedStringKey, icon: String, _ selection: Binding<Option>,
        options: [Option], name: @escaping (Option) -> String
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: icon, title: title) { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(options: options, selection: selection, name: name, title: title)
        }
    }
}
