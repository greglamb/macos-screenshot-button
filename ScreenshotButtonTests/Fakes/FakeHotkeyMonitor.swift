import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeHotkeyMonitor: HotkeyMonitoring {
    var nextOutcome: ApplyOutcome = .applied
    private(set) var applyCalls: [HotkeyBinding?] = []
    private(set) var consumesKeyCalls: [Bool] = []

    /// The binding currently in force — what the last apply(binding:) installed.
    var applied: HotkeyBinding? { applyCalls.last ?? nil }

    func apply(binding: HotkeyBinding?, consumesKey: Bool) -> ApplyOutcome {
        applyCalls.append(binding)
        consumesKeyCalls.append(consumesKey)
        return nextOutcome
    }
}
