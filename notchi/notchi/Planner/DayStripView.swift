import SwiftUI

struct DayStripView: View {
    let events: [PlannerEvent]
    let reminders: [PlannerTask]
    let now: Date
    let onSelectEvent: (PlannerEvent) -> Void

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Where the pointer sits along the strip, 0...1, while it hovers.
    @State private var scrubFraction: Double?

    var body: some View {
        let baseLayout = DayStripLayout.make(
            events: events,
            reminders: reminders,
            now: now,
            width: 0
        )

        VStack(alignment: .leading, spacing: 2 * panelScale) {
            GeometryReader { geometry in
                let width = geometry.size.width
                let layout = DayStripLayout.make(
                    events: events,
                    reminders: reminders,
                    now: now,
                    width: width
                )
                trackLayer(layout: layout, width: width)
                    .contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location) where width > 0:
                            scrubFraction = min(max(location.x / width, 0), 1)
                        default:
                            scrubFraction = nil
                        }
                    }
            }
            .frame(height: 15 * panelScale)

            railLabelsLayer(layout: baseLayout)
        }
        .padding(.horizontal, 6)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: scrubFraction == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(baseLayout.accessibilitySummary)
    }

    /// "14:40 · Standup" under the pointer; the time alone between events.
    private func scrubCaption(_ layout: DayStripLayout, fraction: Double) -> String {
        let date = layout.date(atFraction: fraction)
        return [DayStripLayout.formattedClockTime(date), layout.eventTitle(at: date)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func trackLayer(layout: DayStripLayout, width: CGFloat) -> some View {
        let trackAreaHeight = 14 * panelScale
        let trackHeight = 2 * panelScale

        return ZStack(alignment: .leading) {
            Capsule()
                .fill(NightPalette.slateDeep)
                .frame(width: width, height: trackHeight)

            ForEach(layout.eventSpans) { span in
                eventCapsule(span: span, totalWidth: width, trackAreaHeight: trackAreaHeight)
            }

            ForEach(layout.reminderTicks) { tick in
                let tickWidth = 2 * panelScale
                Capsule()
                    .fill(NightPalette.slate)
                    .frame(width: tickWidth, height: 7 * panelScale)
                    .offset(x: clampedX(tick.x, itemWidth: tickWidth, totalWidth: width))
                    .allowsHitTesting(false)
            }

            if let nowX = layout.nowX {
                let markerWidth = 2 * panelScale
                let barHeight = 12 * panelScale
                let dotSize = 5.5 * panelScale
                VStack(spacing: 0) {
                    Circle()
                        .fill(NightPalette.glowInk)
                        .frame(width: dotSize, height: dotSize)
                    Capsule()
                        .fill(NightPalette.glowInk)
                        .frame(width: markerWidth, height: barHeight)
                }
                .offset(x: clampedX(nowX, itemWidth: dotSize, totalWidth: width), y: -dotSize / 2)
                .allowsHitTesting(false)
            }

            if let scrubFraction {
                Rectangle()
                    .fill(TerminalColors.secondaryText)
                    .frame(width: 1, height: trackAreaHeight)
                    .offset(x: clampedX(width * scrubFraction, itemWidth: 1, totalWidth: width))
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: trackAreaHeight, alignment: .leading)
        .padding(.top, 1 * panelScale)
    }

    private func eventCapsule(
        span: DayStripLayout.EventSpan,
        totalWidth: CGFloat,
        trackAreaHeight: CGFloat
    ) -> some View {
        let minWidth = 4 * panelScale
        let rawWidth = span.xRange.upperBound - span.xRange.lowerBound
        let capsuleWidth = max(minWidth, rawWidth)
        let xOffset = min(span.xRange.lowerBound, max(0, totalWidth - capsuleWidth))

        let laneCount = max(1, span.laneCount)
        let laneGap = 1 * panelScale
        let capsuleHeight: CGFloat = if laneCount == 1 {
            5.5 * panelScale
        } else {
            max(2 * panelScale, (trackAreaHeight - laneGap * CGFloat(laneCount - 1)) / CGFloat(laneCount))
        }
        let totalLanesHeight = CGFloat(laneCount) * capsuleHeight + CGFloat(laneCount - 1) * laneGap
        let firstLaneCenterOffset = -totalLanesHeight / 2 + capsuleHeight / 2
        let yOffset = laneCount == 1
            ? 0
            : firstLaneCenterOffset + CGFloat(span.lane) * (capsuleHeight + laneGap)

        let isPast = span.event.end <= now

        return Button {
            onSelectEvent(span.event)
        } label: {
            Capsule()
                .fill(NightPalette.well)
                .overlay(Capsule().strokeBorder(NightPalette.slate, lineWidth: 1))
                .opacity(isPast ? 0.72 : 1)
                .frame(width: capsuleWidth, height: capsuleHeight)
                .contentShape(Rectangle().inset(by: -2))
        }
        .buttonStyle(.plain)
        .help(span.event.title)
        .offset(x: xOffset, y: yOffset)
    }

    private func railLabelsLayer(layout: DayStripLayout) -> some View {
        HStack {
            Text(layout.startLabel)
                .panelFont(size: 10, weight: .medium, transform: { $0.monospacedDigit() })
                .foregroundColor(TerminalColors.dimmedText)

            Spacer(minLength: 8)

            if let scrubFraction {
                Text(verbatim: scrubCaption(layout, fraction: scrubFraction))
                    .panelFont(size: 10, weight: .semibold, transform: { $0.monospacedDigit() })
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } else if let nowLabel = layout.nowLabel {
                Text(nowLabel)
                    .panelFont(size: 10, weight: .semibold, transform: { $0.monospacedDigit() })
                    .foregroundColor(NightPalette.glowInk)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(layout.endLabel)
                .panelFont(size: 10, weight: .medium, transform: { $0.monospacedDigit() })
                .foregroundColor(TerminalColors.dimmedText)
        }
    }

    private func clampedX(_ center: CGFloat, itemWidth: CGFloat, totalWidth: CGFloat) -> CGFloat {
        min(max(0, center - itemWidth / 2), max(0, totalWidth - itemWidth))
    }
}
