import Foundation

@testable import ScreenshotButton

struct FakeSCShareableContent: SCShareableContentProviding {
    let result: Result<[CapturedWindow], any Error & Sendable>
    var menus: [OpenMenu] = []

    func shareableContent() async throws -> [CapturedWindow] {
        try result.get()
    }

    func openMenus() -> [OpenMenu] { menus }
}
