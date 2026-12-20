import SwiftUI

/// Full settings window for detailed configuration.
struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView {
            GeneralSettingsTab(settings: appState.settings)
                .tabItem { Label("General", systemImage: "gearshape") }

            VisualSettingsTab(settings: appState.settings)
                .tabItem { Label("Visual", systemImage: "paintpalette") }

            PermissionsSettingsTab()
                .tabItem { Label("Permissions", systemImage: "lock.shield") }

            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .toggleStyle(.switch)
        .frame(minWidth: 460, minHeight: 520)
    }
}

// MARK: - General

private struct GeneralSettingsTab: View {
    @ObservedObject var settings: AppSettings
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section("Live Wallpaper") {
                Toggle("Enable Live Wallpaper", isOn: $settings.isEnabled)
                Toggle("Show on All Displays", isOn: $settings.showOnAllDisplays)
                Toggle("Launch at Login", isOn: $settings.launchAtLogin)
                if let error = appState.loginError { Text(error).foregroundStyle(.orange) }
            }

            Section("Status") {
                LabeledContent("Visualizer") {
                    Text(appState.isActive ? "Active" : "Idle")
                        .foregroundStyle(appState.isActive ? .green : .secondary)
                }
                LabeledContent("Audio Capture") {
                    Text(appState.audioManager.isCapturing ? "Running" : "Stopped")
                        .foregroundStyle(appState.audioManager.isCapturing ? .green : .secondary)
                }
                LabeledContent("Displays") {
                    Text("\(appState.wallpaperManager.activeDisplayCount)")
                }
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Visual

private struct VisualSettingsTab: View {
    @ObservedObject var settings: AppSettings
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section("Visualizer Mode") {
                Picker("Mode", selection: $settings.visualizerMode) {
                    ForEach(VisualizerMode.allCases) { mode in
                        Label(mode.displayName, systemImage: mode.iconName).tag(mode)
                    }
                }
                .pickerStyle(.menu)

                Text(appState.settings.visualizerMode.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Appearance") {
                Toggle("Use Album Art Colors", isOn: $settings.useAlbumArtColors)
                LabeledContent("Theme") {
                    PixelDayNightSwitch(prefersDark: $settings.prefersDarkAppearance)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Glow Intensity").font(.caption).foregroundStyle(.secondary)
                    PixelSlider(
                        value: $settings.glowIntensity,
                        range: 0...1,
                        tickCount: 33,
                        accent: appState.currentTheme.swiftUIAccent,
                        label: "Glow Intensity",
                        readoutFormat: { "\(Int(round($0 * 100)))%" }
                    )
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Particle Density").font(.caption).foregroundStyle(.secondary)
                    PixelSlider(
                        value: $settings.particleDensity,
                        range: 0.2...1,
                        tickCount: 33,
                        accent: appState.currentTheme.swiftUIPrimary,
                        label: "Particle Density",
                        readoutFormat: { "\(Int(round($0 * 100)))%" }
                    )
                }
            }

            Section("Performance") {
                PixelModeSwitch(
                    options: [30, 60, 120],
                    selection: $settings.targetFPS,
                    label: { "\($0) FPS" }
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text("Audio Sensitivity").font(.caption).foregroundStyle(.secondary)
                    PixelSlider(
                        value: $settings.sensitivity,
                        range: 0.3...2.5,
                        tickCount: 33,
                        accent: appState.currentTheme.swiftUIAccent,
                        label: "Audio Sensitivity",
                        readoutFormat: { String(format: "%.1f×", $0) }
                    )
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Fade Duration").font(.caption).foregroundStyle(.secondary)
                    PixelSlider(
                        value: $settings.fadeDuration,
                        range: 0.2...1.5,
                        tickCount: 33,
                        accent: appState.currentTheme.swiftUISecondary,
                        label: "Fade Duration",
                        readoutFormat: { String(format: "%.1fs", $0) }
                    )
                }
            }

            Section("Theme Preview") {
                VStack(spacing: 10) {
                    PixelMiniSpectrum(
                        primary: appState.currentTheme.swiftUIPrimary,
                        secondary: appState.currentTheme.swiftUISecondary,
                        accent: appState.currentTheme.swiftUIAccent
                    )
                    ThemePreviewRow(theme: appState.currentTheme)
                }
                .padding(.vertical, 4)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - Permissions

private struct PermissionsSettingsTab: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section {
                Text("LiveWall captures system audio via ScreenCaptureKit to drive the visualizer. Screen Recording permission is required.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Required") {
                PermissionRow(
                    title: "Screen Recording",
                    subtitle: "Captures system-wide audio output",
                    isGranted: appState.permissionsManager.screenRecordingGranted,
                    actionTitle: "Grant Access"
                ) {
                    appState.permissionsManager.requestScreenRecording()
                }
            }

            if let error = appState.audioManager.lastError {
                Section("Diagnostics") {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { appState.permissionsManager.refreshStatus() }
    }
}

// MARK: - About

private struct AboutTab: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 56))
                .foregroundStyle(.blue.gradient)

            Text("LiveWall")
                .font(.title.bold())

            Text("Audio-reactive wallpapers for your Mac.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 6) {
                Label("macOS 14 Sonoma+", systemImage: "desktopcomputer")
                Label("Metal graphics · 30, 60 or 120 FPS", systemImage: "bolt.fill")
                Label("System-wide media detection", systemImage: "music.note.list")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(32)
    }
}
