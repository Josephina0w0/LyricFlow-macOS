import AppKit
import Foundation

@main
struct LyricFlowMain {
    static func main() {
        let application = NSApplication.shared
        application.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        application.delegate = delegate
        application.run()
        withExtendedLifetime(delegate) {}
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let monitor = PlayerMonitor()
    private let lyricsService = LyricsService()
    private var overlay: LyricsOverlayController!
    private var statusMenu: StatusMenuController!
    private var timer: Timer?
    private var currentTrack: Track?
    private var document: LyricsDocument?
    private var loadTask: Task<Void, Never>?
    private var offset: TimeInterval = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        overlay = LyricsOverlayController()
        statusMenu = StatusMenuController()
        statusMenu.onToggleOverlay = { [weak self] in self?.overlay.toggle() ?? true }
        statusMenu.onToggleLock = { [weak self] in self?.overlay.toggleLock() ?? true }
        statusMenu.onToggleNextLine = { [weak self] in self?.overlay.toggleNextLine() ?? true }
        statusMenu.onBackgroundOpacityChanged = { [weak self] in self?.overlay.setBackgroundOpacity($0) }
        statusMenu.onOffsetChanged = { [weak self] in self?.offset = $0 }
        statusMenu.onReload = { [weak self] in self?.reloadCurrentTrack() }
        statusMenu.setBackgroundOpacity(overlay.backgroundOpacity)

        timer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollPlayer() }
        }
        RunLoop.main.add(timer!, forMode: .common)
        pollPlayer()
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        loadTask?.cancel()
    }

    private func pollPlayer() {
        guard let track = monitor.currentTrack() else {
            currentTrack = nil
            document = nil
            overlay.update(current: "等待播放…", next: "打开 Apple Music 或 Spotify 即可自动显示歌词")
            statusMenu.update(track: nil, currentLyric: nil)
            return
        }

        if track.lookupIdentity != currentTrack?.lookupIdentity {
            currentTrack = track
            document = nil
            loadLyrics(for: track)
        } else {
            currentTrack = track
        }
        updateDisplayedLyrics(for: track)
    }

    private func loadLyrics(for track: Track, ignoringCache: Bool = false) {
        loadTask?.cancel()
        overlay.update(current: "正在查找歌词…", next: track.displayTitle)
        statusMenu.update(track: track, currentLyric: nil)

        let identity = track.lookupIdentity
        loadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await lyricsService.lyrics(for: track, ignoringCache: ignoringCache)
                guard !Task.isCancelled, currentTrack?.lookupIdentity == identity else { return }
                document = result
                if let latest = currentTrack { updateDisplayedLyrics(for: latest) }
            } catch {
                guard !Task.isCancelled, currentTrack?.lookupIdentity == identity else { return }
                document = nil
                overlay.update(current: "暂时没有找到歌词", next: "可从菜单栏选择“重新查找当前歌词”")
                statusMenu.update(track: track, currentLyric: nil)
            }
        }
    }

    private func updateDisplayedLyrics(for track: Track) {
        guard let document else { return }
        let position = max(0, track.position + offset)
        guard let index = LRCParser.activeLineIndex(at: position, in: document.lines) else {
            let next = document.lines.first?.text ?? ""
            overlay.update(current: "♪ \(track.displayTitle)", next: next, source: sourceLabel(document))
            statusMenu.update(track: track, currentLyric: nil)
            return
        }
        let current = document.lines[index].text
        let next = index + 1 < document.lines.count ? document.lines[index + 1].text : ""
        overlay.update(current: current, next: next, source: sourceLabel(document))
        statusMenu.update(track: track, currentLyric: current)
    }

    private func sourceLabel(_ document: LyricsDocument) -> String {
        document.isSynced ? document.sourceName : "\(document.sourceName) · 非逐行同步"
    }

    private func reloadCurrentTrack() {
        guard let track = currentTrack else { return }
        lyricsService.removeCachedLyrics(for: track)
        loadLyrics(for: track, ignoringCache: true)
    }
}
