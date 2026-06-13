import Foundation

@MainActor
protocol FolderPicking {
    /// Presents a folder chooser anchored at `current`. Returns the chosen
    /// folder, or nil if the user cancels.
    func pickFolder(startingAt current: URL) async -> URL?
}
