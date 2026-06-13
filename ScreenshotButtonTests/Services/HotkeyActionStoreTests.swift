import Foundation
import Testing

@testable import ScreenshotButton

@Suite("HotkeyActionStore")
struct HotkeyActionStoreTests {
    private static func ephemeralDefaults() -> UserDefaults {
        UserDefaults(suiteName: UUID().uuidString)!
    }

    @Test("Nothing saved loads the default action")
    func absentLoadsDefault() {
        #expect(HotkeyActionStore.load(from: Self.ephemeralDefaults()) == .defaultAction)
    }

    @Test("Save then load round-trips every action", arguments: HotkeyAction.all)
    func saveLoadRoundTrip(action: HotkeyAction) {
        let defaults = Self.ephemeralDefaults()
        HotkeyActionStore.save(action, to: defaults)
        #expect(HotkeyActionStore.load(from: defaults) == action)
    }

    @Test("Corrupted data loads the default action")
    func corruptedDataLoadsDefault() {
        let defaults = Self.ephemeralDefaults()
        defaults.set(Data([0x00, 0xFF, 0xFE]), forKey: HotkeyActionStore.defaultsKey)
        #expect(HotkeyActionStore.load(from: defaults) == .defaultAction)
    }
}
