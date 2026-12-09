import SwiftUI

extension NotchContentView {
    static func collapsedRingProvider(
        spriteSession: SessionData?,
        effectiveSession: SessionData?,
        lastUsedProvider: AgentProvider
    ) -> AgentProvider {
        (spriteSession ?? effectiveSession)?.provider ?? lastUsedProvider
    }

    static func collapsedRingUsage(
        provider: AgentProvider,
        claudeUsage: QuotaPeriod?,
        codexSessionUsage: QuotaPeriod?,
        codexWeeklyUsage: QuotaPeriod?,
        devinDailyUsage: QuotaPeriod? = nil,
        devinWeeklyUsage: QuotaPeriod? = nil
    ) -> QuotaPeriod? {
        switch provider {
        case .claude: claudeUsage
        case .codex: codexSessionUsage ?? codexWeeklyUsage
        case .devin: devinDailyUsage ?? devinWeeklyUsage
        }
    }

    static func collapsedRingPercentage(
        isUsageEnabled: Bool,
        provider: AgentProvider,
        claudeUsage: QuotaPeriod?,
        codexSessionUsage: QuotaPeriod?,
        codexWeeklyUsage: QuotaPeriod?,
        devinDailyUsage: QuotaPeriod? = nil,
        devinWeeklyUsage: QuotaPeriod? = nil
    ) -> Int? {
        guard isUsageEnabled else { return nil }
        return collapsedRingUsage(
            provider: provider,
            claudeUsage: claudeUsage,
            codexSessionUsage: codexSessionUsage,
            codexWeeklyUsage: codexWeeklyUsage,
            devinDailyUsage: devinDailyUsage,
            devinWeeklyUsage: devinWeeklyUsage
        )?.usagePercentage
    }

    enum CollapsedRingContent: Equatable {
        case percentage(Int)
        case unlimited
    }

    static func collapsedRingContent(
        isUsageEnabled: Bool,
        provider: AgentProvider,
        claudeUsage: QuotaPeriod?,
        codexSessionUsage: QuotaPeriod?,
        codexWeeklyUsage: QuotaPeriod?,
        codexHasUnlimitedCredits: Bool,
        devinDailyUsage: QuotaPeriod? = nil,
        devinWeeklyUsage: QuotaPeriod? = nil,
        devinHasNoQuota: Bool = false
    ) -> CollapsedRingContent? {
        guard isUsageEnabled else { return nil }
        if let percentage = collapsedRingPercentage(
            isUsageEnabled: isUsageEnabled,
            provider: provider,
            claudeUsage: claudeUsage,
            codexSessionUsage: codexSessionUsage,
            codexWeeklyUsage: codexWeeklyUsage,
            devinDailyUsage: devinDailyUsage,
            devinWeeklyUsage: devinWeeklyUsage
        ) {
            return .percentage(percentage)
        }
        let hasCodexQuota = codexSessionUsage != nil || codexWeeklyUsage != nil
        switch provider {
        case .codex: return codexHasUnlimitedCredits && !hasCodexQuota ? .unlimited : nil
        case .devin: return devinHasNoQuota ? .unlimited : nil
        case .claude: return nil
        }
    }
}

/// One quota window of one provider, as the closed-notch ring and the Usage limits strip compare them.
struct UsageWindow: Equatable {
    enum Source: Hashable {
        case provider(AgentProvider)
        case antigravity

        var displayName: String {
            switch self {
            case .provider(let provider): provider.displayName
            case .antigravity: "Antigravity"
            }
        }

        var dotColor: Color {
            switch self {
            case .provider(let provider): provider.accentColor
            case .antigravity: TerminalColors.antigravityAccent
            }
        }
    }

    let source: Source
    let title: String
    let isWeekly: Bool
    let period: QuotaPeriod
    let isStale: Bool

    var percentage: Int { period.usagePercentage }

    /// "Claude weekly", "Codex session".
    var name: String {
        String(localized: "\(source.displayName) \(title.lowercased(with: .autoupdatingCurrent))", comment: "A quota window's name: provider, then the period in lower case, for example Claude weekly.")
    }

    /// "Claude weekly · 95% · resets Fri 11:09 · in 2d"
    func tooltip(now: Date = Date()) -> String {
        [name, "\(percentage)%", Self.resetClause(period, now: now)].compactMap { $0 }.joined(separator: " · ")
    }

