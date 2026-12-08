import Foundation
import WebKit

/// Everything Lirica keeps on disk that it can rebuild or do without: the History Wall, cached lyrics, template
/// thumbnails, and the network and web caches. Templates and settings are not part of it.
enum SavedStorage {
    /// Folders measured and emptied, besides the History Wall (HistoryStore clears that itself).
    nonisolated static func cacheFolders(_ paths: Paths) -> [URL] {
        let bundleCaches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "com.shashvat.spotifywallpaper")
        return [paths.caches.appendingPathComponent("Lyrics"), paths.caches.appendingPathComponent("Thumbs"), bundleCaches]
    }

    /// Bytes on disk for the History Wall plus the caches. Walks folders: call it off the main thread.
    nonisolated static func size(_ paths: Paths) -> Int64 {
        ([HistoryStore.directory(paths)] + cacheFolders(paths)).reduce(0) { $0 + folderSize($1) }
    }

    /// Empties the caches. The History Wall is cleared separately so its in-memory list stays in step.
    @MainActor
    static func clearCaches(_ paths: Paths) async {
        URLCache.shared.removeAllCachedResponses()
        await WKWebsiteDataStore.default().removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        let folders = cacheFolders(paths)
        await Task.detached {
            let fm = FileManager.default
            for folder in folders {
                for item in (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] {
                    try? fm.removeItem(at: item)
                }
            }
        }.value
    }

    nonisolated static func folderSize(_ url: URL) -> Int64 {
        guard let walk = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in walk {
            total += Int64((try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}
