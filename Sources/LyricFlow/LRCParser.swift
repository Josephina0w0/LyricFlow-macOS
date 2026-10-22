import Foundation

enum LRCParser {
    private static let timestamp = try! NSRegularExpression(
        pattern: #"\[(\d{1,3}):(\d{2})(?:[\.:](\d{1,3}))?\]"#
    )

    static func parse(_ text: String) -> [LyricLine] {
        var result: [LyricLine] = []

        for rawLine in text.components(separatedBy: .newlines) {
            let range = NSRange(rawLine.startIndex..<rawLine.endIndex, in: rawLine)
            let matches = timestamp.matches(in: rawLine, range: range)
            guard !matches.isEmpty else { continue }

            let lyricStart = matches.compactMap { Range($0.range, in: rawLine)?.upperBound }.max()
                ?? rawLine.startIndex
            let lyric = String(rawLine[lyricStart...]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !lyric.isEmpty else { continue }

            for match in matches {
                guard
                    let minuteRange = Range(match.range(at: 1), in: rawLine),
                    let secondRange = Range(match.range(at: 2), in: rawLine),
                    let minutes = Double(rawLine[minuteRange]),
                    let seconds = Double(rawLine[secondRange])
                else { continue }

                var fraction = 0.0
                if let fractionRange = Range(match.range(at: 3), in: rawLine) {
                    let digits = String(rawLine[fractionRange])
                    if let value = Double(digits) {
                        fraction = value / pow(10.0, Double(digits.count))
                    }
                }
                result.append(LyricLine(time: minutes * 60 + seconds + fraction, text: lyric))
            }
        }

        return result.sorted {
            if $0.time == $1.time { return $0.text < $1.text }
            return $0.time < $1.time
        }
    }

    static func approximatePlainLyrics(_ text: String, duration: TimeInterval) -> [LyricLine] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !lines.isEmpty else { return [] }

        let usableDuration = max(duration - 8, Double(lines.count) * 2.5)
        let interval = usableDuration / Double(lines.count)
        return lines.enumerated().map { index, line in
            LyricLine(time: 4 + Double(index) * interval, text: line)
        }
    }

    static func activeLineIndex(at position: TimeInterval, in lines: [LyricLine]) -> Int? {
        guard !lines.isEmpty, position >= lines[0].time else { return nil }
        var low = 0
        var high = lines.count
        while low < high {
            let middle = (low + high) / 2
            if lines[middle].time <= position {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return max(0, low - 1)
    }
}
