import SwiftUI

/// The open panel in miniature, in whichever window the theme uses, with sample agents. Drawn only from the theme it is given
/// and the mascot picks, so a hovered part shows before it is chosen.
struct ThemeStage: View {
    let theme: ResolvedTheme
    static let height: CGFloat = 126
    /// Every window is drawn at its real size and scaled by the same amount, so a wider one is seen to be wider. The widest just fits
    /// a settings card at Normal and Expanded.
    private static let scale: CGFloat = 0.4
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var palette: ThemePalette { theme.palette }
    private var size: CGSize {
        CGSize(width: theme.size.width, height: theme.layout == .standard ? 276 : 256)
    }

    var body: some View {
        let k = Self.scale * panelScale
        let window = UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous)
        VStack(spacing: 0) {
            Color.clear.frame(height: 40)
            home.padding(.horizontal, 24).padding(.top, 14)
            Spacer(minLength: 0)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .background(PanelGround(theme: theme, bandHeight: 40))
        .clipShape(window)
        .scaleEffect(k, anchor: .top)
        .frame(width: size.width * k, height: size.height * k, alignment: .top)
        .frame(maxWidth: .infinity)
        .frame(height: Self.height * panelScale, alignment: .top)
        .background(NightPalette.slateDeep.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous))
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: theme.layout)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: theme.size)
        .environment(\.isAnimationPaused, theme.motion == .still || reduceMotion)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Preview"))
    }

    @ViewBuilder
    private var home: some View {
        switch theme.layout {
        case .standard: classic
        case .focusCard: focus
        case .moment: moment
        }
    }

    // MARK: The three windows

    private var classic: some View {
        VStack(alignment: .leading, spacing: 0) {
            headline("1 agent needs you", size: 28).foregroundColor(palette.needsYouInk)
            HStack(alignment: .bottom) {
                ForEach(Self.agents.prefix(3)) { agent in
                    pet(agent, size: agent.mood == .idle ? 30 : 42).frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 22)
            .padding(.bottom, 6)
            ForEach(Self.agents.prefix(3)) { agent in
                HStack(spacing: 10) {
                    text(agent.name, weight: .semibold)
                    Spacer()
                    status(agent)
                }
                .padding(.vertical, 3)
            }
        }
    }

    private var focus: some View {
        HStack(alignment: .top, spacing: 14) {
            card(height: 172) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 16) {
                        pet(Self.agents[0], size: 48)
                        title
                    }
                    .padding(.bottom, 8)
                    task
                }
            }
            if theme.size != .normal { VStack(spacing: 8) {
                ForEach(Self.agents) { agent in
                    card(height: 37, inset: 10) {
                        HStack(spacing: 10) {
                            pet(agent, size: 20)
                            text(agent.name, weight: .semibold)
                        }
                    }
                }
            }
            .frame(width: 176) }
        }
    }

    private var moment: some View {
        HStack(alignment: .top, spacing: 14) {
            card(height: 178) {
                HStack(alignment: .top, spacing: 22) {
                    pet(Self.agents[0], size: 70).padding(.top, 10)
                    VStack(alignment: .leading, spacing: 7) {
                        title.padding(.bottom, 8)
                        task
                    }
                    Spacer(minLength: 0)
                    if theme.size == .large { VStack(spacing: 14) { ForEach(Self.agents.dropFirst()) { pet($0, size: 28) } }.padding(.top, 10) }
                }
            }
            if theme.size != .normal { card(height: 178) {
                VStack(alignment: .leading, spacing: 9) {
                    text("Limits", weight: .semibold)
                    limit("Session", 0.38)
                    limit("Weekly", 0.64)
                }
            }
            .frame(width: theme.size == .large ? 210 : 172) }
        }
    }

    // MARK: Pieces

    private struct Agent: Identifiable {
        let name: String
        let provider: AgentProvider
        let mood: PetMood
        let word: String
        let color: (ThemePalette) -> Color
        var id: String { name }
    }

    /// Sample names, like the cards' "Refactor auth flow": never translated, never the user's own.
    private static let agents = [
        Agent(name: "web-app", provider: .claude, mood: .working, word: PetMood.working.label, color: { $0.aliveInk }),
        Agent(name: "api", provider: .codex, mood: .needsYou, word: PetMood.needsYou.label, color: { $0.needsYouInk }),
        Agent(name: "docs", provider: .cursor, mood: .idle, word: PetMood.idle.label, color: { $0.inkSecondary }),
        Agent(name: "billing", provider: .devin, mood: .idle, word: PetMood.idle.label, color: { $0.inkSecondary }),
    ]

    private func pet(_ agent: Agent, size: CGFloat) -> some View {
        GlowPet(mood: agent.mood, size: size, theme: Extensions.themed(theme, for: agent.provider), label: "A")
    }

    private func text(_ text: String, size: CGFloat = 17, weight: Font.Weight = .regular) -> some View {
        Text(verbatim: text).font(theme.typography.font(size: size, weight: weight)).foregroundColor(palette.inkPrimary).lineLimit(1)
    }

    private func headline(_ text: String, size: CGFloat) -> Text {
        Text(verbatim: text).font(theme.typography.font(size: size, weight: .semibold, design: theme.typography.headlineFollowsPack ? nil : .serif))
    }

    private func status(_ agent: Agent) -> some View {
        Text(verbatim: agent.word).font(theme.typography.font(size: 16, weight: .medium)).foregroundColor(agent.color(palette)).lineLimit(1)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            headline(Self.agents[0].name, size: 24).foregroundColor(palette.inkPrimary)
            status(Self.agents[0])
        }
    }

    @ViewBuilder
    private var task: some View {
        text("Tidy the sign-in page")
        Text(verbatim: "Editing SignInView.swift").font(theme.typography.font(size: 16)).foregroundColor(palette.inkSecondary).lineLimit(1)
    }

    private func limit(_ name: String, _ used: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                text(name, size: 15)
                Spacer()
                text("\(Int(used * 100))%", size: 15, weight: .semibold)
            }
            GeometryReader { proxy in
                Capsule().fill(palette.inkDim.opacity(0.35))
                Capsule().fill(palette.aliveInk).frame(width: proxy.size.width * used)
            }
            .frame(height: 8)
        }
    }

    private func card(height: CGFloat, inset: CGFloat = 18, @ViewBuilder content: () -> some View) -> some View {
        let isChip = inset < 18
        let radius = theme.look.radius(theme.corners.radius(isChip ? 12 : 18))
        return content()
            .padding(inset)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: height, alignment: isChip ? .center : .top)
            .background {
                if isChip {
                    RoundedRectangle(cornerRadius: radius, style: .continuous).fill(palette.well)
                } else {
                    CardSurface(theme: theme, radius: radius)
                }
            }
    }
}
