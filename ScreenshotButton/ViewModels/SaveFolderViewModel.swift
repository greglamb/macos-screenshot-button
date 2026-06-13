import Foundation
import Observation

@Observable
@MainActor
final class SaveFolderViewModel {
    private(set) var folder: URL

    private let picker: any FolderPicking
    private let defaults: UserDefaults

    init(picker: any FolderPicking = SystemFolderPicker(),
         defaults: UserDefaults = .standard) {
        self.picker = picker
        self.defaults = defaults
        self.folder = SaveFolderStore.load(from: defaults)
    }

    var folderDisplayName: String { folder.lastPathComponent }

    func choose() async {
        guard let picked = await picker.pickFolder(startingAt: folder) else { return }
        SaveFolderStore.save(picked, to: defaults)
        folder = picked
    }
}
