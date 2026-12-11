import SwiftUI

struct UsageBarView: View {
    @Environment(\.panelScale) private var panelScale
    let usage: QuotaPeriod?
    let hasUnlimitedCredits: Bool
    let unlimitedLabel: String
    let isUsingExtraUsage: Bool
    let isFastMode: Bool
    let isLoading: Bool
    let error: String?
    let statusMessage: String?
    let isStale: Bool
    let recoveryAction: ClaudeUsageRecoveryAction
    let label: String
    var resetLabelPrefix: String?
    var paceKey: String? = nil
    var compact: Bool = false
    var isEnabled: Bool = AppSettings.isUsageEnabled
    var connectPrompt: LocalizedStringKey = "Click to show Claude usage"
    var onConnect: (() -> Void)?
    var onRetry: (() -> Void)?
    var onOpenDetail: (() -> Void)?
    /// The quota window's length, so the bar can mark where usage will stand at reset.
    var periodLength: TimeInterval?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var isPulsing = false

    init(
        usage: QuotaPeriod?,
        hasUnlimitedCredits: Bool = false,
        unlimitedLabel: String = String(localized: "No spending cap"),
        isUsingExtraUsage: Bool = false,
        isFastMode: Bool = false,
        isLoading: Bool,
        error: String?,
        statusMessage: String?,
        isStale: Bool,
        recoveryAction: ClaudeUsageRecoveryAction,
        label: String = String(localized: "Claude Usage"),
        resetLabelPrefix: String? = nil,
        paceKey: String? = nil,
        compact: Bool = false,
        isEnabled: Bool = AppSettings.isUsageEnabled,
        connectPrompt: LocalizedStringKey = "Click to show Claude usage",
        onConnect: (() -> Void)? = nil,
        onRetry: (() -> Void)? = nil,
        onOpenDetail: (() -> Void)? = nil,
        periodLength: TimeInterval? = nil
    ) {
        self.usage = usage
        self.hasUnlimitedCredits = hasUnlimitedCredits
        self.unlimitedLabel = unlimitedLabel
        self.isUsingExtraUsage = isUsingExtraUsage
        self.isFastMode = isFastMode
        self.isLoading = isLoading
        self.error = error
        self.statusMessage = statusMessage
        self.isStale = isStale
        self.recoveryAction = recoveryAction
        self.label = label
        self.resetLabelPrefix = resetLabelPrefix
        self.paceKey = paceKey
        self.compact = compact
        self.isEnabled = isEnabled
        self.connectPrompt = connectPrompt
        self.onConnect = onConnect
        self.onRetry = onRetry
        self.onOpenDetail = onOpenDetail
        self.periodLength = periodLength
    }

    var showsUnlimitedCredits: Bool {
        hasUnlimitedCredits && usage == nil
    }

    var unlimitedCreditsColor: Color {
        isStale ? TerminalColors.dimmedText : TerminalColors.secondaryText
    }

    var shouldShowRecoveryButton: Bool {
        switch recoveryAction {
        case .retry, .reconnect:
            return true
        case .waitForClaudeCode, .none:
            return false
        }
    }

    var recoveryActionLabel: String {
        switch recoveryAction {
        case .retry:
            return String(localized: "Retry")
        case .reconnect:
            return String(localized: "Reconnect")
        case .waitForClaudeCode:
            return String(localized: "Open Claude Code")
        case .none:
            return ""
        }
    }

    func performRecoveryAction() {
        switch recoveryAction {
        case .retry:
            onRetry?()
        case .reconnect, .waitForClaudeCode:
            onConnect?()
        case .none:
            break
        }
    }

    private var effectivePercentage: Int {
        guard let usage, !usage.isExpired else { return 0 }
        return usage.usagePercentage
    }

    var barFillPercentage: Int {
        min(max(effectivePercentage, 0), 100)
    }

    private var usageColor: Color {
        guard usage != nil else { return TerminalColors.dimmedText }
        if isStale { return TerminalColors.dimmedText }
        return TerminalColors.usageColor(forPercentUsed: effectivePercentage)
    }

