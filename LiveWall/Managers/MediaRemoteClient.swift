import Foundation
import AppKit

/// Dynamic loader for Apple's private MediaRemote framework.
/// Used to read system-wide Now Playing info from any media app.
/// Note: This uses private APIs and is suitable for direct distribution outside the Mac App Store.
final class MediaRemoteClient {
    typealias GetNowPlayingInfo = @convention(c) (DispatchQueue, @escaping (CFDictionary?) -> Void) -> Void
    typealias GetNowPlayingApplicationPID = @convention(c) (DispatchQueue, @escaping (Int32) -> Void) -> Void
    typealias RegisterNotifications = @convention(c) (DispatchQueue) -> Void

    private var handle: UnsafeMutableRawPointer?
    private var getNowPlayingInfo: GetNowPlayingInfo?
    private var getNowPlayingApplicationPID: GetNowPlayingApplicationPID?
    private var registerNotifications: RegisterNotifications?

    var isAvailable: Bool { handle != nil && getNowPlayingInfo != nil }

    init() {
        let paths = [
            "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
            "/System/Library/Frameworks/MediaRemote.framework/MediaRemote"
        ]

        for path in paths {
            if let loaded = dlopen(path, RTLD_LAZY) {
                handle = loaded
                break
            }
        }

        guard let handle else { return }

        if let symbol = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo") {
            getNowPlayingInfo = unsafeBitCast(symbol, to: GetNowPlayingInfo.self)
        }
        if let symbol = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationPID") {
            getNowPlayingApplicationPID = unsafeBitCast(symbol, to: GetNowPlayingApplicationPID.self)
        }
        if let symbol = dlsym(handle, "MRMediaRemoteRegisterForNowPlayingNotifications") {
            registerNotifications = unsafeBitCast(symbol, to: RegisterNotifications.self)
        }
    }

    deinit {
        if let handle { dlclose(handle) }
    }

    func registerForNotifications(queue: DispatchQueue = .main) {
        registerNotifications?(queue)
    }

    func fetchNowPlayingInfo(queue: DispatchQueue = .main, completion: @escaping (CFDictionary?) -> Void) {
        guard let getNowPlayingInfo else {
            completion(nil)
            return
        }
        getNowPlayingInfo(queue, completion)
    }

    func fetchApplicationPID(queue: DispatchQueue = .main, completion: @escaping (Int32) -> Void) {
        guard let getNowPlayingApplicationPID else {
            completion(0)
            return
        }
        getNowPlayingApplicationPID(queue, completion)
    }
}

/// Parses MediaRemote and distributed notification payloads into NowPlayingInfo.
enum NowPlayingParser {
    private static let playbackRateKey = "kMRMediaRemoteNowPlayingInfoPlaybackRate"
    private static let titleKey = "kMRMediaRemoteNowPlayingInfoTitle"
    private static let artistKey = "kMRMediaRemoteNowPlayingInfoArtist"
    private static let albumKey = "kMRMediaRemoteNowPlayingInfoAlbum"
    private static let durationKey = "kMRMediaRemoteNowPlayingInfoDuration"
    private static let elapsedKey = "kMRMediaRemoteNowPlayingInfoElapsedTime"
    private static let artworkDataKey = "kMRMediaRemoteNowPlayingInfoArtworkData"

    static func parseMediaRemote(_ dict: NSDictionary) -> NowPlayingInfo {
        let rate = (dict[playbackRateKey] as? NSNumber)?.doubleValue ?? 0
        let title = dict[titleKey] as? String ?? ""
        let artist = dict[artistKey] as? String ?? ""
        let album = dict[albumKey] as? String ?? ""
        let duration = (dict[durationKey] as? NSNumber)?.doubleValue ?? 0
        let elapsed = (dict[elapsedKey] as? NSNumber)?.doubleValue ?? 0

        var artwork: NSImage?
        if let data = dict[artworkDataKey] as? Data {
            artwork = NSImage(data: data)
        }

        return NowPlayingInfo(
            title: title,
            artist: artist,
            album: album,
            artwork: artwork,
            isPlaying: rate > 0,
            playbackRate: rate,
            bundleIdentifier: nil,
            duration: duration,
            elapsedTime: elapsed
        )
    }

    static func parseMusicNotification(_ dict: [String: Any]) -> NowPlayingInfo? {
        guard let state = dict["Player State"] as? String else { return nil }
        let isPlaying = state == "Playing"
        return NowPlayingInfo(
            title: dict["Name"] as? String ?? "",
            artist: dict["Artist"] as? String ?? "",
            album: dict["Album"] as? String ?? "",
            artwork: nil,
            isPlaying: isPlaying,
            playbackRate: isPlaying ? 1 : 0,
            bundleIdentifier: "com.apple.Music",
            duration: (dict["Total Time"] as? NSNumber)?.doubleValue ?? 0,
            elapsedTime: (dict["Player Position"] as? NSNumber)?.doubleValue ?? 0
        )
    }

    static func parseSpotifyNotification(_ dict: [String: Any]) -> NowPlayingInfo? {
        let isPlaying = (dict["Playing"] as? Bool) ?? false
        return NowPlayingInfo(
            title: dict["Track Name"] as? String ?? "",
            artist: dict["Artist Name"] as? String ?? "",
            album: dict["Album Name"] as? String ?? "",
            artwork: nil,
            isPlaying: isPlaying,
            playbackRate: isPlaying ? 1 : 0,
            bundleIdentifier: "com.spotify.client",
            duration: (dict["Duration"] as? NSNumber)?.doubleValue ?? 0,
            elapsedTime: (dict["Playback Position"] as? NSNumber)?.doubleValue ?? 0
        )
    }
}
