import Combine
import SwiftUI

/// Central application state coordinating media, audio, wallpaper, and settings.
@MainActor
final class AppState: ObservableObject {
    let settings = AppSettings()
    let mediaManager = MediaPlaybackManager()
    let audioManager = AudioCaptureManager()
    let wallpaperManager = WallpaperWindowManager()
    let permissionsManager = PermissionsManager()

    @Published var currentTheme: ColorTheme = .defaultDark
    @Published var isActive = false

    private var cancellables = Set<AnyCancellable>()
    private var targetTheme: ColorTheme = .defaultDark

    init() {
        bind()
        permissionsManager.refreshStatus()
    }

    func start() async {
        audioManager.updateSensitivity(settings.sensitivity)
        if settings.isEnabled && permissionsManager.screenRecordingGranted {
            await audioManager.startCapture()
        }
        evaluatePlaybackState()
    }

    func handleSettingsChanged() {
        audioManager.updateSensitivity(settings.sensitivity)

        if settings.launchAtLogin != LaunchAtLoginManager.isEnabled {
            try? LaunchAtLoginManager.setEnabled(settings.launchAtLogin)
        }

        if wallpaperManager.isVisualizerVisible {
            wallpaperManager.updateConfiguration(
                mode: settings.visualizerMode,
                theme: currentTheme,
                settings: settings,
                spectrumProvider: { [weak self] in self?.audioManager.spectrum ?? .silent }
            )
        }
    }

    func completeOnboarding() {
        settings.hasCompletedOnboarding = true
        Task { await start() }
    }

    // MARK: - Private

    private func bind() {
        settings.objectWillChange
            .sink { [weak self] _ in
                Task { @MainActor in self?.handleSettingsChanged() }
            }
            .store(in: &cancellables)

        mediaManager.$isMediaActive
            .combineLatest(audioManager.$spectrum)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] mediaActive, spectrum in
                self?.evaluatePlaybackState(mediaActive: mediaActive, spectrum: spectrum)
            }
            .store(in: &cancellables)

        mediaManager.$nowPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] info in
                self?.updateTheme(from: info)
            }
            .store(in: &cancellables)

        permissionsManager.$screenRecordingGranted
            .dropFirst()
            .sink { [weak self] granted in
                guard granted else { return }
                Task { await self?.audioManager.startCapture() }
            }
            .store(in: &cancellables)

        // Smooth theme interpolation timer.
        Timer.publish(every: 1.0 / 60.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.currentTheme = self.currentTheme.interpolated(
                    toward: self.targetTheme,
                    factor: Constants.themeInterpolationSpeed
                )
            }
            .store(in: &cancellables)
    }

    private func evaluatePlaybackState(mediaActive: Bool? = nil, spectrum: AudioSpectrum? = nil) {
        let media = mediaActive ?? mediaManager.isMediaActive
        let audio = spectrum ?? audioManager.spectrum
        let shouldShow = settings.isEnabled
            && permissionsManager.screenRecordingGranted
            && (media || audio.isActive)

        if shouldShow && !wallpaperManager.isVisualizerVisible {
            wallpaperManager.showVisualizer(
                mode: settings.visualizerMode,
                theme: currentTheme,
                settings: settings,
                spectrumProvider: { [weak self] in self?.audioManager.spectrum ?? .silent }
            )
            isActive = true
        } else if !shouldShow && wallpaperManager.isVisualizerVisible {
            wallpaperManager.hideVisualizer(duration: settings.fadeDuration)
            isActive = false
        }
    }

    private func updateTheme(from info: NowPlayingInfo) {
        if settings.useAlbumArtColors, let artwork = info.artwork {
            targetTheme = ColorExtractor.extractTheme(from: artwork, prefersDark: settings.prefersDarkAppearance)
        } else {
            targetTheme = ColorExtractor.extractTheme(
                fromSpectrum: audioManager.spectrum.levels,
                prefersDark: settings.prefersDarkAppearance
            )
        }
    }
}
