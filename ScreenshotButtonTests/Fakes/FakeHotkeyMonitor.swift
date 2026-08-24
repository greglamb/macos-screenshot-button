import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeHotkeyMonitor: HotkeyMonitoring {
    var nextOutcome: ApplyOutcome = .applied
    private(set) var applyCalls: [HotkeyBinding?] = []

    /// The binding currently in force — what the last apply(binding:) installed.
    var applied: HotkeyBinding? { applyCalls.last ?? nil }

    func apply(binding: HotkeyBinding?) -> ApplyOutcome {
        applyCalls.append(binding)
        return nextOutcome
    }
}
