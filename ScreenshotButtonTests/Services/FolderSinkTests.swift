import CoreGraphics
import Foundation
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("FolderSink")
struct FolderSinkTests {
    private static let folder = URL(fileURLWithPath: "/tmp/FolderSinkTests", isDirectory: true)
    private static let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeSink(
        writer: FakeFileWriter = FakeFileWriter(),
        notifier: FakeNotifying = FakeNotifying()
    ) -> FolderSink {
        FolderSink(
            writer: writer,
            notifier: notifier,
            folderProvider: { Self.folder },
            nowProvider: { Self.fixedDate }
        )
    }

    @Test("Writes a timestamped PNG into the configured folder")
    func writesTimestampedPngIntoFolder() throws {
        let writer = FakeFileWriter()
        let sink = makeSink(writer: writer)

        let url = try sink.deliver(FakeScreenshotManager.makeDummy())

        #expect(writer.writtenURL == url)
        #expect(url.deletingLastPathComponent().path == Self.folder.path)
        #expect(url.lastPathComponent == ScreenshotFilename.make(at: Self.fixedDate))
        #expect(writer.writtenData?.isEmpty == false)
    }

    @Test("Creates the destination folder before writing")
    func createsDestinationFolder() throws {
        let writer = FakeFileWriter()
        let sink = makeSink(writer: writer)

        _ = try sink.deliver(FakeScreenshotManager.makeDummy())

        #expect(writer.createdDirectories == [Self.folder])
    }

    @Test("Posts one notification naming the folder and the file")
    func postsSuccessNotification() throws {
        let notifier = FakeNotifying()
        let sink = makeSink(notifier: notifier)

        let url = try sink.deliver(FakeScreenshotManager.makeDummy())

        #expect(notifier.posts == [
            RecordedPost(
                title: "Screenshot saved to \(Self.folder.lastPathComponent)",
                body: url.lastPathComponent)
        ])
    }

    @Test("Write failure propagates and posts no notification")
    func writeFailurePropagatesWithoutNotification() {
        let writer = FakeFileWriter()
        writer.writeError = FakeFileWriter.StubError()
        let notifier = FakeNotifying()
        let sink = makeSink(writer: writer, notifier: notifier)

        #expect(throws: FakeFileWriter.StubError.self) {
            try sink.deliver(FakeScreenshotManager.makeDummy())
        }
        #expect(notifier.posts.isEmpty)
    }

    @Test("Directory-creation failure propagates and posts no notification")
    func createDirectoryFailurePropagatesWithoutNotification() {
        let writer = FakeFileWriter()
        writer.createDirectoryError = FakeFileWriter.StubError()
        let notifier = FakeNotifying()
        let sink = makeSink(writer: writer, notifier: notifier)

        #expect(throws: FakeFileWriter.StubError.self) {
            try sink.deliver(FakeScreenshotManager.makeDummy())
        }
        #expect(notifier.posts.isEmpty)
        #expect(writer.writtenURL == nil)
    }
}
