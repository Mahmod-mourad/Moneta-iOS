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

    /// Empty when the file cannot be read now, for example while the phone is locked.
    func all() -> [String: String] {
        do {
            return try load()
        } catch {
            AppLogger.make(category: "transactions").error("The accepted categories could not be read")
            return [:]
        }
    }

    private func load() throws -> [String: String] {
        if let saved { return saved }
        let loaded = try read()
        saved = loaded
        return loaded
    }

    /// Throws when the file cannot be read, because writing would lose the choices in it.
    func set(_ category: String, for transactionID: String) throws {
        var changed = try load()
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

    private func read() throws -> [String: String] {
        guard let url, FileManager.default.fileExists(atPath: url.path) else { return [:] }
        let data = try Data(contentsOf: url)
        do {
            return try JSONDecoder().decode([String: String].self, from: data)
        } catch {
            AppLogger.make(category: "transactions").error("The accepted categories were damaged and are reset")
            return [:]
        }
    }
}
