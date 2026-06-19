import SwiftUI

/// Full settings window for detailed configuration.
struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General", systemImage: "gearshape") }

            VisualSettingsTab()
                .tabItem { Label("Visual", systemImage: "paintpalette") }

            PermissionsSettingsTab()
                .tabItem { Label("Permissions", systemImage: "lock.shield") }

            AboutTab()
                .tabItem { Label("About", systemImage: "info.circle") }
        }
        .environmentObject(appState)
        .frame(minWidth: 460, minHeight: 520)
    }
}

// MARK: - General

private struct GeneralSettingsTab: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section("Live Wallpaper") {
                Toggle("Enable Live Wallpaper", isOn: $appState.settings.isEnabled)
                Toggle("Show on All Displays", isOn: $appState.settings.showOnAllDisplays)
                Toggle("Launch at Login", isOn: $appState.settings.launchAtLogin)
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
        .padding()
    }
}

// MARK: - Visual

private struct VisualSettingsTab: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section("Visualizer Mode") {
                Picker("Mode", selection: $appState.settings.visualizerMode) {
                    ForEach(VisualizerMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.radioGroup)

                Text(appState.settings.visualizerMode.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Appearance") {
                Toggle("Use Album Art Colors", isOn: $appState.settings.useAlbumArtColors)
                Toggle("Dark Appearance", isOn: $appState.settings.prefersDarkAppearance)

                HStack {
                    Text("Glow Intensity")
                    Slider(value: $appState.settings.glowIntensity, in: 0...1)
                }
                HStack {
                    Text("Particle Density")
                    Slider(value: $appState.settings.particleDensity, in: 0.2...1)
                }
            }

            Section("Performance") {
                Picker("Target FPS", selection: $appState.settings.targetFPS) {
                    Text("60 FPS").tag(60)
                    Text("120 FPS").tag(120)
                }
                HStack {
                    Text("Audio Sensitivity")
                    Slider(value: $appState.settings.sensitivity, in: 0.3...2.5)
                }
                HStack {
                    Text("Fade Duration")
                    Slider(value: $appState.settings.fadeDuration, in: 0.2...1.5)
                }
            }

            Section("Theme Preview") {
                ThemePreviewRow(theme: appState.currentTheme)
            }
        }
        .formStyle(.grouped)
        .padding()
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
                    actionTitle: "Open System Settings"
                ) {
                    appState.permissionsManager.requestScreenRecording()
                }
            }

            Section("Optional") {
                PermissionRow(
                    title: "Microphone",
                    subtitle: "Fallback audio input (not required)",
                    isGranted: appState.permissionsManager.microphoneGranted,
                    actionTitle: "Request Access"
                ) {
                    Task { await appState.permissionsManager.requestMicrophone() }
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
        .padding()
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

            Text("Transform your desktop into a living canvas that breathes with your music.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 6) {
                Label("macOS 14 Sonoma+", systemImage: "desktopcomputer")
                Label("Metal-accelerated 60 FPS", systemImage: "bolt.fill")
                Label("System-wide media detection", systemImage: "music.note.list")
            }
            .font(.caption)
            .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(32)
    }
}
