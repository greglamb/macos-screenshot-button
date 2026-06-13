import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeFileWriter: FileWriting {
    struct StubError: Error {}

    var writtenURL: URL?
    var writtenData: Data?
    var createdDirectories: [URL] = []
    var writeError: Error?
    var createDirectoryError: Error?

    nonisolated init() {}

    func write(_ data: Data, to url: URL) throws {
        if let writeError { throw writeError }
        writtenURL = url
        writtenData = data
    }
    func createDirectory(at url: URL) throws {
        if let createDirectoryError { throw createDirectoryError }
        createdDirectories.append(url)
    }
}
