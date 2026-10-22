import Foundation

enum LyricsError: LocalizedError {
    case noResult
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .noResult: return "没有找到匹配歌词"
        case .invalidResponse: return "歌词服务返回了无法识别的数据"
        }
    }
}

protocol LyricsProvider {
    var name: String { get }
    func lyrics(for track: Track) async throws -> LyricsDocument
}

struct LRCLIBProvider: LyricsProvider {
    let name = "LRCLIB"
    private let baseURL = URL(string: "https://lrclib.net/api")!

    func lyrics(for track: Track) async throws -> LyricsDocument {
        if let exact = try? await exactMatch(for: track), let document = document(from: exact, track: track) {
            return document
        }

        let results = try await search(for: track)
        guard let best = results.max(by: { score($0, for: track) < score($1, for: track) }),
              score(best, for: track) >= 1.2,
              let document = document(from: best, track: track) else {
            throw LyricsError.noResult
        }
        return document
    }

    private func exactMatch(for track: Track) async throws -> LRCLIBResult {
        var components = URLComponents(url: baseURL.appendingPathComponent("get"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            .init(name: "track_name", value: track.title),
            .init(name: "artist_name", value: track.artist),
            .init(name: "album_name", value: track.album),
            .init(name: "duration", value: String(Int(track.duration.rounded())))
        ]
        return try await request(components.url!, as: LRCLIBResult.self)
    }

    private func search(for track: Track) async throws -> [LRCLIBResult] {
        var components = URLComponents(url: baseURL.appendingPathComponent("search"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            .init(name: "track_name", value: track.title),
            .init(name: "artist_name", value: track.artist)
        ]
        return try await request(components.url!, as: [LRCLIBResult].self)
    }

    private func request<T: Decodable>(_ url: URL, as type: T.Type) async throws -> T {
        var request = URLRequest(url: url)
        request.setValue("LyricFlow/0.1 (macOS lyrics app)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 12
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw LyricsError.noResult
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func document(from result: LRCLIBResult, track: Track) -> LyricsDocument? {
        if let synced = result.syncedLyrics {
            let lines = LRCParser.parse(synced)
            if !lines.isEmpty { return LyricsDocument(lines: lines, sourceName: name, isSynced: true) }
        }
        if let plain = result.plainLyrics {
            let lines = LRCParser.approximatePlainLyrics(plain, duration: track.duration)
            if !lines.isEmpty { return LyricsDocument(lines: lines, sourceName: name, isSynced: false) }
        }
        return nil
    }

    private func score(_ result: LRCLIBResult, for track: Track) -> Double {
        var value = similarity(result.trackName, track.title) + similarity(result.artistName, track.artist)
        if !track.album.isEmpty, similarity(result.albumName, track.album) > 0.8 { value += 0.3 }
        if let duration = result.duration, track.duration > 0 {
            let difference = abs(duration - track.duration)
            value += max(0, 0.6 - difference / 20)
        }
        if result.syncedLyrics != nil { value += 0.4 }
        return value
    }

    private func similarity(_ lhs: String, _ rhs: String) -> Double {
        let a = normalized(lhs)
        let b = normalized(rhs)
        if a == b { return 1 }
        if a.contains(b) || b.contains(a) { return 0.8 }
        let left = Set(a.split(separator: " "))
        let right = Set(b.split(separator: " "))
        guard !left.isEmpty || !right.isEmpty else { return 0 }
        return Double(left.intersection(right).count) / Double(left.union(right).count)
    }

    private func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }
}

struct NetEaseProvider: LyricsProvider {
    let name = "网易云音乐"

    func lyrics(for track: Track) async throws -> LyricsDocument {
        let candidates = try await search(track)
        guard let best = candidates.max(by: { score($0, track) < score($1, track) }),
              score(best, track) >= 1.15 else {
            throw LyricsError.noResult
        }

        var components = URLComponents(string: "https://music.163.com/api/song/lyric")!
        components.queryItems = [
            .init(name: "id", value: String(best.id)),
            .init(name: "lv", value: "-1"),
            .init(name: "kv", value: "-1"),
            .init(name: "tv", value: "-1")
        ]
        let payload = try await requestJSON(components.url!)
        let body = (payload["data"] as? [String: Any]) ?? payload
        guard let lrc = body["lrc"] as? [String: Any],
              let text = lrc["lyric"] as? String else {
            throw LyricsError.noResult
        }
        let lines = LRCParser.parse(text)
        guard !lines.isEmpty else { throw LyricsError.noResult }
        return LyricsDocument(lines: lines, sourceName: name, isSynced: true)
    }

    private func search(_ track: Track) async throws -> [Candidate] {
        var components = URLComponents(string: "https://music.163.com/api/cloudsearch/pc")!
        components.queryItems = [
            .init(name: "s", value: "\(track.title) \(track.artist)"),
            .init(name: "type", value: "1"),
            .init(name: "limit", value: "12"),
            .init(name: "offset", value: "0")
        ]
        let payload = try await requestJSON(components.url!)
        guard let result = payload["result"] as? [String: Any],
              let songs = result["songs"] as? [[String: Any]] else {
            throw LyricsError.noResult
        }

        return songs.compactMap { song in
            guard let id = integer(song["id"]), let title = song["name"] as? String else { return nil }
            let artistValues = (song["ar"] as? [[String: Any]]) ?? (song["artists"] as? [[String: Any]]) ?? []
            let artist = artistValues.compactMap { $0["name"] as? String }.joined(separator: "/")
            let albumValue = (song["al"] as? [String: Any]) ?? (song["album"] as? [String: Any]) ?? [:]
            let album = albumValue["name"] as? String ?? ""
            let durationMS = double(song["dt"]) ?? double(song["duration"]) ?? 0
            return Candidate(id: id, title: title, artist: artist, album: album, duration: durationMS / 1000)
        }
    }

    private func requestJSON(_ url: URL) async throws -> [String: Any] {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("https://music.163.com/", forHTTPHeaderField: "Referer")
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X) LyricFlow/0.1", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LyricsError.invalidResponse
        }
        return json
    }

    private func score(_ candidate: Candidate, _ track: Track) -> Double {
        var result = similarity(candidate.title, track.title) + similarity(candidate.artist, track.artist)
        if !track.album.isEmpty, similarity(candidate.album, track.album) > 0.75 { result += 0.25 }
        if track.duration > 0, candidate.duration > 0 {
            result += max(0, 0.55 - abs(candidate.duration - track.duration) / 18)
        }
        return result
    }

    private func similarity(_ lhs: String, _ rhs: String) -> Double {
        let a = normalized(lhs)
        let b = normalized(rhs)
        if a == b { return 1 }
        if a.contains(b) || b.contains(a) { return 0.82 }
        let left = Set(a.split(separator: " "))
        let right = Set(b.split(separator: " "))
        guard !left.isEmpty || !right.isEmpty else { return 0 }
        return Double(left.intersection(right).count) / Double(left.union(right).count)
    }

    private func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .replacingOccurrences(of: #"[\(（\[【].*?[\)）\]】]"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"[^\p{L}\p{N}]+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private func integer(_ value: Any?) -> Int64? {
        if let number = value as? NSNumber { return number.int64Value }
        if let string = value as? String { return Int64(string) }
        return nil
    }

    private func double(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) }
        return nil
    }

    private struct Candidate {
        let id: Int64
        let title: String
        let artist: String
        let album: String
        let duration: Double
    }
}

