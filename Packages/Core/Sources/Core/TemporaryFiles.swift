import Foundation

/// Files that exist only for as long as the person shares them. Temporary files are never in a backup, and with
/// complete protection these cannot be read while the phone is locked.
public struct TemporaryFiles: Sendable {
    public let folder: URL

    /// - Parameter name: The folder of one feature. A new write replaces what is in it.
    public init(name: String) { self.init(folder: .temporaryDirectory.appending(path: name)) }

    public init(folder: URL) { self.folder = folder }

    /// All of them or none.
    public func write(_ files: [(name: String, data: Data)]) throws -> [URL] {
        removeAll()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            return try files.map { file in
                let url = folder.appending(path: file.name)
                try file.data.write(to: url, options: [.atomic, .completeFileProtection])
                return url
            }
        } catch {
            removeAll()
            throw error
        }
    }

    public func removeAll() {
        do {
            try FileManager.default.removeItem(at: folder)
        } catch CocoaError.fileNoSuchFile {
            // The usual case: there was nothing.
        } catch {
            // No path and no error text: both can name the folder.
            AppLogger.make(category: "files").error("Temporary files could not be removed")
        }
    }
}
