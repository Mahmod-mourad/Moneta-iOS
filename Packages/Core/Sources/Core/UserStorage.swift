import CryptoKit
import Foundation

/// The folders that hold one person's cached data. Each feature puts its own store inside.
/// The folder name is a hash, so no account id appears on disk.
public struct UserStorage: Sendable {
    private let root: URL

    /// - Parameter root: Replaced in tests. The app uses Application Support.
    public init(root: URL = URL.applicationSupportDirectory.appending(path: "Moneta/Users")) {
        self.root = root
    }

    /// Created if needed, and left out of device backups: the server holds the real data.
    public func directory(for userID: String) throws -> URL {
        var folder = root.appending(path: Self.name(for: userID), directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        return folder
    }

    /// Removes every person's data, except the folder of `userID` when one is given.
    /// - Returns: Whether there was anything to remove.
    @discardableResult
    public func removeAll(except userID: String? = nil) throws -> Bool {
        let keep = userID.map(Self.name(for:))
        let manager = FileManager.default
        guard manager.fileExists(atPath: root.path) else { return false }
        let others = try manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent != keep }
        for folder in others { try manager.removeItem(at: folder) }
        return !others.isEmpty
    }

    private static func name(for userID: String) -> String {
        SHA256.hash(data: Data(userID.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}
