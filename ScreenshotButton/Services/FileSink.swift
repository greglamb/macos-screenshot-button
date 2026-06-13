import CoreGraphics
import Foundation

@MainActor
struct FileSink {
    static let folderName = "ScreenshotButton"

    let writer: any FileWriting
    let opener: any PreviewOpening
    let nowProvider: () -> Date
    let tempDirectoryProvider: () -> URL

    init(
        writer: any FileWriting = SystemFileWriter(),
        opener: any PreviewOpening = SystemPreviewOpener(),
        nowProvider: @escaping () -> Date = Date.init,
        tempDirectoryProvider: @escaping () -> URL = { URL(fileURLWithPath: NSTemporaryDirectory()) }
    ) {
        self.writer = writer
        self.opener = opener
        self.nowProvider = nowProvider
        self.tempDirectoryProvider = tempDirectoryProvider
    }

    @discardableResult
    func deliver(_ image: CGImage) async throws -> URL {
        let folder = tempDirectoryProvider().appendingPathComponent(Self.folderName, isDirectory: true)
        try writer.createDirectory(at: folder)

        let url = folder.appendingPathComponent(ScreenshotFilename.make(at: nowProvider()))

        let data = try PNGEncoder.encode(image)
        try writer.write(data, to: url)
        try await opener.open(url)
        return url
    }
}
