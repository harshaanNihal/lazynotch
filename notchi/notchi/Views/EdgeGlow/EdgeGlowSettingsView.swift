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

    private var childInset: CGFloat { SettingsRowView<EmptyView>.titleInset(panelScale: panelScale) }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(icon: "rays", title: "Edge glow", isOn: enabled, action: {
                enabled.toggle()
                if enabled { schedulePreview() }
            })

            if enabled {
                SettingsToggleRow(icon: "hand.raised", title: "When an agent needs you", isOn: onNeedsYou, action: {
                    onNeedsYou.toggle()
                    if onNeedsYou { schedulePreview(.needsYou) }
                })
                .padding(.leading, childInset)
                SettingsToggleRow(icon: "checkmark.circle", title: "When an agent finishes", isOn: onFinished, action: {
                    onFinished.toggle()
                    if onFinished { schedulePreview(.done) }
                })
                .padding(.leading, childInset)
                SettingsToggleRow(icon: "exclamationmark.triangle", title: "When an agent fails", isOn: onFailed, action: {
                    onFailed.toggle()
                    if onFailed { schedulePreview(.failed) }
                })
                .padding(.leading, childInset)
                SettingsToggleRow(icon: "speaker.slash", title: "Only when sounds are muted", isOn: onlyWhenMuted, action: { onlyWhenMuted.toggle() })
                    .padding(.leading, childInset)

                areaPicker
                presetGrid
                SettingsChoiceRow("Intensity", icon: "sun.max", $intensity, name: \.label)
                    .padding(.leading, childInset)
                SettingsChoiceRow("Thickness", icon: "lineweight", $thickness, name: \.label)
                    .padding(.leading, childInset)
                SettingsChoiceRow("Duration", icon: "timer", $duration, name: \.label)
                    .padding(.leading, childInset)
                SettingsChoiceRow(title: "Screens", icon: "display.2", selection: $allScreens, options: [false, true]) {
                    $0 ? String(localized: "All screens") : String(localized: "Notch screen")
                }
                .padding(.leading, childInset)
                previewRow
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
                PanelTextAction(title: "Preview", icon: "play.fill", role: .quiet) { schedulePreview(delay: 0) }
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
                    case .quiet: ""  // not a glow choice
                    }
                },
                title: "Preview as"
            )
            .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
        }
    }

    /// Several areas can be on at once, so these are text toggles, not a segmented choice; the last one can't be turned off.
    private var areaPicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "rectangle.dashed", title: "Where") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 12 * panelScale) {
                ForEach(EdgeGlowArea.pickerOrder, id: \.rawValue) { area in
                    let isOn = areas.contains(area)
                    PanelTextAction(
                        title: LocalizedStringKey(area.label),
                        icon: isOn ? "checkmark" : "plus",
                        role: isOn ? .normal : .quiet,
                        size: .small
                    ) {
                        if !isOn || areas != area { areas.formSymmetricDifference(area) }
                    }
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                }
            }
            .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
            SettingsHint("Pick one or more.")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Where"))
    }

    /// Single choice as text rows, each with its swatches; the selected one is ink plus a filled radio mark.
    private var presetGrid: some View {
        let palette = ThemeStore.shared.resolved.palette
        return VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "paintpalette", title: "Colour") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(
                columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                alignment: .leading,
                spacing: 4 * panelScale
            ) {
                ForEach(EdgeGlowPreset.allCases, id: \.self) { option in
                    let isSelected = option == preset
                    PanelTextAction(
                        title: LocalizedStringKey(option.label),
                        icon: isSelected ? "circle.inset.filled" : "circle",
                        role: isSelected ? .normal : .quiet,
                        size: .small,
                        trailing: {
                            HStack(spacing: 2) {
                                ForEach(Array(option.swatches(palette).enumerated()), id: \.offset) { _, color in
                                    Circle().fill(color).frame(width: 8 * panelScale, height: 8 * panelScale)
                                        .overlay { if let ring = palette.avatarRing { Circle().strokeBorder(ring, lineWidth: 1) } }
                                }
                            }
                            .accessibilityHidden(true)
                        },
                        action: { preset = option }
                    )
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
            SettingsHint("Needs you and failures keep their own colours.")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Colour"))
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
}