private struct LRCLIBResult: Codable {
    let id: Int?
    let trackName: String
    let artistName: String
    let albumName: String
    let duration: Double?
    let instrumental: Bool?
    let plainLyrics: String?
    let syncedLyrics: String?
}

final class LyricsService {
    private let providers: [any LyricsProvider]
    private let cache: LyricsCache

    init(providers: [any LyricsProvider] = [LRCLIBProvider(), NetEaseProvider()]) {
        self.providers = providers
        self.cache = LyricsCache()
    }

    func lyrics(for track: Track, ignoringCache: Bool = false) async throws -> LyricsDocument {
        if !ignoringCache, let cached = cache.load(for: track) { return cached }

        var lastError: Error = LyricsError.noResult
        for provider in providers {
            do {
                let document = try await provider.lyrics(for: track)
                cache.save(document, for: track)
                return document
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    func removeCachedLyrics(for track: Track) {
        cache.remove(for: track)
    }
}

private final class LyricsCache {
    private let directory: URL

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        directory = support.appendingPathComponent("LyricFlow/Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func load(for track: Track) -> LyricsDocument? {
        guard let data = try? Data(contentsOf: url(for: track)) else { return nil }
        return try? JSONDecoder().decode(LyricsDocument.self, from: data)
    }

    func save(_ document: LyricsDocument, for track: Track) {
        guard let data = try? JSONEncoder().encode(document) else { return }
        try? data.write(to: url(for: track), options: .atomic)
    }

    func remove(for track: Track) {
        try? FileManager.default.removeItem(at: url(for: track))
    }

    private func url(for track: Track) -> URL {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in track.lookupIdentity.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return directory.appendingPathComponent(String(hash, radix: 16)).appendingPathExtension("json")
    }
}