    /// "resets 11:09 · in 2h" within a day, "resets Fri 11:09 · in 2d 4h" beyond it.
    static func resetClause(_ period: QuotaPeriod, now: Date = Date()) -> String? {
        guard let date = period.resetDate, date > now, let relative = period.formattedResetTime else { return nil }
        let clock = date.timeIntervalSince(now) < 24 * 3600
            ? date.formatted(.dateTime.hour().minute())
            : date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        return String(localized: "resets \(clock) · in \(relative)")
    }

    /// The fullest window that isn't stale. A tie goes to `preferring`'s provider.
    static func tightest(_ windows: [UsageWindow], preferring: AgentProvider) -> UsageWindow? {
        let fresh = windows.filter { !$0.isStale }
        guard let top = fresh.map(\.percentage).max() else { return nil }
        let tied = fresh.filter { $0.percentage == top }
        return tied.first { $0.source == .provider(preferring) } ?? tied.first
    }

    /// Every window the services hold. A disabled or empty service contributes nothing.
    @MainActor
    static func all(
        claude: [ClaudeUsageService],
        codex: CodexUsageService?,
        devin: DevinUsageService?,
        antigravity: AntigravityUsageStore?
    ) -> [UsageWindow] {
        var windows: [UsageWindow] = []
        func add(_ source: Source, _ title: String, weekly: Bool, _ period: QuotaPeriod?, stale: Bool) {
            guard let period else { return }
            windows.append(UsageWindow(source: source, title: title, isWeekly: weekly, period: period, isStale: stale))
        }
        for service in claude {
            add(.provider(.claude), String(localized: "Session"), weekly: false, service.currentUsage, stale: service.isUsageStale)
            add(.provider(.claude), String(localized: "Weekly"), weekly: true, service.currentWeeklyUsage, stale: service.isWeeklyUsageHeldOver)
            add(.provider(.claude), service.currentModelUsageName ?? String(localized: "Model"), weekly: true,
                service.currentModelUsage, stale: service.isWeeklyUsageHeldOver)
        }
        if let codex, codex.isUsageEnabled {
            add(.provider(.codex), String(localized: "Session"), weekly: false, codex.currentUsage, stale: codex.isUsageStale)
            add(.provider(.codex), String(localized: "Weekly"), weekly: true, codex.currentWeeklyUsage, stale: codex.isUsageStale)
        }
        if let devin {
            add(.provider(.devin), String(localized: "Daily"), weekly: false, devin.currentUsage, stale: devin.isUsageStale)
            add(.provider(.devin), String(localized: "Weekly"), weekly: true, devin.currentWeeklyUsage, stale: devin.isUsageStale)
        }
        for window in antigravity?.status?.quotas ?? [] {
            let expired = window.period.resetDate.map { $0 <= Date() } ?? false
            add(.antigravity, window.title, weekly: window.name.contains("weekly") || window.name.contains("7d"),
                window.period, stale: expired)
        }
        return windows
    }
}

/// Roll call: resting the pointer on the closed notch slides the rest of the fleet out from behind the lead
/// creature as small dots in mood colour, needs-you first.
struct RollCallDots: View {
    let moods: [PetMood]
    let isShown: Bool
    /// +1 slides the dots right, -1 left: always toward the notch, away from the screen edge.
    let direction: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let dotSize: CGFloat = 6
    static let pitch: CGFloat = 10
    static let maxDots = 3

    /// Needs-you first, then the rest in their given order, capped to what fits beside the creature.
    static func ordered(_ moods: [PetMood]) -> [PetMood] {
        Array((moods.filter { $0 == .needsYou } + moods.filter { $0 != .needsYou }).prefix(maxDots))
    }

    var body: some View {
        let motion = ThemeStore.shared.resolved.motion
        let palette = ThemeStore.shared.resolved.palette
        // Reduce Motion fades in place; Still appears at once; otherwise the dots spring out one after another.
        let slides = !reduceMotion && motion != .still
        ZStack {
            ForEach(Array(Self.ordered(moods).enumerated()), id: \.offset) { index, mood in
            Circle()
                .fill(mood.bandColor(in: palette))
                .frame(width: Self.dotSize, height: Self.dotSize)
                .offset(x: direction * Self.pitch * CGFloat(index + 1) * (slides && !isShown ? 0 : 1))
                .opacity(isShown ? 1 : 0)
                .animation(animation(slides: slides, index: index, motion: motion), value: isShown)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func animation(slides: Bool, index: Int, motion: MotionStyle) -> Animation? {
        if motion == .still { return nil }
        if !slides { return .easeInOut(duration: 0.15) }
        return Motion.pop(motion, reduceMotion: false)?.delay(0.04 * Double(index))
    }
}
