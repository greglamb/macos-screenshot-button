import CoreGraphics
import Foundation

/// Saves captures straight into the user's configured folder — no Preview,
/// no dialogs. Success is confirmed with a notification; failures throw and
/// surface through the caller's capture-failure path.
@MainActor
struct FolderSink {
    let writer: any FileWriting
    let notifier: any Notifying
    let folderProvider: () -> URL
    let nowProvider: () -> Date

    init(
        writer: any FileWriting = SystemFileWriter(),
        notifier: any Notifying,
        folderProvider: @escaping () -> URL = { SaveFolderStore.load(from: .standard) },
        nowProvider: @escaping () -> Date = Date.init
    ) {
        self.writer = writer
        self.notifier = notifier
        self.folderProvider = folderProvider
        self.nowProvider = nowProvider
    }

    @discardableResult
    func deliver(_ image: CGImage) throws -> URL {
        let folder = folderProvider()
        try writer.createDirectory(at: folder)
        let url = folder.appendingPathComponent(ScreenshotFilename.make(at: nowProvider()))
        let data = try PNGEncoder.encode(image)
        try writer.write(data, to: url)
        notifier.post(
            title: "Screenshot saved to \(folder.lastPathComponent)",
            body: url.lastPathComponent
        )
        return url
    }
}
