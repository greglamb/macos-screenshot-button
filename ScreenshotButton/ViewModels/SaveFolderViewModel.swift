import Foundation
import Observation

@Observable
@MainActor
final class SaveFolderViewModel {
    private(set) var folder: URL
    /// True while the folder panel is up; guards against re-entrant choose().
    private(set) var isChoosing = false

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
        guard !isChoosing else { return }
        isChoosing = true
        defer { isChoosing = false }
        guard let picked = await picker.pickFolder(startingAt: folder) else { return }
        SaveFolderStore.save(picked, to: defaults)
        folder = picked
    }
}
