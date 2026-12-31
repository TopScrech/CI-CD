import Foundation

enum DownloadedFile {
    /// Gives a downloaded file a readable name in its own folder, so files with equal names never collide
    static func move(_ url: URL, named name: String) throws -> URL {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        
        let safeName = name.replacing("/", with: "-")
        let destination = folder.appending(path: safeName)
        try FileManager.default.moveItem(at: url, to: destination)
        return destination
    }
}
