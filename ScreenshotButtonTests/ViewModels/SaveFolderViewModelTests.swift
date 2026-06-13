import Foundation
import Testing

@testable import ScreenshotButton

@MainActor
private final class GatedFolderPicker: FolderPicking {
    var calls = 0
    private var continuation: CheckedContinuation<URL?, Never>?

    nonisolated init() {}

    func pickFolder(startingAt current: URL) async -> URL? {
        calls += 1
        return await withCheckedContinuation { continuation = $0 }
    }

    func finish(with url: URL?) {
        continuation?.resume(returning: url)
        continuation = nil
    }
}

@MainActor
@Suite("SaveFolderViewModel")
struct SaveFolderViewModelTests {
    private static func ephemeralDefaults() -> UserDefaults {
        UserDefaults(suiteName: UUID().uuidString)!
    }

    @Test("Starts with the stored folder, or the Pictures default")
    func startsWithStoredFolder() {
        let defaults = Self.ephemeralDefaults()
        let custom = URL(fileURLWithPath: "/Users/test/Shots", isDirectory: true)
        SaveFolderStore.save(custom, to: defaults)

        let vm = SaveFolderViewModel(picker: FakeFolderPicker(), defaults: defaults)

        #expect(vm.folder == custom)
        #expect(vm.folderDisplayName == "Shots")
    }

    @Test("Fresh defaults start at the Pictures folder")
    func freshDefaultsStartAtPictures() {
        let vm = SaveFolderViewModel(
            picker: FakeFolderPicker(), defaults: Self.ephemeralDefaults())
        #expect(vm.folder == SaveFolderStore.defaultFolder())
    }

    @Test("Choosing a folder persists it and updates the property")
    func choosePersistsSelection() async {
        let defaults = Self.ephemeralDefaults()
        let picker = FakeFolderPicker()
        let picked = URL(fileURLWithPath: "/Users/test/Captures", isDirectory: true)
        picker.result = picked
        let vm = SaveFolderViewModel(picker: picker, defaults: defaults)
        let before = vm.folder

        await vm.choose()

        #expect(vm.folder == picked)
        #expect(SaveFolderStore.load(from: defaults) == picked)
        #expect(picker.receivedStart == before)
    }

    @Test("Cancelling the picker keeps the current folder and persists nothing")
    func cancelKeepsCurrentFolder() async {
        let defaults = Self.ephemeralDefaults()
        let picker = FakeFolderPicker()
        picker.result = nil
        let vm = SaveFolderViewModel(picker: picker, defaults: defaults)
        let before = vm.folder

        await vm.choose()

        #expect(vm.folder == before)
        #expect(defaults.string(forKey: SaveFolderStore.defaultsKey) == nil)
    }

    @Test("Cancelling after a prior choose preserves the chosen folder")
    func cancelAfterChoosePreservesFolder() async {
        let defaults = Self.ephemeralDefaults()
        let picker = FakeFolderPicker()
        let first = URL(fileURLWithPath: "/Users/test/First", isDirectory: true)
        picker.result = first
        let vm = SaveFolderViewModel(picker: picker, defaults: defaults)
        await vm.choose()

        picker.result = nil
        await vm.choose()

        #expect(vm.folder == first)
        #expect(SaveFolderStore.load(from: defaults) == first)
    }

    @Test("A second choose while the picker is up is ignored")
    func secondChooseWhilePickerUpIsIgnored() async {
        let defaults = Self.ephemeralDefaults()
        let picker = GatedFolderPicker()
        let vm = SaveFolderViewModel(picker: picker, defaults: defaults)

        let first = Task { await vm.choose() }
        // Let the first choose reach the picker's suspension point.
        while picker.calls == 0 { await Task.yield() }
        #expect(vm.isChoosing == true)

        await vm.choose()   // must return immediately via the guard
        #expect(picker.calls == 1)

        picker.finish(with: URL(fileURLWithPath: "/Users/test/Gated", isDirectory: true))
        await first.value
        #expect(vm.isChoosing == false)
        #expect(vm.folder.path == "/Users/test/Gated")
    }
}
