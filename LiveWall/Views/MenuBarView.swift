import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var settings: AppSettings
    let showSettings: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "waveform.circle.fill")
                    .font(.system(size: 30))
                    .foregroundStyle(.indigo.gradient)
                VStack(alignment: .leading, spacing: 2) {
                    Text("LiveWall").font(.headline)
                    Text(appState.status).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("Enable live wallpaper", isOn: $settings.isEnabled)
                    .labelsHidden().toggleStyle(.switch)
            }

            playbackCard

            if !appState.permissionsManager.screenRecordingGranted {
                Button("Grant Screen Recording Access", action: appState.permissionsManager.requestScreenRecording)
            } else if appState.audioManager.lastError != nil && settings.isEnabled {
                Button("Retry Audio Capture", action: appState.start)
            }

            Picker("Visualizer", selection: $settings.visualizerMode) {
                ForEach(VisualizerMode.allCases) { mode in
                    Label(mode.displayName, systemImage: mode.iconName).tag(mode)
                }
            }
            .pickerStyle(.menu)

            HStack {
                Slider(value: $settings.sensitivity, in: 0.3...2.5) { Text("Sensitivity") }
                Text("\(settings.sensitivity, specifier: "%.1f")×")
                    .monospacedDigit().foregroundStyle(.secondary).frame(width: 34)
            }

            Divider()
            HStack {
                Button(action: showSettings) { Label("Settings…", systemImage: "gearshape") }
                    .keyboardShortcut(",")
                Spacer()
                Button("Quit LiveWall") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
        }
        .padding(18)
        .frame(width: 336)
        .onAppear { appState.permissionsManager.refreshStatus() }
    }

    private var playbackCard: some View {
        let info = appState.mediaManager.nowPlaying
        let theme = appState.currentTheme
        return HStack(spacing: 12) {
            Group {
                if let artwork = info.artwork {
                    Image(nsImage: artwork).resizable().scaledToFill()
                } else {
                    Image(systemName: settings.visualizerMode.iconName).font(.title2)
                        .frame(width: 46, height: 46).background(.white.opacity(0.14))
                }
            }
            .frame(width: 46, height: 46)
            .clipShape(.rect(cornerRadius: 9))
            VStack(alignment: .leading, spacing: 4) {
                Text(info.title.isEmpty && info.artist.isEmpty ? settings.visualizerMode.displayName : info.displayTitle)
                    .font(.headline)
                Text(info.displaySubtitle.isEmpty ? "\(settings.targetFPS) FPS · System audio" : info.displaySubtitle)
                    .font(.caption).foregroundStyle(.white.opacity(0.85))
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(14)
        .background {
            LinearGradient(colors: [theme.swiftUIPrimary, theme.swiftUISecondary, theme.swiftUIAccent],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .overlay(.black.opacity(0.48))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "waveform").font(.system(size: 76, weight: .thin))
                        .foregroundStyle(.white.opacity(0.11)).offset(x: 6, y: 18)
                }
                .clipShape(.rect(cornerRadius: 14))
        }
    }
}
