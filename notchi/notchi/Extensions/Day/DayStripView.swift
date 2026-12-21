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
    @State private var hoveredEventID: String?

    var body: some View {
        let baseLayout = DayStripLayout.make(
            events: events,
            reminders: reminders,
            now: now,
            width: 0
        )

        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { geometry in
                let width = geometry.size.width
                let layout = DayStripLayout.make(
                    events: events,
                    reminders: reminders,
                    now: now,
                    width: width
                )
                VStack(alignment: .leading, spacing: 2 * panelScale) {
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

                    railLabelsLayer(layout: layout, width: width)
                }
            }
            .frame(height: 30 * panelScale)
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: scrubFraction == nil)
        .accessibilityElement(children: .contain)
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
                .overlay(Capsule().strokeBorder(
                    hoveredEventID == span.event.id ? NightPalette.ink : (isPast ? NightPalette.slateDeep : NightPalette.slate),
                    lineWidth: 1))
                .frame(width: capsuleWidth, height: capsuleHeight)
                .widenHitArea(h: max(0, (24 * panelScale - capsuleWidth) / 2), v: max(0, (24 * panelScale - capsuleHeight) / 2))
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { hovering in
            if hovering { hoveredEventID = span.event.id } else if hoveredEventID == span.event.id { hoveredEventID = nil }
        }
        .help(span.event.title)
        .accessibilityLabel(span.event.title)
        .offset(x: xOffset, y: yOffset)
    }

    private func railLabelsLayer(layout: DayStripLayout, width: CGFloat) -> some View {
        let activeCenter: (text: String, markerX: CGFloat, isNow: Bool)? = if let scrubFraction {
            (scrubCaption(layout, fraction: scrubFraction), width * scrubFraction, false)
        } else if let nowLabel = layout.nowLabel, let nowX = layout.nowX {
            (nowLabel, nowX, true)
        } else {
            nil
        }

        let activeWidth = activeCenter.map { measuredLabelWidth($0.text, weight: .semibold) } ?? 0
        let placement: DayStripLayout.CenterLabelPlacement? = activeCenter.map { center in
            DayStripLayout.placeCenterLabel(
                markerX: center.markerX,
                labelWidth: activeWidth,
                startWidth: 0,
                endWidth: 0,
                totalWidth: width,
                minGap: 6 * panelScale
            )
        }
        let minGap = 6 * panelScale

        return ZStack(alignment: .leading) {
            ForEach(layout.hourTicks) { tick in
                let tickWidth = measuredLabelWidth(tick.label, weight: .medium)
                let tickX: CGFloat = tick.hour == 24
                    ? max(0, width - tickWidth)
                    : min(max(0, tick.x - tickWidth / 2), max(0, width - tickWidth))
                let overlapsActive: Bool = if let placement {
                    tickX + tickWidth + minGap > placement.x && tickX < placement.x + min(activeWidth, width) + minGap
                } else {
                    false
                }
                PanelDataText(text: tick.label, size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
                    .opacity(overlapsActive ? 0 : 1)
                    .offset(x: tickX)
            }

            if let activeCenter, let placement {
                PanelDataText(text: activeCenter.text, size: 10, weight: .semibold)
                    .foregroundColor(activeCenter.isNow ? NightPalette.glowInk : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: max(0, width - placement.x), alignment: .leading)
                    .offset(x: placement.x)
            }
        }
        .frame(width: width, height: 14 * panelScale, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func measuredLabelWidth(_ text: String, weight: NSFont.Weight) -> CGFloat {
        let size = 10 * PanelTypography.fontScale(panelScale: panelScale)
        // Measured run by run in the faces PanelDataText draws, so the centring matches the marker.
        return ceil(ThemeStore.shared.resolved.typography.measuredWidth(text, size: size, weight: weight)) + 2
    }

    private func clampedX(_ center: CGFloat, itemWidth: CGFloat, totalWidth: CGFloat) -> CGFloat {
        min(max(0, center - itemWidth / 2), max(0, totalWidth - itemWidth))
    }
}