    /// Fault red at 85% is 4.4:1 on a light ground, and billing is not an error; light packs use plain ink.
    private var extraUsageColor: Color {
        ChartPalette.isLight(ThemeStore.shared.resolved.palette) ? TerminalColors.primaryText : TerminalColors.red.opacity(0.85)
    }

    var shouldShowExtraUsageIndicator: Bool {
        usage != nil && isUsingExtraUsage && !isStale
    }

    var shouldShowFastModeIndicator: Bool {
        usage != nil && isFastMode && !isStale
    }

    var shouldShowConnectPlaceholder: Bool {
        !isEnabled
            && !hasUnlimitedCredits
            && usage == nil
            && !isLoading
            && error == nil
            && statusMessage == nil
            && !isStale
            && recoveryAction == .none
    }

    /// Nothing to draw yet: no quota, nothing loading, no error. An empty track would only suggest 0%.
    var hasNoUsageYet: Bool {
        !compact && usage == nil && !isLoading && error == nil && !showsUnlimitedCredits
    }

    func resetLabelText(for resetTime: String) -> String {
        if let resetLabelPrefix {
            return String(localized: "\(resetLabelPrefix) resets in \(resetTime)")
        }
        return String(localized: "Resets in \(resetTime)")
    }

    private var minutesLeftAtPace: Double? {
        guard let usage, !isStale, let paceKey else { return nil }
        return UsagePaceStore.shared.minutesLeft(key: paceKey, now: Date(), resetsAt: usage.resetDate)
    }

    var paceMark: UsageMetrics.PaceMark? {
        guard let usage, !usage.isExpired, !isStale else { return nil }
        return UsageMetrics.paceMark(
            percentUsed: barFillPercentage,
            resetDate: usage.resetDate,
            length: periodLength,
            runsOutBeforeReset: minutesLeftAtPace != nil
        )
    }

    private var paceMarkAccessibilityValue: String {
        switch paceMark {
        case .tick(let fraction): String(localized: "On pace for \(Int((fraction * 100).rounded()))% by reset")
        case .pastEnd: String(localized: "On pace to run out before reset")
        case nil: ""
        }
    }

    var body: some View {
        if shouldShowConnectPlaceholder {
            Button(action: { onConnect?() }) {
                HStack(spacing: 4) {
                    Image(systemName: "lock.shield")
                        .panelFont(size: 10)
                    Text(connectPrompt)
                        .panelFont(size: 11, weight: .medium)
                }
                .foregroundColor(TerminalColors.dimmedText)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(connectPrompt))
            .padding(.top, 3)
            .padding(.leading, 2)
            .padding(.bottom, -7)
        } else {
            connectedButton
        }
    }

