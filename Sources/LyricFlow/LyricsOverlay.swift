import AppKit

final class LyricsOverlayController {
    private let panel: NSPanel
    private let lyricView: LyricsOverlayView
    private var isVisible = true
    private var isLocked = true
    private var showsNextLine = true
    private var lastNextText = ""
    private var hoverTimer: Timer?
    private var isHiddenByPointer = false
    private var horizontalAnchor: CGFloat = 0
    private var anchorScreen: NSScreen?
    private var moveObserver: NSObjectProtocol?
    private var isApplyingLayout = false

    var backgroundOpacity: CGFloat { lyricView.backgroundOpacity }

    init() {
        lyricView = LyricsOverlayView(frame: NSRect(x: 0, y: 0, width: 820, height: 160))
        if let stored = UserDefaults.standard.object(forKey: "backgroundOpacity") as? NSNumber {
            lyricView.backgroundOpacity = min(0.95, max(0, CGFloat(stored.doubleValue)))
        }
        panel = NSPanel(
            contentRect: lyricView.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = lyricView
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isMovableByWindowBackground = true
        panel.ignoresMouseEvents = true
        panel.orderFrontRegardless()
        positionAtBottom()

        moveObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didMoveNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            self?.rememberUserPosition()
        }

        hoverTimer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.updatePointerAvoidance()
        }
        RunLoop.main.add(hoverTimer!, forMode: .common)
    }

    deinit {
        hoverTimer?.invalidate()
        if let moveObserver {
            NotificationCenter.default.removeObserver(moveObserver)
        }
    }

    func update(current: String, next: String, source: String? = nil) {
        lyricView.currentText = current
        lastNextText = next
        lyricView.nextText = showsNextLine ? next : ""
        lyricView.sourceText = source ?? ""
        resizeToFit()
    }

    func toggle() -> Bool {
        isVisible.toggle()
        if isVisible {
            isHiddenByPointer = false
            panel.orderFrontRegardless()
            updatePointerAvoidance()
        } else {
            panel.orderOut(nil)
        }
        return isVisible
    }

    func show() {
        isVisible = true
        panel.orderFrontRegardless()
    }

    func toggleLock() -> Bool {
        isLocked.toggle()
        panel.ignoresMouseEvents = isLocked
        if isLocked {
            rememberUserPosition()
        }
        if !isLocked, isHiddenByPointer {
            isHiddenByPointer = false
            if isVisible { panel.orderFrontRegardless() }
        }
        return isLocked
    }

    func toggleNextLine() -> Bool {
        showsNextLine.toggle()
        lyricView.nextText = showsNextLine ? lastNextText : ""
        resizeToFit()
        return showsNextLine
    }

    func setBackgroundOpacity(_ opacity: CGFloat) {
        let value = min(0.95, max(0, opacity))
        lyricView.backgroundOpacity = value
        UserDefaults.standard.set(Double(value), forKey: "backgroundOpacity")
    }

    private func updatePointerAvoidance() {
        guard isVisible, isLocked else { return }
        let pointerIsOverLyrics = panel.frame.insetBy(dx: -3, dy: -3).contains(NSEvent.mouseLocation)
        if pointerIsOverLyrics, !isHiddenByPointer {
            isHiddenByPointer = true
            panel.orderOut(nil)
        } else if !pointerIsOverLyrics, isHiddenByPointer {
            isHiddenByPointer = false
            panel.orderFrontRegardless()
        }
    }

    private func resizeToFit() {
        let screen = anchorScreen ?? panel.screen ?? NSScreen.main
        let maxWidth = min(900, max(360, (screen?.visibleFrame.width ?? 1200) * 0.62))
        let target = lyricView.requiredSize(maxWidth: maxWidth)
        let oldFrame = panel.frame
        let visibleFrame = screen?.visibleFrame ?? oldFrame
        let newOrigin = NSPoint(
            x: OverlayPositioning.originX(
                anchor: horizontalAnchor,
                width: target.width,
                visibleFrame: visibleFrame
            ),
            y: oldFrame.minY
        )
        isApplyingLayout = true
        panel.setFrame(NSRect(origin: newOrigin, size: target), display: true, animate: false)
        lyricView.frame = NSRect(origin: .zero, size: target)
        isApplyingLayout = false
    }

    private func positionAtBottom() {
        guard let visible = NSScreen.main?.visibleFrame else { return }
        let frame = panel.frame
        horizontalAnchor = visible.midX
        anchorScreen = NSScreen.main
        isApplyingLayout = true
        panel.setFrameOrigin(NSPoint(x: horizontalAnchor - frame.width / 2, y: visible.minY + 54))
        isApplyingLayout = false
    }

    private func rememberUserPosition() {
        guard !isApplyingLayout else { return }
        horizontalAnchor = panel.frame.midX
        anchorScreen = panel.screen ?? anchorScreen
    }
}

