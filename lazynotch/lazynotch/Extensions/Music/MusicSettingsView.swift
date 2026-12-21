import SwiftUI

/// The Music extension's settings.
struct MusicSettingsView: View {
    @AppStorage(AppSettings.showNowPlayingInNotchKey) private var showNowPlaying = true
    @AppStorage(AppSettings.showLyricsKey) private var showLyrics = false

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(icon: "waveform", title: "Show Now Playing in the notch", hint: "Shows album art and bars beside the notch while music plays.", isOn: showNowPlaying, action: { showNowPlaying.toggle() })

            SettingsToggleRow(icon: "quote.bubble", title: "Show lyrics", hint: "Synced lyrics for Music and Spotify. Sends the song's title, artist and album to lrclib.net.", isOn: showLyrics, action: { showLyrics.toggle() })
        }
    }
}
