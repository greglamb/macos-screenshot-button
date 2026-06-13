import Foundation
import Testing

@testable import ScreenshotButton

@Suite("SaveFolderStore")
struct SaveFolderStoreTests {
    private static func ephemeralDefaults() -> UserDefaults {
        UserDefaults(suiteName: UUID().uuidString)!
    }

    @Test("Defaults to the user's Pictures folder when nothing is saved")
    func defaultsToPictures() throws {
        let pictures = try #require(
            FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first)
        #expect(SaveFolderStore.load(from: Self.ephemeralDefaults()) == pictures)
    }

    @Test("Save then load round-trips the folder")
    func saveLoadRoundTrip() {
        let defaults = Self.ephemeralDefaults()
        let folder = URL(fileURLWithPath: "/Users/test/Shots", isDirectory: true)
        SaveFolderStore.save(folder, to: defaults)
        #expect(SaveFolderStore.load(from: defaults) == folder)
    }

    @Test("Non-string garbage under the key falls back to the default folder")
    func garbageFallsBackToDefault() {
        let defaults = Self.ephemeralDefaults()
        defaults.set(Data([0x00, 0xFF]), forKey: SaveFolderStore.defaultsKey)
        #expect(SaveFolderStore.load(from: defaults) == SaveFolderStore.defaultFolder())
    }
}