enum OverlayPositioning {
    private static let screenInset: CGFloat = 8

    static func originX(anchor: CGFloat, width: CGFloat, visibleFrame: NSRect) -> CGFloat {
        let preferred = anchor - width / 2
        let minimum = visibleFrame.minX + screenInset
        let maximum = visibleFrame.maxX - width - screenInset
        guard maximum >= minimum else { return visibleFrame.midX - width / 2 }
        return min(max(preferred, minimum), maximum)
    }
}

final class LyricsOverlayView: NSView {
    var currentText = "等待播放…" { didSet { needsDisplay = true } }
    var nextText = "" { didSet { needsDisplay = true } }
    var sourceText = "" { didSet { needsDisplay = true } }
    var backgroundOpacity: CGFloat = 0.72 { didSet { needsDisplay = true } }

    private let horizontalPadding: CGFloat = 14
    private let verticalPadding: CGFloat = 5
    private let lineSpacing: CGFloat = 0
    private let safetyInset: CGFloat = 4
    private let currentFont = NSFont.systemFont(ofSize: 20, weight: .semibold)
    private let nextFont = NSFont.systemFont(ofSize: 15, weight: .regular)

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let backgroundRect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let backgroundPath = NSBezierPath(roundedRect: backgroundRect, xRadius: 13, yRadius: 13)
        NSColor.black.withAlphaComponent(backgroundOpacity).setFill()
        backgroundPath.fill()

        let contentWidth = max(1, bounds.width - horizontalPadding * 2)
        let current = attributed(currentText, font: currentFont, color: .white, strokeWidth: -0.35)
        let next = attributed(nextText, font: nextFont, color: NSColor.white.withAlphaComponent(0.72), strokeWidth: -0.25)
        let currentHeight = measuredHeight(current, width: contentWidth)
        let nextHeight = nextText.isEmpty ? 0 : measuredHeight(next, width: contentWidth)

        var y = verticalPadding + safetyInset
        current.draw(with: NSRect(x: horizontalPadding, y: y, width: contentWidth, height: currentHeight),
                     options: [.usesLineFragmentOrigin, .usesFontLeading])
        y += currentHeight
        if !nextText.isEmpty {
            y += lineSpacing
            next.draw(with: NSRect(x: horizontalPadding, y: y, width: contentWidth, height: nextHeight),
                      options: [.usesLineFragmentOrigin, .usesFontLeading])
        }

    }

    func requiredSize(maxWidth: CGFloat) -> NSSize {
        let currentNatural = attributed(currentText, font: currentFont, color: .white, strokeWidth: -0.35).size().width
        let nextNatural = attributed(nextText, font: nextFont, color: .white, strokeWidth: -0.25).size().width
        let naturalWidth = ceil(max(currentNatural, nextNatural) + horizontalPadding * 2 + safetyInset * 2)
        let width = min(maxWidth, max(150, naturalWidth))
        let contentWidth = width - horizontalPadding * 2
        let current = attributed(currentText, font: currentFont, color: .white, strokeWidth: -0.35)
        let next = attributed(nextText, font: nextFont, color: .white, strokeWidth: -0.25)
        let currentHeight = measuredHeight(current, width: contentWidth)
        let nextHeight = nextText.isEmpty ? 0 : measuredHeight(next, width: contentWidth)
        let spacing = nextText.isEmpty ? 0 : lineSpacing
        // Extra safety space protects glyph ascenders/descenders, strokes and font-leading
        // during live font changes and prevents the second line from being clipped.
        let height = ceil(verticalPadding * 2 + safetyInset * 2 + currentHeight + spacing + nextHeight)
        return NSSize(width: width, height: max(34, height))
    }

    private func attributed(
        _ text: String,
        font: NSFont,
        color: NSColor,
        strokeWidth: CGFloat,
        alignment: NSTextAlignment = .center
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 1
        return NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph,
            .strokeColor: NSColor.black.withAlphaComponent(0.86),
            .strokeWidth: strokeWidth,
            .shadow: textShadow
        ])
    }

    private var textShadow: NSShadow {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.75)
        shadow.shadowBlurRadius = 2
        shadow.shadowOffset = NSSize(width: 0, height: 0.5)
        return shadow
    }

    private func measuredHeight(_ text: NSAttributedString, width: CGFloat) -> CGFloat {
        ceil(text.boundingRect(
            with: NSSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        ).height) + safetyInset
    }
}
