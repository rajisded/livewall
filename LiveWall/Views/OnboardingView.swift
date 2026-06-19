import SwiftUI

/// First-run onboarding flow for permissions and feature introduction.
struct OnboardingView: View {
    @EnvironmentObject private var appState: AppState
    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "waveform.circle.fill",
            title: "Your Desktop, Alive",
            description: "LiveWall transforms your wallpaper into a cinematic audio visualizer whenever music plays on your Mac."
        ),
        OnboardingPage(
            icon: "music.note.list",
            title: "Any Media, Anywhere",
            description: "Detects playback from Music, Spotify, browsers, VLC, and more using system Now Playing information."
        ),
        OnboardingPage(
            icon: "paintpalette.fill",
            title: "Stunning Visuals",
            description: "Five premium visualizer modes rendered with Metal at 60 FPS — fluid waveforms, particles, orbs, and more."
        ),
        OnboardingPage(
            icon: "lock.shield.fill",
            title: "Permissions",
            description: "Grant Screen Recording access so LiveWall can capture system audio for real-time visualization."
        )
    ]

    var body: some View {
        VStack(spacing: 24) {
            TabView(selection: $currentPage) {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                    OnboardingPageView(page: page)
                        .tag(index)
                }
            }
            .tabViewStyle(.automatic)
            .frame(height: 340)

            if currentPage == pages.count - 1 {
                permissionsSection
            }

            HStack {
                if currentPage > 0 {
                    Button("Back") { currentPage -= 1 }
                }
                Spacer()
                if currentPage < pages.count - 1 {
                    Button("Continue") { currentPage += 1 }
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Get Started") { finishOnboarding() }
                        .keyboardShortcut(.defaultAction)
                        .disabled(!appState.permissionsManager.screenRecordingGranted)
                }
            }
            .padding(.horizontal, 32)
        }
        .padding(.vertical, 24)
        .frame(width: 520, height: 560)
        .onAppear { appState.permissionsManager.refreshStatus() }
    }

    private var permissionsSection: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: appState.permissionsManager.screenRecordingGranted ? "checkmark.circle.fill" : "exclamationmark.circle")
                    .foregroundStyle(appState.permissionsManager.screenRecordingGranted ? .green : .orange)
                Text("Screen Recording")
                    .font(.subheadline.weight(.medium))
                Spacer()
                if !appState.permissionsManager.screenRecordingGranted {
                    Button("Grant Access") {
                        appState.permissionsManager.requestScreenRecording()
                    }
                }
            }
            .padding(.horizontal, 32)
        }
    }

    private func finishOnboarding() {
        appState.completeOnboarding()
        NSApp.keyWindow?.close()
    }
}

private struct OnboardingPage {
    let icon: String
    let title: String
    let description: String
}

private struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: page.icon)
                .font(.system(size: 64))
                .foregroundStyle(.blue.gradient)
                .symbolEffect(.pulse, options: .repeating)

            Text(page.title)
                .font(.title2.bold())

            Text(page.description)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
    }
}