    private var connectedView: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            HStack {
                if let error, usage == nil {
                    Text(error)
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.red)
                } else if showsUnlimitedCredits {
                    Text(unlimitedLabel)
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(unlimitedCreditsColor)
                        .lineLimit(1)
                } else if let usage, let resetTime = usage.formattedResetTime {
                    HStack(alignment: .center, spacing: 4) {
                        Text(resetLabelText(for: resetTime))
                            .panelFont(size: 11, weight: .medium, transform: { $0.monospacedDigit() })
                            .foregroundColor(TerminalColors.secondaryText)
                            .lineLimit(1)
                        if let statusMessage {
                            Text("· \(statusMessage)")
                                .panelFont(size: 11, weight: .medium)
                                .foregroundColor(TerminalColors.dimmedText)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        } else if let minutesLeft = minutesLeftAtPace {
                            Text("· \(Guardrails.formattedPaceText(minutesLeft: minutesLeft))")
                                .panelFont(size: 11, weight: .medium)
                                .foregroundColor(TerminalColors.secondaryText)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                    }
                } else if let statusMessage, usage != nil {
                    Text(statusMessage)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                } else {
                    Text(hasNoUsageYet ? String(localized: "\(label) shows after its first reply") : label)
                        .panelFont(size: 11, weight: .medium)
                        .foregroundColor(TerminalColors.secondaryText)
                }
                Spacer()
                if isLoading {
                    ProgressView()
                        .controlSize(.mini)
                } else {
                    HStack(alignment: .center, spacing: 6) {
                        if shouldShowFastModeIndicator {
                            Text("Fast")
                                .panelFont(size: 10, weight: .medium)
                                .foregroundColor(TerminalColors.secondaryText)
                                .lineLimit(1)
                        }
                        if shouldShowExtraUsageIndicator {
                            Text("Extra usage")
                                .panelFont(size: 10, weight: .medium)
                                .foregroundColor(extraUsageColor)
                                .lineLimit(1)
                        }
                        if onOpenDetail != nil {
                            Image(systemName: "chart.bar.xaxis")
                                .panelFont(size: 10, weight: .medium)
                                .foregroundColor(TerminalColors.secondaryText)
                        }
                        if usage != nil {
                            Text("\(effectivePercentage)%")
                                .panelFont(size: 11, weight: .semibold, transform: { $0.monospacedDigit() })
                                .foregroundColor(usageColor)
                                .contentTransition(.numericText())
                                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: effectivePercentage)
                        }
                        if shouldShowRecoveryButton {
                            recoveryButton
                        }
                    }
                    .padding(.bottom, 1)
                }
            }

            if !showsUnlimitedCredits, !hasNoUsageYet {
                progressBar
            }
        }
        .padding(.top, compact ? 0 : 5 * panelScale)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var connectedButton: some View {
        if let onOpenDetail {
            Button(action: onOpenDetail) { connectedView }
                .buttonStyle(.plain)
                .help(String(localized: "Open usage"))
                .accessibilityValue(paceMarkAccessibilityValue)
        } else {
            connectedView
        }
    }

    private var shouldPulse: Bool {
        !reduceMotion && ThemeStore.shared.resolved.motion != .still && !isAnimationPaused
    }

    private var recoveryButton: some View {
        Button(action: performRecoveryAction) {
            Image(systemName: "arrow.clockwise")
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(isStale ? TerminalColors.secondaryText : TerminalColors.red.opacity(0.8))
                .opacity(isPulsing ? 0.8 : 1.0)
                .offset(y: -1)
                .animation(isPulsing ? .easeInOut(duration: 1.4).repeatForever(autoreverses: true) : nil, value: isPulsing)
        }
        .buttonStyle(RecoveryButtonStyle())
        .help(recoveryActionLabel)
        .accessibilityLabel(recoveryActionLabel)
        .onAppear { isPulsing = shouldPulse }
        .onChange(of: shouldPulse) { _, active in isPulsing = active }
    }

    private var progressBar: some View {
        let barShape = RoundedRectangle(cornerRadius: themedRadius(2))
        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                barShape
                    .fill(NightPalette.slateDeep.opacity(0.5))

                if usage != nil {
                    barShape
                        .fill(usageColor)
                        .frame(width: geometry.size.width * Double(barFillPercentage) / 100)
                }
            }
            // An overlay, so the 8pt tick overhangs the 4pt track without growing it.
            .overlay(alignment: .leading) {
                switch paceMark {
                case .tick(let fraction):
                    Rectangle()
                        .fill(TerminalColors.secondaryText)
                        .frame(width: 1, height: 8)
                        .offset(x: geometry.size.width * fraction - 0.5)
                        .accessibilityHidden(true)
                case .pastEnd:
                    PaceHatch()
                        .stroke(TerminalColors.secondaryText, lineWidth: 1)
                        .frame(width: min(8, geometry.size.width))
                        .clipShape(barShape)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .accessibilityHidden(true)
                case nil:
                    EmptyView()
                }
            }
            .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: paceMark)
        }
        .frame(height: 4 * panelScale)
    }

}

/// Diagonal hatching for the end of a track that the current pace runs past.
private struct PaceHatch: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            x += 2.5
        }
        return path
    }
}

private struct RecoveryButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let press = Motion.press(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        configuration.label
            .scaleEffect(configuration.isPressed && press != nil ? 0.9 : 1.0)
            .animation(press, value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                }
            }
    }
}
