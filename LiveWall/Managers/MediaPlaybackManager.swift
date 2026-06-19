import AppKit
import Combine
import Foundation

/// Monitors system-wide media playback via MediaRemote and distributed notifications.
@MainActor
final class MediaPlaybackManager: ObservableObject {
    @Published private(set) var nowPlaying: NowPlayingInfo = .empty
    @Published private(set) var isMediaActive: Bool = false

    private let mediaRemote = MediaRemoteClient()
    private var observers: [NSObjectProtocol] = []
    private var pollTimer: Timer?
    private var graceTimer: Timer?
    private var lastActiveDate = Date.distantPast

    init() {
        setupObservers()
        startPolling()
        refreshNowPlaying()
    }

    deinit {
        pollTimer?.invalidate()
        graceTimer?.invalidate()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    func refreshNowPlaying() {
        if mediaRemote.isAvailable {
            mediaRemote.fetchNowPlayingInfo { [weak self] info in
                Task { @MainActor in
                    guard let self, let info = info as? NSDictionary else { return }
                    self.apply(NowPlayingParser.parseMediaRemote(info))
                }
            }
        }
    }

    // MARK: - Private

    private func setupObservers() {
        let center = DistributedNotificationCenter.default()

        observers.append(center.addObserver(
            forName: NSNotification.Name(Constants.Notifications.musicPlayerInfo),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let dict = notification.userInfo as? [String: Any],
                  let info = NowPlayingParser.parseMusicNotification(dict) else { return }
            Task { @MainActor in self?.apply(info) }
        })

        observers.append(center.addObserver(
            forName: NSNotification.Name(Constants.Notifications.spotifyPlaybackState),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let dict = notification.userInfo as? [String: Any],
                  let info = NowPlayingParser.parseSpotifyNotification(dict) else { return }
            Task { @MainActor in self?.apply(info) }
        })

        observers.append(center.addObserver(
            forName: NSNotification.Name(Constants.Notifications.spotifyPlaybackPosition),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshNowPlaying() }
        })

        // MediaRemote broadcasts when now playing changes system-wide.
        observers.append(center.addObserver(
            forName: NSNotification.Name("com.apple.Music.playbackState.changed"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshNowPlaying() }
        })

        mediaRemote.registerForNotifications()
    }

    private func startPolling() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshNowPlaying() }
        }
    }

    private func apply(_ info: NowPlayingInfo) {
        nowPlaying = info

        if info.isPlaying {
            lastActiveDate = Date()
            graceTimer?.invalidate()
            isMediaActive = true
        } else if isMediaActive {
            scheduleGracePeriodDeactivation()
        }
    }

    /// Avoid flickering when playback briefly pauses between tracks.
    private func scheduleGracePeriodDeactivation() {
        graceTimer?.invalidate()
        graceTimer = Timer.scheduledTimer(withTimeInterval: Constants.mediaPlaybackGracePeriod, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let elapsed = Date().timeIntervalSince(self.lastActiveDate)
                if elapsed >= Constants.mediaPlaybackGracePeriod {
                    self.isMediaActive = false
                }
            }
        }
    }
}
