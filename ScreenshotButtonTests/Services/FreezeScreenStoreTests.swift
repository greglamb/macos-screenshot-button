import Foundation
import Testing

@testable import ScreenshotButton

@Suite("FreezeScreenStore")
struct FreezeScreenStoreTests {
    @Test("Nothing saved means live capture")
    func absentIsOff() throws {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        #expect(FreezeScreenStore.load(from: defaults) == false)
    }

    @Test("Save then load round-trips", arguments: [true, false])
    func roundTrip(value: Bool) throws {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        FreezeScreenStore.save(value, to: defaults)
        #expect(FreezeScreenStore.load(from: defaults) == value)
    }
}
