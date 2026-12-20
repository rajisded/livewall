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
                Toggle("Dark Appearance", isOn: $settings.prefersDarkAppearance)

                HStack {
                    Text("Glow Intensity")
                    Slider(value: $settings.glowIntensity, in: 0...1)
                }
                HStack {
                    Text("Particle Density")
                    Slider(value: $settings.particleDensity, in: 0.2...1)
                }
            }

            Section("Performance") {
                Picker("Target FPS", selection: $settings.targetFPS) {
                    Text("30 FPS").tag(30)
                    Text("60 FPS").tag(60)
                    Text("120 FPS").tag(120)
                }
                .pickerStyle(.segmented)
                HStack {
                    Text("Audio Sensitivity")
                    Slider(value: $settings.sensitivity, in: 0.3...2.5)
                }
                HStack {
                    Text("Fade Duration")
                    Slider(value: $settings.fadeDuration, in: 0.2...1.5)
                }
            }

            Section("Theme Preview") {
                ThemePreviewRow(theme: appState.currentTheme)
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
