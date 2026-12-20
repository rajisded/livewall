import Combine
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    let settings = AppSettings()
    let mediaManager = MediaPlaybackManager()
    let audioManager = AudioCaptureManager()
    let wallpaperManager = WallpaperWindowManager()
    let permissionsManager = PermissionsManager()

    @Published private(set) var currentTheme: ColorTheme = .defaultDark
    @Published private(set) var isActive = false
    @Published private(set) var loginError: String?
    private var cancellables = Set<AnyCancellable>()
    private weak var themedArtwork: NSImage?
    private var themedDark = true
    private var lastThemeUpdate = Date.distantPast

    var status: String {
        if !settings.isEnabled { return "Wallpaper off" }
        if !permissionsManager.screenRecordingGranted { return "Permission needed" }
        if audioManager.lastError != nil && !audioManager.isCapturing { return "Capture unavailable" }
        return isActive ? "Visualizer active" : "Waiting for audio"
    }

    init() {
        // Forward low-frequency changes only. Audio frames go directly to Metal.
        for publisher in [settings.objectWillChange, mediaManager.objectWillChange,
                          permissionsManager.objectWillChange, wallpaperManager.objectWillChange] {
            publisher.sink { [weak self] in self?.objectWillChange.send() }.store(in: &cancellables)
        }
        audioManager.$isCapturing.combineLatest(audioManager.$lastError)
            .sink { [weak self] _, _ in self?.objectWillChange.send() }
            .store(in: &cancellables)

        settings.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.configure() }
            .store(in: &cancellables)
        settings.$launchAtLogin.dropFirst().removeDuplicates()
            .sink { [weak self] enabled in
                do {
                    try LaunchAtLoginManager.setEnabled(enabled)
                    self?.loginError = nil
                } catch {
                    self?.loginError = error.localizedDescription
                }
            }.store(in: &cancellables)
        permissionsManager.$screenRecordingGranted.removeDuplicates().dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.configure() }
            .store(in: &cancellables)
        mediaManager.$isMediaActive.combineLatest(audioManager.$spectrum.map(\.isActive).removeDuplicates())
            .sink { [weak self] media, audio in self?.evaluate(active: media || audio) }
            .store(in: &cancellables)
        mediaManager.$nowPlaying.sink { [weak self] info in
            self?.updateTheme(info)
        }.store(in: &cancellables)
        audioManager.$spectrum.sink { [weak self] spectrum in
            guard let self, spectrum.isActive, Date().timeIntervalSince(lastThemeUpdate) >= 0.5,
                  !settings.useAlbumArtColors || mediaManager.nowPlaying.artwork == nil else { return }
            updateTheme(mediaManager.nowPlaying, spectrum: spectrum)
        }.store(in: &cancellables)
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.refreshWindows() }.store(in: &cancellables)
    }

    func start() {
        permissionsManager.refreshStatus()
        configure()
    }

    func completeOnboarding() {
        settings.hasCompletedOnboarding = true
    }

    private func configure() {
        audioManager.updateSensitivity(settings.sensitivity)
        mediaManager.setEnabled(settings.isEnabled)
        audioManager.setEnabled(settings.isEnabled && permissionsManager.screenRecordingGranted)
        updateTheme(mediaManager.nowPlaying)
        evaluate(active: mediaManager.isMediaActive || audioManager.spectrum.isActive)
        refreshWindows()
    }

    private func evaluate(active: Bool) {
        let visible = settings.isEnabled && permissionsManager.screenRecordingGranted && active
        guard visible != isActive else { return }
        isActive = visible
        if visible { refreshWindows() }
        wallpaperManager.fade(visible: visible, duration: settings.fadeDuration)
    }

    private func refreshWindows() {
        guard isActive else { return }
        wallpaperManager.configure(settings: settings, theme: currentTheme) { [weak audioManager] in
            audioManager?.spectrum ?? .silent
        }
    }

    private func updateTheme(_ info: NowPlayingInfo, spectrum: AudioSpectrum? = nil) {
        lastThemeUpdate = Date()
        let theme: ColorTheme
        if settings.useAlbumArtColors, let artwork = info.artwork {
            guard themedArtwork !== artwork || themedDark != settings.prefersDarkAppearance else { return }
            themedArtwork = artwork
            themedDark = settings.prefersDarkAppearance
            theme = ColorExtractor.extractTheme(from: artwork, prefersDark: settings.prefersDarkAppearance)
        } else {
            themedArtwork = nil
            theme = ColorExtractor.extractTheme(fromSpectrum: (spectrum ?? audioManager.spectrum).levels,
                                                prefersDark: settings.prefersDarkAppearance)
        }
        guard theme != currentTheme else { return }
        currentTheme = theme
        wallpaperManager.setTheme(theme)
    }
}
