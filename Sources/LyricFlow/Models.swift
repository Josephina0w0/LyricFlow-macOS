import Foundation

struct Track: Equatable, Codable {
    enum Player: String, Codable {
        case music = "Apple Music"
        case spotify = "Spotify"
    }

    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let position: TimeInterval
    let isPlaying: Bool
    let identifier: String
    let player: Player

    var lookupIdentity: String {
        [player.rawValue, identifier, title, artist, album, String(Int(duration.rounded()))]
            .joined(separator: "|")
    }

    var displayTitle: String {
        artist.isEmpty ? title : "\(title) — \(artist)"
    }
}

struct LyricLine: Equatable, Codable {
    let time: TimeInterval
    let text: String
}

struct LyricsDocument: Codable {
    let lines: [LyricLine]
    let sourceName: String
    let isSynced: Bool
}

enum LyricState: Equatable {
    case waiting
    case loading(Track)
    case ready(Track, current: String, next: String)
    case unavailable(Track, message: String)
}
