import AppKit
import Combine
import Foundation

/// Monitors system-wide media playback via MediaRemote and distributed notifications.
@MainActor
final class MediaPlaybackManager: ObservableObject {
    @Published private(set) var nowPlaying: NowPlayingInfo = .empty
    @Published private(set) var isMediaActive: Bool = false

    private let mediaRemote = MediaRemoteClient()
    private var subscriptions = Set<AnyCancellable>()
    private var graceTimer: AnyCancellable?
    private var enabled = false

    func setEnabled(_ enabled: Bool) {
        guard self.enabled != enabled else { return }
        self.enabled = enabled
        if enabled {
            setupObservers()
            if mediaRemote.isAvailable {
                Timer.publish(every: 1, tolerance: 0.2, on: .main, in: .common)
                    .autoconnect()
                    .sink { [weak self] _ in self?.refreshNowPlaying() }
                    .store(in: &subscriptions)
                refreshNowPlaying()
            }
        } else {
            subscriptions.removeAll()
            graceTimer = nil
            isMediaActive = false
            nowPlaying = .empty
        }
    }

    private func refreshNowPlaying() {
        mediaRemote.fetchNowPlayingInfo { [weak self] info in
            // The MediaRemote bridge requests delivery on the main queue.
            MainActor.assumeIsolated {
                guard let self, self.enabled else { return }
                guard let info, CFDictionaryGetCount(info) > 0 else {
                    if self.nowPlaying.bundleIdentifier == nil { self.apply(.empty) }
                    return
                }
                self.apply(NowPlayingParser.parseMediaRemote(info as NSDictionary))
            }
        }
    }

    private func setupObservers() {
        let center = DistributedNotificationCenter.default()
        let music = Constants.Notifications.musicPlayerInfo
        let spotify = Constants.Notifications.spotifyPlaybackState
        for name in [music, spotify] {
            center.publisher(for: Notification.Name(name))
                .receive(on: DispatchQueue.main)
                .sink { [weak self] notification in
                    guard let dict = notification.userInfo as? [String: Any] else { return }
                    let info = name == music ? NowPlayingParser.parseMusicNotification(dict)
                                             : NowPlayingParser.parseSpotifyNotification(dict)
                    if let info { self?.apply(info) }
                }
                .store(in: &subscriptions)
        }
        for name in [Constants.Notifications.spotifyPlaybackPosition, "com.apple.Music.playbackState.changed"] {
            center.publisher(for: Notification.Name(name))
                .receive(on: DispatchQueue.main)
                .sink { [weak self] _ in self?.refreshNowPlaying() }
                .store(in: &subscriptions)
        }
    }

    private func apply(_ info: NowPlayingInfo) {
        guard enabled else { return }
        if info.title != nowPlaying.title || info.artist != nowPlaying.artist ||
            info.album != nowPlaying.album || info.isPlaying != nowPlaying.isPlaying ||
            (info.artwork == nil) != (nowPlaying.artwork == nil) {
            nowPlaying = info
        }

        if info.isPlaying {
            graceTimer = nil
            if !isMediaActive { isMediaActive = true }
        } else if isMediaActive && graceTimer == nil {
            // Repeated paused updates must not postpone the original deadline.
            graceTimer = Just(())
                .delay(for: .seconds(Constants.mediaPlaybackGracePeriod), scheduler: DispatchQueue.main)
                .sink { [weak self] in
                    self?.graceTimer = nil
                    self?.isMediaActive = false
                }
        }
    }
}
