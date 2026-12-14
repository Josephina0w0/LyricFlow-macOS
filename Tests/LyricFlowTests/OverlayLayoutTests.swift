import XCTest
@testable import LyricFlow

@MainActor
final class OverlayLayoutTests: XCTestCase {
    func testShortLyricsProduceCompactOverlay() {
        let view = LyricsOverlayView(frame: .zero)
        view.currentText = "陪我唱歌"
        view.nextText = "这一句也很短"
        let size = view.requiredSize(maxWidth: 900)
        XCTAssertLessThan(size.width, 260)
        XCTAssertLessThan(size.height, 80)
    }

    func testOverlayWidthTracksLyricLengthUntilMaximum() {
        let view = LyricsOverlayView(frame: .zero)
        view.currentText = "短句"
        let short = view.requiredSize(maxWidth: 600)
        view.currentText = "这是一句明显更长而且需要让浮窗跟着伸长的歌词"
        let long = view.requiredSize(maxWidth: 600)
        XCTAssertGreaterThan(long.width, short.width)
        XCTAssertLessThanOrEqual(long.width, 600)
    }

    func testRoundedCornersRemainTransparentWithoutBorder() {
        let view = LyricsOverlayView(frame: NSRect(x: 0, y: 0, width: 220, height: 70))
        view.currentText = "透明圆角"
        view.nextText = ""
        view.backgroundOpacity = 0.72
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else {
            return XCTFail("无法创建浮窗位图")
        }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let cornerAlpha = bitmap.colorAt(x: 0, y: 0)?.alphaComponent ?? 1
        let backgroundAlpha = bitmap.colorAt(x: 20, y: 35)?.alphaComponent ?? 0
        XCTAssertLessThan(cornerAlpha, 0.02)
        XCTAssertGreaterThan(backgroundAlpha, 0.65)
    }

    func testRepeatedResizingKeepsAStableHorizontalAnchor() {
        let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
        let anchor: CGFloat = 720
        let widths: [CGFloat] = [180, 596, 243, 512, 150, 600, 214]

        for width in widths {
            let origin = OverlayPositioning.originX(
                anchor: anchor,
                width: width,
                visibleFrame: screen
            )
            XCTAssertEqual(origin + width / 2, anchor, accuracy: 0.001)
        }
    }

    func testScreenClampingDoesNotMutateTheStoredAnchor() {
        let screen = NSRect(x: 0, y: 0, width: 1000, height: 700)
        let anchor: CGFloat = 980
        let wideOrigin = OverlayPositioning.originX(anchor: anchor, width: 600, visibleFrame: screen)
        let shortOrigin = OverlayPositioning.originX(anchor: anchor, width: 180, visibleFrame: screen)

        XCTAssertEqual(wideOrigin, 392, accuracy: 0.001)
        XCTAssertEqual(shortOrigin, 812, accuracy: 0.001)
    }
}
