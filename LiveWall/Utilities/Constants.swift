import CoreGraphics
import Foundation

enum Constants {
    static let appName = "LiveWall"
    static let bundleIdentifier = "com.livewall.app"
    static let fftSize = 512
    static let spectrumBarCount = 64
    static let waveformSampleCount = 256
    static let particleCount = 2048
    static let themeInterpolationSpeed: Float = 0.04
    static let audioSmoothingFactor: Float = 0.35
    static let idleAudioThreshold: Float = 0.008
    static let mediaPlaybackGracePeriod: TimeInterval = 3.0

    /// Window level for live wallpaper — behind desktop icons.
    static let wallpaperWindowLevel = Int(CGWindowLevelForKey(.desktopWindow))

    /// Distributed notification names used by common media apps.
    enum Notifications {
        static let musicPlayerInfo = "com.apple.Music.playerInfo"
        static let spotifyPlaybackState = "com.spotify.client.PlaybackStateChanged"
        static let spotifyPlaybackPosition = "com.spotify.client.PlaybackPositionChanged"
    }
}
