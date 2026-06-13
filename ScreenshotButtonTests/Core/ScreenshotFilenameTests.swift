import Foundation
import Testing

@testable import ScreenshotButton

@Suite("ScreenshotFilename")
struct ScreenshotFilenameTests {
    @Test("Formats as ScreenshotButton-yyyy-MM-dd-HH-mm-ss.png")
    func formatsTimestampedName() {
        let name = ScreenshotFilename.make(at: Date(timeIntervalSince1970: 1_700_000_000))
        #expect(name.hasPrefix("ScreenshotButton-"))
        #expect(name.hasSuffix(".png"))
        // "ScreenshotButton-" (17) + "yyyy-MM-dd-HH-mm-ss" (19) + ".png" (4)
        #expect(name.count == 40)
    }

    @Test("Same instant always produces the same name")
    func deterministicForFixedDate() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(ScreenshotFilename.make(at: date) == ScreenshotFilename.make(at: date))
    }
}
