import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var settings: AppSettings
    let showSettings: () -> Void

    var body: some View {
        let theme = appState.currentTheme
        VStack(spacing: 10) {
            // Header: LED status matrix + title + Day/Night + Pixel power toggle
            HStack(spacing: 8) {
                PixelStatusLights(
                    isActive: appState.isActive,
                    isEnabled: settings.isEnabled,
                    accent: theme.swiftUIAccent
                )
                VStack(alignment: .leading, spacing: 1) {
                    Text("LiveWall")
                        .font(.system(size: 13.5, weight: .semibold))
                    Text(appState.status)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                PixelDayNightSwitch(prefersDark: $settings.prefersDarkAppearance)
                PixelToggle(isOn: $settings.isEnabled)
            }

            // Playback / active visualizer card with PixelVoiceNote LED strip
            playbackCard

            if !appState.permissionsManager.screenRecordingGranted {
                Button {
                    appState.permissionsManager.requestScreenRecording()
                } label: {
                    Label("Grant Screen Recording Access", systemImage: "lock.open.fill")
                        .font(.system(size: 11, weight: .medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            } else if appState.audioManager.lastError != nil && settings.isEnabled {
                Button("Retry Audio Capture", action: appState.start)
                    .controlSize(.small)
            }

            // Compact modern visualizer mode selector
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("Visualizer")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                        .tracking(0.5)
                    Spacer()
                    Text("\(settings.targetFPS) FPS")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                let allModes = VisualizerMode.allCases
                let gridModes = Array(allModes.prefix(6))
                let trailingModes = Array(allModes.dropFirst(6))

                VStack(spacing: 5) {
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 5), GridItem(.flexible(), spacing: 5)],
                        spacing: 5
                    ) {
                        ForEach(gridModes) { mode in
                            modeChip(mode, theme: theme)
                        }
                    }
                    ForEach(trailingModes) { mode in
                        modeChip(mode, theme: theme)
                    }
                }
            }

            // Tactile PixelSlider for sensitivity
            VStack(alignment: .leading, spacing: 2) {
                Text("Sensitivity")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .tracking(0.5)
                PixelSlider(
                    value: $settings.sensitivity,
                    range: 0.3...2.5,
                    tickCount: 31,
                    accent: theme.swiftUIAccent,
                    label: "Sensitivity",
                    readoutFormat: { String(format: "%.1f×", $0) }
                )
            }

            Divider().opacity(0.6)

            HStack {
                Button(action: showSettings) {
                    Label("Settings…", systemImage: "gearshape")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.88))
                        .contentShape(Rectangle())
                }
                .keyboardShortcut(",")
                Spacer()
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Text("Quit LiveWall")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.75))
                        .contentShape(Rectangle())
                }
                .keyboardShortcut("q")
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 336)
        .onAppear { appState.permissionsManager.refreshStatus() }
    }

    private func modeChip(_ mode: VisualizerMode, theme: ColorTheme) -> some View {
        let selected = settings.visualizerMode == mode
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.74)) {
                settings.visualizerMode = mode
            }
        } label: {
            HStack(spacing: 5) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(selected ? theme.swiftUIAccent : Color.primary.opacity(0.28))
                    .frame(width: 5, height: 5)
                    .shadow(color: selected ? theme.swiftUIAccent.opacity(0.8) : .clear, radius: 3)
                Text(mode.displayName)
                    .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.primary.opacity(0.14) : Color.primary.opacity(0.055))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(
                                selected ? theme.swiftUIAccent.opacity(0.45) : Color.primary.opacity(0.06),
                                lineWidth: 0.75
                            )
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private var playbackCard: some View {
        let info = appState.mediaManager.nowPlaying
        let theme = appState.currentTheme
        return HStack(spacing: 11) {
            Group {
                if let artwork = info.artwork {
                    Image(nsImage: artwork).resizable().scaledToFill()
                } else {
                    Image(systemName: settings.visualizerMode.iconName)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 42, height: 42)
                        .background(.white.opacity(0.12))
                }
            }
            .frame(width: 42, height: 42)
            .clipShape(.rect(cornerRadius: 9))
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(info.title.isEmpty && info.artist.isEmpty ? settings.visualizerMode.displayName : info.displayTitle)
                    .font(.system(size: 13, weight: .semibold))
                Text(info.displaySubtitle.isEmpty ? "\(settings.targetFPS) FPS · System audio" : info.displaySubtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .lineLimit(1)

            Spacer(minLength: 4)

            PixelWaveformStrip(
                mode: settings.visualizerMode,
                primary: theme.swiftUIPrimary,
                secondary: theme.swiftUISecondary,
                accent: theme.swiftUIAccent,
                isActive: appState.isActive
            )
            .frame(width: 66, height: 30)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background {
            LinearGradient(
                colors: [theme.swiftUIPrimary.opacity(0.45), theme.swiftUISecondary.opacity(0.38), theme.swiftUIAccent.opacity(0.28)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .background(Color(red: 0.05, green: 0.055, blue: 0.08))
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .strokeBorder(.white.opacity(0.12), lineWidth: 0.75)
            )
            .clipShape(.rect(cornerRadius: 13))
        }
    }
}
