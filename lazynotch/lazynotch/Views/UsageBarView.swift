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
    var onReload: (() -> Void)?
    var onOpenDetail: (() -> Void)?
    /// The quota window's length, so the bar can mark where usage will stand at reset.
    var periodLength: TimeInterval?

    private static let reloadButtonFadeDuration = 0.15

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isHovering = false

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
        onReload: (() -> Void)? = nil,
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
        self.onReload = onReload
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

    /// Takes the recovery button's place while nothing is wrong: usage that loads fine can still be
    /// another login's, and only the user knows they switched. Shown on hover, since a switch is rare.
    var isReloadAvailable: Bool {
        onReload != nil && recoveryAction == .none
    }

    var recoveryActionLabel: String {
        UsageRecoveryButton.label(for: recoveryAction)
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
                        .panelIcon(size: 10)
                    Text(connectPrompt)
                        .panelFont(size: 11, weight: .medium)
                }
                .foregroundColor(TerminalColors.dimmedText)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(Text(connectPrompt))
            .padding(.top, 3)
            .padding(.leading, 2)
            .padding(.bottom, -7)
        } else if shouldShowRecoveryButton {
            // A sibling of the open-detail button, not nested inside it, so each keeps its own hit target.
            HStack(alignment: .top, spacing: 0) {
                connectedButton
                recoveryButton
                    .padding(.top, compact ? -5 : 0)
            }
        } else if isReloadAvailable {
            HStack(alignment: .top, spacing: 0) {
                connectedButton
                if isHovering {
                    reloadButton
                        .padding(.top, compact ? -5 : 0)
                        .transition(.opacity)
                }
            }
            .onHover { hovering in
                withAnimation(.easeInOut(duration: Self.reloadButtonFadeDuration)) { isHovering = hovering }
            }
            // The button only appears on hover, so keyboard and VoiceOver users reach reload from here.
            .accessibilityActions {
                Button(String(localized: "Reload usage")) { onReload?() }
            }
        } else {
            connectedButton
        }
    }

    /// The reset line as whole clauses, in drop order: the urgent note, the reset time, the pace note.
    /// `clauses` 1 keeps the note when there is one (else the reset time); 2 adds the reset time; 3 adds pace.
    @ViewBuilder
    private func resetLine(resetTime: String, clauses: Int) -> some View {
        HStack(alignment: .center, spacing: 4) {
            if let statusMessage {
                // The trailing dot only joins a reset clause that follows; alone, the note may truncate as a last resort.
                Text(clauses >= 2 ? "\(statusMessage) ·" : statusMessage)
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .fixedSize(horizontal: clauses >= 2, vertical: false)
            }
            if clauses >= 2 || statusMessage == nil {
                PanelDataText(text: resetLabelText(for: resetTime), size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            if clauses >= 3, statusMessage == nil, let minutesLeft = minutesLeftAtPace {
                Text("· \(Guardrails.formattedPaceText(minutesLeft: minutesLeft))")
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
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
                    // Never cut inside a value: when the whole line doesn't fit, whole clauses drop from the end.
                    ViewThatFits(in: .horizontal) {
                        resetLine(resetTime: resetTime, clauses: 3)
                        resetLine(resetTime: resetTime, clauses: 2)
                        resetLine(resetTime: resetTime, clauses: 1)
                    }
                } else if let statusMessage, usage != nil {
                    Text(statusMessage)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                } else {
                    Text(hasNoUsageYet ? String(localized: "\(label) appears after the first reply") : label)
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
                                .panelIcon(size: 10, weight: .medium)
                                .foregroundColor(TerminalColors.secondaryText)
                        }
                        if usage != nil {
                            Text("\(effectivePercentage)%")
                                .panelFont(size: 11, weight: .semibold, tabular: true)
                                .foregroundColor(usageColor)
                                .contentTransition(.numericText())
                                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: effectivePercentage)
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
                .buttonStyle(PressableButtonStyle())
                .help(String(localized: "Open usage"))
                .accessibilityValue(paceMarkAccessibilityValue)
        } else {
            connectedView
        }
    }

    private var recoveryButton: some View {
        UsageRecoveryButton(action: recoveryAction, isStale: isStale, perform: performRecoveryAction)
    }

    private var reloadButton: some View {
        Button(action: { onReload?() }) {
            Image(systemName: "arrow.clockwise")
                .panelIcon(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
        }
        .buttonStyle(PressableButtonStyle())
        .help(String(localized: "Reload usage"))
        .accessibilityLabel(String(localized: "Reload usage"))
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

/// The footer's recovery button (Retry, Reconnect), shared with the usage page.
struct UsageRecoveryButton: View {
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var isPulsing = false

    let action: ClaudeUsageRecoveryAction
    let isStale: Bool
    let perform: () -> Void

    static func label(for action: ClaudeUsageRecoveryAction) -> String {
        switch action {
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

    private var shouldPulse: Bool {
        !Motion.holds(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused)
    }

    var body: some View {
        Button(action: perform) {
            Image(systemName: "arrow.clockwise")
                .panelIcon(size: 11, weight: .semibold)
                .foregroundColor(isStale ? TerminalColors.secondaryText : TerminalColors.red)
                .opacity(isPulsing ? 0.8 : 1.0)
                .frame(minWidth: 24 * panelScale, minHeight: 24 * panelScale)
                .contentShape(Rectangle())
                .animation(isPulsing ? .easeInOut(duration: 1.4).repeatForever(autoreverses: true) : nil, value: isPulsing)
        }
        .buttonStyle(PressableButtonStyle())
        .help(Self.label(for: action))
        .accessibilityLabel(Self.label(for: action))
        .onAppear { isPulsing = shouldPulse }
        .onChange(of: shouldPulse) { _, active in isPulsing = active }
    }
}
