import Foundation
import Combine

/// User-configurable application settings persisted to UserDefaults.
@MainActor
final class AppSettings: ObservableObject {
    private enum Keys {
        static let isEnabled = "isEnabled"
        static let visualizerMode = "visualizerMode"
        static let sensitivity = "sensitivity"
        static let targetFPS = "targetFPS"
        static let useAlbumArtColors = "useAlbumArtColors"
        static let prefersDarkAppearance = "prefersDarkAppearance"
        static let launchAtLogin = "launchAtLogin"
        static let showOnAllDisplays = "showOnAllDisplays"
        static let particleDensity = "particleDensity"
        static let glowIntensity = "glowIntensity"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let fadeDuration = "fadeDuration"
    }

    @Published var isEnabled: Bool {
        didSet { UserDefaults.standard.set(isEnabled, forKey: Keys.isEnabled) }
    }

    @Published var visualizerMode: VisualizerMode {
        didSet { UserDefaults.standard.set(visualizerMode.rawValue, forKey: Keys.visualizerMode) }
    }

    @Published var sensitivity: Double {
        didSet { UserDefaults.standard.set(sensitivity, forKey: Keys.sensitivity) }
    }

    @Published var targetFPS: Int {
        didSet { UserDefaults.standard.set(targetFPS, forKey: Keys.targetFPS) }
    }

    @Published var useAlbumArtColors: Bool {
        didSet { UserDefaults.standard.set(useAlbumArtColors, forKey: Keys.useAlbumArtColors) }
    }

    @Published var prefersDarkAppearance: Bool {
        didSet { UserDefaults.standard.set(prefersDarkAppearance, forKey: Keys.prefersDarkAppearance) }
    }

    @Published var launchAtLogin: Bool {
        didSet { UserDefaults.standard.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    @Published var showOnAllDisplays: Bool {
        didSet { UserDefaults.standard.set(showOnAllDisplays, forKey: Keys.showOnAllDisplays) }
    }

    @Published var particleDensity: Double {
        didSet { UserDefaults.standard.set(particleDensity, forKey: Keys.particleDensity) }
    }

    @Published var glowIntensity: Double {
        didSet { UserDefaults.standard.set(glowIntensity, forKey: Keys.glowIntensity) }
    }

    @Published var hasCompletedOnboarding: Bool {
        didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding) }
    }

    @Published var fadeDuration: Double {
        didSet { UserDefaults.standard.set(fadeDuration, forKey: Keys.fadeDuration) }
    }

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: [
            Keys.isEnabled: true,
            Keys.useAlbumArtColors: true,
            Keys.prefersDarkAppearance: true,
            Keys.showOnAllDisplays: true
        ])
        isEnabled = defaults.bool(forKey: Keys.isEnabled)
        let modeRaw = defaults.string(forKey: Keys.visualizerMode) ?? VisualizerMode.fluidWaveform.rawValue
        visualizerMode = VisualizerMode(rawValue: modeRaw) ?? .fluidWaveform
        sensitivity = defaults.object(forKey: Keys.sensitivity) as? Double ?? 1.0
        targetFPS = defaults.object(forKey: Keys.targetFPS) as? Int ?? 60
        useAlbumArtColors = defaults.bool(forKey: Keys.useAlbumArtColors)
        prefersDarkAppearance = defaults.bool(forKey: Keys.prefersDarkAppearance)
        launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)
        showOnAllDisplays = defaults.bool(forKey: Keys.showOnAllDisplays)
        particleDensity = defaults.object(forKey: Keys.particleDensity) as? Double ?? 0.7
        glowIntensity = defaults.object(forKey: Keys.glowIntensity) as? Double ?? 0.8
        hasCompletedOnboarding = defaults.bool(forKey: Keys.hasCompletedOnboarding)
        fadeDuration = defaults.object(forKey: Keys.fadeDuration) as? Double ?? 0.6
    }
}
