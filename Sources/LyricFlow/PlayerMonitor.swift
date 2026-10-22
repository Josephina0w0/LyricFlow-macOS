import AppKit
import Foundation

final class PlayerMonitor {
    func currentTrack() -> Track? {
        let music = running(bundleIdentifier: "com.apple.Music") ? musicTrack() : nil
        let spotify = running(bundleIdentifier: "com.spotify.client") ? spotifyTrack() : nil

        if music?.isPlaying == true { return music }
        if spotify?.isPlaying == true { return spotify }
        return music ?? spotify
    }

    private func running(bundleIdentifier: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    private func musicTrack() -> Track? {
        let source = #"""
        tell application "Music"
            if player state is stopped then return {"stopped"}
            set t to current track
            return {"ok", (name of t as text), (artist of t as text), (album of t as text), (duration of t as real), (player position as real), (player state as text), (persistent ID of t as text)}
        end tell
        """#
        guard let values = runListScript(source), values.first == "ok", values.count >= 8 else { return nil }
        return Track(
            title: values[1], artist: values[2], album: values[3],
            duration: Double(values[4]) ?? 0, position: Double(values[5]) ?? 0,
            isPlaying: values[6].lowercased().contains("playing"),
            identifier: values[7], player: .music
        )
    }

    private func spotifyTrack() -> Track? {
        let source = #"""
        tell application "Spotify"
            if player state is stopped then return {"stopped"}
            set t to current track
            return {"ok", (name of t as text), (artist of t as text), (album of t as text), (duration of t as text), (player position as text), (player state as text), (id of t as text)}
        end tell
        """#
        guard let values = runListScript(source), values.first == "ok", values.count >= 8 else { return nil }
        return Track(
            title: values[1], artist: values[2], album: values[3],
            duration: (Double(values[4]) ?? 0) / 1000, position: Double(values[5]) ?? 0,
            isPlaying: values[6].lowercased().contains("playing"),
            identifier: values[7], player: .spotify
        )
    }

    private func runListScript(_ source: String) -> [String]? {
        var error: NSDictionary?
        guard let event = NSAppleScript(source: source)?.executeAndReturnError(&error), error == nil else {
            return nil
        }
        guard event.numberOfItems > 0 else { return nil }
        return (1...event.numberOfItems).map { event.atIndex($0)?.stringValue ?? "" }
    }
}
