import Core
import Foundation

/// The categories the person accepted, by transaction id. The server's row is never edited.
/// A file of its own, because the transaction cache is deleted when it cannot be opened.
actor CategoryOverrideStore {
    private let url: URL?
    private var saved: [String: String]?

    /// - Parameter url: Nil keeps them in memory only.
    init(url: URL?) {
        self.url = url
    }

    func all() -> [String: String] {
        if let saved { return saved }
        let loaded = read()
        saved = loaded
        return loaded
    }

    func set(_ category: String, for transactionID: String) throws {
        var changed = all()
        changed[transactionID] = category
        if let url {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try JSONEncoder().encode(changed).write(to: url, options: [.atomic, .completeFileProtection])
        }
        saved = changed
    }

    func erase() {
        saved = [:]
        if let url { try? FileManager.default.removeItem(at: url) }
    }

    private func read() -> [String: String] {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return [:] }
        do {
            return try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
        } catch {
            AppLogger.make(category: "transactions").error("The accepted categories could not be read")
            return [:]
        }
    }
}
