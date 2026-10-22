import AppKit

final class StatusMenuController: NSObject, NSTextFieldDelegate {
    var onToggleOverlay: (() -> Bool)?
    var onToggleLock: (() -> Bool)?
    var onToggleNextLine: (() -> Bool)?
    var onBackgroundOpacityChanged: ((CGFloat) -> Void)?
    var onOffsetChanged: ((TimeInterval) -> Void)?
    var onReload: (() -> Void)?

    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let nowPlayingItem = NSMenuItem(title: "等待播放…", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "隐藏浮窗歌词", action: #selector(toggleOverlay), keyEquivalent: "l")
    private let lockItem = NSMenuItem(title: "解锁并移动歌词", action: #selector(toggleLock), keyEquivalent: "")
    private let nextLineItem = NSMenuItem(title: "隐藏下一行", action: #selector(toggleNextLine), keyEquivalent: "")
    private let offsetItem = NSMenuItem(title: "时间偏移：+0.0 秒", action: nil, keyEquivalent: "")
    private let opacityField = NSTextField(frame: NSRect(x: 148, y: 5, width: 54, height: 23))
    private var offset: TimeInterval = 0

    override init() {
        super.init()
        statusItem.button?.image = NSImage(systemSymbolName: "music.note.list", accessibilityDescription: "流光歌词")
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.title = "歌词"

        let menu = NSMenu()
        nowPlayingItem.isEnabled = false
        menu.addItem(nowPlayingItem)
        menu.addItem(.separator())
        toggleItem.target = self
        menu.addItem(toggleItem)
        lockItem.target = self
        menu.addItem(lockItem)
        nextLineItem.target = self
        menu.addItem(nextLineItem)
        menu.addItem(makeOpacityItem())
        menu.addItem(actionItem("歌词提前 0.5 秒", #selector(advanceLyrics), key: "["))
        menu.addItem(actionItem("歌词延后 0.5 秒", #selector(delayLyrics), key: "]"))
        menu.addItem(offsetItem)
        menu.addItem(.separator())
        menu.addItem(actionItem("重新查找当前歌词", #selector(reloadLyrics), key: "r"))
        menu.addItem(.separator())
        menu.addItem(actionItem("退出流光歌词", #selector(quit), key: "q"))
        statusItem.menu = menu
    }

    func update(track: Track?, currentLyric: String?) {
        nowPlayingItem.title = track?.displayTitle ?? "等待 Apple Music 或 Spotify 播放…"
        if let lyric = currentLyric, !lyric.isEmpty {
            statusItem.button?.title = lyric
        } else {
            statusItem.button?.title = "歌词"
        }
    }

    func setBackgroundOpacity(_ opacity: CGFloat) {
        opacityField.stringValue = String(Int((opacity * 100).rounded()))
    }

    private func actionItem(_ title: String, _ action: Selector, key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    private func makeOpacityItem() -> NSMenuItem {
        let item = NSMenuItem()
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 242, height: 33))

        let label = NSTextField(labelWithString: "背景深度")
        label.frame = NSRect(x: 14, y: 8, width: 120, height: 18)
        container.addSubview(label)

        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.minimum = 0
        formatter.maximum = 95
        formatter.allowsFloats = false
        opacityField.formatter = formatter
        opacityField.alignment = .right
        opacityField.controlSize = .small
        opacityField.placeholderString = "72"
        opacityField.target = self
        opacityField.action = #selector(backgroundOpacityChanged)
        opacityField.delegate = self
        container.addSubview(opacityField)

        let percent = NSTextField(labelWithString: "%")
        percent.frame = NSRect(x: 208, y: 8, width: 20, height: 18)
        container.addSubview(percent)

        item.view = container
        return item
    }

    @objc private func toggleOverlay() {
        let visible = onToggleOverlay?() ?? true
        toggleItem.title = visible ? "隐藏浮窗歌词" : "显示浮窗歌词"
    }

    @objc private func toggleLock() {
        let locked = onToggleLock?() ?? true
        lockItem.title = locked ? "解锁并移动歌词" : "锁定歌词（鼠标穿透）"
    }

    @objc private func toggleNextLine() {
        let shown = onToggleNextLine?() ?? true
        nextLineItem.title = shown ? "隐藏下一行" : "显示下一行"
    }

    @objc private func backgroundOpacityChanged() {
        applyBackgroundOpacityInput()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard obj.object as? NSTextField === opacityField else { return }
        applyBackgroundOpacityInput()
    }

    private func applyBackgroundOpacityInput() {
        guard let value = Double(opacityField.stringValue) else { return }
        let clamped = min(95, max(0, value))
        opacityField.stringValue = String(Int(clamped.rounded()))
        onBackgroundOpacityChanged?(CGFloat(clamped / 100))
    }

    @objc private func advanceLyrics() { changeOffset(by: 0.5) }
    @objc private func delayLyrics() { changeOffset(by: -0.5) }

    private func changeOffset(by amount: TimeInterval) {
        offset += amount
        offsetItem.title = String(format: "时间偏移：%+.1f 秒", offset)
        onOffsetChanged?(offset)
    }

    @objc private func reloadLyrics() { onReload?() }
    @objc private func quit() { NSApplication.shared.terminate(nil) }
}
