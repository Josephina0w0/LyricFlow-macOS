import XCTest
@testable import LyricFlow

final class LRCParserTests: XCTestCase {
    func testParsesCentisecondsAndMilliseconds() {
        let text = "[00:01.25]第一行\n[01:02.345]第二行"
        let lines = LRCParser.parse(text)
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines[0].time, 1.25, accuracy: 0.001)
        XCTAssertEqual(lines[1].time, 62.345, accuracy: 0.001)
    }

    func testParsesMultipleTimestampsOnOneLine() {
        let lines = LRCParser.parse("[00:10.00][00:20.00]副歌")
        XCTAssertEqual(lines.map(\.time), [10, 20])
        XCTAssertEqual(lines.map(\.text), ["副歌", "副歌"])
    }

    func testActiveLineUsesLatestPastTimestamp() {
        let lines = [
            LyricLine(time: 1, text: "a"),
            LyricLine(time: 2, text: "b"),
            LyricLine(time: 3, text: "c")
        ]
        XCTAssertNil(LRCParser.activeLineIndex(at: 0.9, in: lines))
        XCTAssertEqual(LRCParser.activeLineIndex(at: 2.5, in: lines), 1)
        XCTAssertEqual(LRCParser.activeLineIndex(at: 99, in: lines), 2)
    }
}
