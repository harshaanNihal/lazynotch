import SwiftUI

/// The Music extension's settings.
struct MusicSettingsView: View {
    @AppStorage(AppSettings.showNowPlayingInNotchKey) private var showNowPlaying = true

    var body: some View {
        SettingsToggleRow(icon: "waveform", title: "Show Now Playing in the notch", hint: "Shows album art and bars beside the notch while music plays.", isOn: showNowPlaying, action: { showNowPlaying.toggle() })
    }
}
