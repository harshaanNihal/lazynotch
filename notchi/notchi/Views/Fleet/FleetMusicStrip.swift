import AppKit
import SwiftUI

/// Quiet single-line Now Playing bar shown on Fleet above the session feed while audio is active.
struct FleetMusicStrip: View {
    let onOpenMusic: () -> Void

    private let service = NowPlayingService.shared
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(spacing: 0) {
            // Keeps appear/disappear balanced even when `service.current` is nil.
            Color.clear
                .frame(height: 0)
                .onAppear { service.retain() }
                .onDisappear {
                    service.release()
                }

            if let snapshot = service.current {
                row(snapshot)
                    .padding(.top, 4 * panelScale)
                    .padding(.bottom, 10 * panelScale)
            }
        }
    }

    private func row(_ snapshot: NowPlayingSnapshot) -> some View {
        let artSize = 18 * panelScale
        let artRadius = themedRadius(4 * panelScale)
        let line = Self.trackLine(title: snapshot.title, artist: snapshot.artist)

        return HStack(spacing: 8 * panelScale) {
            Button(action: onOpenMusic) {
                HStack(spacing: 8 * panelScale) {
                    ZStack {
                        if let image = ArtworkCache.shared.image(for: snapshot, points: 18) {
                            Image(nsImage: image)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFill()
                        } else {
                            NightPalette.well
                            RoundedRectangle(cornerRadius: artRadius, style: .continuous).strokeBorder(NightPalette.slate, lineWidth: 1)
                            Image(systemName: "music.note")
                                .panelIcon(size: 10, weight: .medium)
                                .foregroundColor(NightPalette.slate)
                        }
                    }
                    .frame(width: artSize, height: artSize)
                    .clipShape(RoundedRectangle(cornerRadius: artRadius, style: .continuous))
                    .accessibilityHidden(true)

                    Text(line)
                        .panelFont(size: 12, weight: .medium)
                        // Paused reads one step quieter.
                        .foregroundColor(snapshot.isPlaying ? TerminalColors.secondaryText : TerminalColors.dimmedText)
                        .lineLimit(1)
                        .truncationMode(.tail)

                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, minHeight: 24 * panelScale, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(String(localized: "\(line), open Music"))

            PanelTextAction(
                title: snapshot.isPlaying ? "Pause" : "Play",
                icon: snapshot.isPlaying ? "pause.fill" : "play.fill",
                role: .quiet,
                size: .small,
                accessibilityLabel: snapshot.isPlaying ? String(localized: "Pause") : String(localized: "Play"),
                action: { service.send(.togglePlayPause) }
            )
            .frame(minHeight: 24 * panelScale)
        }
    }

    nonisolated static func trackLine(title: String, artist: String) -> String {
        artist.isEmpty ? title : "\(title) · \(artist)"
    }
}
