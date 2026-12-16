import Foundation
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("HotkeySettingsViewModel freeze screen")
struct FreezeScreenSettingTests {
    private let monitor = FakeHotkeyMonitor()
    private let notifier = FakeNotifying()
    private let defaults: UserDefaults
    private let f5: HotkeyBinding

    init() throws {
        defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        f5 = try #require(HotkeyBinding(fKeyNumber: 5))
    }

    private func makeViewModel() -> HotkeySettingsViewModel {
        HotkeySettingsViewModel(
            monitor: monitor, defaults: defaults, opener: FakeURLOpener(), notifier: notifier)
    }

    @Test("Off by default, and the shortcut key is not consumed")
    func offByDefault() {
        let vm = makeViewModel()
        vm.setBinding(f5)
        #expect(vm.freezesScreen == false)
        #expect(monitor.consumesKeyCalls == [false])
    }

    @Test("Turning it on persists and re-applies the shortcut so its key is consumed")
    func turningOnReappliesBinding() {
        let vm = makeViewModel()
        vm.setBinding(f5)

        vm.setFreezesScreen(true)

        #expect(vm.freezesScreen)
        #expect(FreezeScreenStore.load(from: defaults))
        #expect(monitor.applyCalls == [f5, f5])
        #expect(monitor.consumesKeyCalls == [false, true])
    }

    @Test("Without a shortcut it only persists, so macOS does not ask for Accessibility")
    func withoutBindingDoesNotTouchMonitor() {
        let vm = makeViewModel()
        vm.setFreezesScreen(true)
        #expect(FreezeScreenStore.load(from: defaults))
        #expect(monitor.applyCalls.isEmpty)
    }

    @Test("A saved setting applies at launch")
    func appliesAtLaunch() async throws {
        defaults.set(try JSONEncoder().encode(f5), forKey: HotkeySettingsViewModel.defaultsKey)
        FreezeScreenStore.save(true, to: defaults)

        let vm = makeViewModel()
        await vm.start()

        #expect(vm.freezesScreen)
        #expect(monitor.consumesKeyCalls == [true])
    }

    @Test("Denied Accessibility shows the banner")
    func deniedShowsBanner() {
        let vm = makeViewModel()
        vm.setBinding(f5)
        monitor.nextOutcome = .permissionDenied

        vm.setFreezesScreen(true)

        #expect(vm.permissionDenied)
        #expect(notifier.permissionDeniedKinds == [.accessibility])
    }
}
