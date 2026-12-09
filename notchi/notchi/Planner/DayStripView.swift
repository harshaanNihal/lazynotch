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

        VStack(alignment: .leading, spacing: 6 * panelScale) {
            GeometryReader { geometry in
                let width = geometry.size.width
                let layout = DayStripLayout.make(
                    events: events,
                    reminders: reminders,
                    now: now,
                    width: width
                )
                VStack(alignment: .leading, spacing: 1 * panelScale) {
                    trackLayer(layout: layout, width: width)
                    hourLabelsLayer(ticks: layout.hourTicks, width: width)
                }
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
            .frame(height: 21 * panelScale)

            Text(verbatim: scrubFraction.map { scrubCaption(baseLayout, fraction: $0) } ?? baseLayout.captionText)
                .panelFont(size: 11, weight: .semibold, transform: { $0.monospacedDigit() })
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 6)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: scrubFraction == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(baseLayout.accessibilitySummary)
    }

    /// "14:40 · Standup" under the pointer; the time alone between events.
    private func scrubCaption(_ layout: DayStripLayout, fraction: Double) -> String {
        let date = layout.date(atFraction: fraction)
        return [date.formatted(date: .omitted, time: .shortened), layout.eventTitle(at: date)]
            .compactMap { $0 }
            .joined(separator: " · ")
    }

    private func trackLayer(layout: DayStripLayout, width: CGFloat) -> some View {
        let trackAreaHeight = 10 * panelScale
        let trackHeight = 2 * panelScale

        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: themedRadius(trackHeight / 2))
                .fill(NightPalette.slateDeep.opacity(0.5))
                .frame(width: width, height: trackHeight)

            ForEach(layout.hourTicks) { tick in
                let tickWidth = 1 * panelScale
                Capsule()
                    .fill(NightPalette.slate.opacity(0.45))
                    .frame(width: tickWidth, height: 4 * panelScale)
                    .offset(x: clampedX(tick.x, itemWidth: tickWidth, totalWidth: width))
            }

            if let gap = layout.closingGap {
                Capsule()
                    .fill(TerminalColors.secondaryText)
                    .frame(width: gap.upperBound - gap.lowerBound, height: trackHeight)
                    .offset(x: gap.lowerBound)
                    .allowsHitTesting(false)
            }

            ForEach(layout.eventSpans) { span in
                eventCapsule(span: span, totalWidth: width, trackAreaHeight: trackAreaHeight)
            }

            ForEach(layout.reminderTicks) { tick in
                let tickWidth = 1.5 * panelScale
                Capsule()
                    .fill(TerminalColors.secondaryText)
                    .frame(width: tickWidth, height: 7 * panelScale)
                    .offset(x: clampedX(tick.x, itemWidth: tickWidth, totalWidth: width))
                    .allowsHitTesting(false)
            }

            if let nowX = layout.nowX {
                let markerWidth = 1.5 * panelScale
                Capsule()
                    .fill(NightPalette.glowInk)
                    .frame(width: markerWidth, height: trackAreaHeight)
                    .offset(x: clampedX(nowX, itemWidth: markerWidth, totalWidth: width))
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
            6 * panelScale
        } else {
            max(2 * panelScale, (trackAreaHeight - laneGap * CGFloat(laneCount - 1)) / CGFloat(laneCount))
        }
        let totalLanesHeight = CGFloat(laneCount) * capsuleHeight + CGFloat(laneCount - 1) * laneGap
        let firstLaneCenterOffset = -totalLanesHeight / 2 + capsuleHeight / 2
        let yOffset = laneCount == 1
            ? 0
            : firstLaneCenterOffset + CGFloat(span.lane) * (capsuleHeight + laneGap)

        let isPast = span.event.end <= now
        let shape = RoundedRectangle(cornerRadius: themedRadius(capsuleHeight / 2))

        return Button {
            onSelectEvent(span.event)
        } label: {
            Group {
                if isPast {
                    shape.strokeBorder(NightPalette.slate, lineWidth: 1)
                } else {
                    shape.fill(NightPalette.slate)
                }
            }
            .frame(width: capsuleWidth, height: capsuleHeight)
            .contentShape(Rectangle().inset(by: -2))
        }
        .buttonStyle(.plain)
        .help(span.event.title)
        .offset(x: xOffset, y: yOffset)
    }

    private func hourLabelsLayer(ticks: [DayStripLayout.HourTick], width: CGFloat) -> some View {
        let edgeInset = 16 * panelScale
        return ZStack(alignment: .leading) {
            Color.clear
                .frame(width: width, height: 1)

            ForEach(ticks) { tick in
                Text(tick.date, format: .dateTime.hour())
                    .panelFont(size: 10, transform: { $0.monospacedDigit() })
                    .foregroundColor(TerminalColors.dimmedText)
                    .fixedSize()
                    .alignmentGuide(.leading) { dimensions in
                        if tick.x <= edgeInset {
                            return -tick.x
                        } else if width - tick.x <= edgeInset {
                            return dimensions.width - tick.x
                        } else {
                            return dimensions.width / 2 - tick.x
                        }
                    }
            }
        }
        .frame(width: width, height: 10 * panelScale, alignment: .leading)
    }

    private func clampedX(_ center: CGFloat, itemWidth: CGFloat, totalWidth: CGFloat) -> CGFloat {
        min(max(0, center - itemWidth / 2), max(0, totalWidth - itemWidth))
    }
}
