import AVFoundation
import CoreMedia
import SwiftUI

/// Menu bar popover with quick controls and playback status.
struct MenuBarView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            playbackCard
            quickControls
            Divider()
            footerActions
        }
        .padding(16)
        .frame(width: 320)
    }

    private var header: some View {
        HStack {
            Image(systemName: "waveform.circle.fill")
                .font(.title2)
                .foregroundStyle(appState.currentTheme.swiftUIAccent)
            VStack(alignment: .leading, spacing: 2) {
                Text("LiveWall")
                    .font(.headline)
                Text(appState.isActive ? "Visualizer Active" : "Waiting for Media")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Circle()
                .fill(appState.isActive ? Color.green : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
        }
    }

    private var playbackCard: some View {
        HStack(spacing: 12) {
            artworkThumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(appState.mediaManager.nowPlaying.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(appState.mediaManager.nowPlaying.displaySubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    @ViewBuilder
    private var artworkThumbnail: some View {
        if let artwork = appState.mediaManager.nowPlaying.artwork {
            Image(nsImage: artwork)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            RoundedRectangle(cornerRadius: 6)
                .fill(appState.currentTheme.swiftUIPrimary.opacity(0.3))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: "music.note")
                        .foregroundStyle(.secondary)
                }
        }
    }

    private var quickControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Enable Live Wallpaper", isOn: $appState.settings.isEnabled)

            Picker("Visualizer", selection: $appState.settings.visualizerMode) {
                ForEach(VisualizerMode.allCases) { mode in
                    Label(mode.displayName, systemImage: mode.iconName)
                        .tag(mode)
                }
            }

            HStack {
                Text("Sensitivity")
                Slider(value: $appState.settings.sensitivity, in: 0.3...2.0)
            }
            .font(.caption)
        }
    }

    private var footerActions: some View {
        HStack {
            Button("Settings…") {
                NSApp.delegateTyped.showSettings()
            }
            Spacer()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}

private extension NSApplication {
    var delegateTyped: AppDelegate {
        delegate as! AppDelegate
    }
}
