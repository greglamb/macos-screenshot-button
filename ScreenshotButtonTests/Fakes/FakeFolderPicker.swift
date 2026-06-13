import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeFolderPicker: FolderPicking {
    var result: URL?
    var receivedStart: URL?

    nonisolated init() {}

    func pickFolder(startingAt current: URL) async -> URL? {
        receivedStart = current
        return result
    }
}
