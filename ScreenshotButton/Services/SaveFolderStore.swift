import Foundation

/// Where "… to Folder" captures land. A plain path in UserDefaults is
/// sufficient — the app is not sandboxed, so no security-scoped bookmarks.
enum SaveFolderStore {
    static let defaultsKey = "saveFolderPath"

    static func load(from defaults: UserDefaults) -> URL {
        guard let path = defaults.string(forKey: defaultsKey) else {
            return defaultFolder()
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    /// `folder` must be a directory URL (constructed with `isDirectory: true`)
    /// so that `load` — which reconstructs with `isDirectory: true` — returns
    /// an equal URL.
    static func save(_ folder: URL, to defaults: UserDefaults) {
        defaults.set(folder.path, forKey: defaultsKey)
    }

    static func defaultFolder() -> URL {
        FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
    }
}
