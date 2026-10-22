import AppKit

@main
struct PreviewMain {
    static func main() throws {
        let view = LyricsOverlayView(frame: .zero)
        view.currentText = "我想我很适合 当一个歌颂者"
        view.nextText = "青春在风中飘着"
        let size = view.requiredSize(maxWidth: 900)
        view.frame = NSRect(origin: .zero, size: size)

        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        bitmap.size = size
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let png = bitmap.representation(using: .png, properties: [:]) else { return }

        let output = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("preview/compact-overlay.png")
        try FileManager.default.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: output, options: .atomic)
        print("\(Int(size.width))x\(Int(size.height)) \(output.path)")
    }
}
