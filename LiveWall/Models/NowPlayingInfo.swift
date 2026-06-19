import AppKit
import Foundation

/// Represents the currently playing media from any system source.
struct NowPlayingInfo: Equatable {
    var title: String
    var artist: String
    var album: String
    var artwork: NSImage?
    var isPlaying: Bool
    var playbackRate: Double
    var bundleIdentifier: String?
    var duration: TimeInterval
    var elapsedTime: TimeInterval

    static let empty = NowPlayingInfo(
        title: "",
        artist: "",
        album: "",
        artwork: nil,
        isPlaying: false,
        playbackRate: 0,
        bundleIdentifier: nil,
        duration: 0,
        elapsedTime: 0
    )

    var displayTitle: String {
        if title.isEmpty && artist.isEmpty { return "No Media Playing" }
        if title.isEmpty { return artist }
        return title
    }

    var displaySubtitle: String {
        if artist.isEmpty { return album }
        if album.isEmpty { return artist }
        return "\(artist) — \(album)"
    }
}
