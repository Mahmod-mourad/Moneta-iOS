import Core
import Foundation

/// The files that the app and its widgets share. The app writes the numbers, a widget only what was seen, so neither
/// can overwrite the other's.
struct GlanceStore: Sendable {
    private let folder: URL?

    /// - Parameter folder: Nil when the app has no shared folder. Then there is nothing to show.
    init(folder: URL?) { self.folder = folder?.appending(path: "Glance") }

    func read() -> Glance? {
        guard let glance: Glance = decode("glance.json"), glance.version == Glance.currentVersion else { return nil }
        return glance
    }

    func write(_ glance: Glance) throws {
        try encode(glance, "glance.json")
    }

    /// The warnings name categories, so they go with the numbers.
    func forgetSeen() {
        guard let folder else { return }
        try? FileManager.default.removeItem(at: folder.appending(path: "seen.json"))
    }

    func seen() -> Set<String> { decode("seen.json") ?? [] }

    /// Only the newest few are kept: old months do not come back.
    func markSeen(_ warnings: [String]) throws {
        let all = (decode("seen.json") ?? [String]()).filter { !warnings.contains($0) } + warnings
        try encode(Array(all.suffix(40)), "seen.json")
    }

    /// Also files that cannot be read.
    var hasFiles: Bool { folder.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }

    /// Everything, for log out.
    func remove() throws {
        guard let folder, FileManager.default.fileExists(atPath: folder.path) else { return }
        try FileManager.default.removeItem(at: folder)
    }

    private func decode<Value: Decodable>(_ name: String) -> Value? {
        guard let folder, let data = try? Data(contentsOf: folder.appending(path: name)) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    private func encode(_ value: some Encodable, _ name: String) throws {
        guard var folder else { return }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        // Not `.completeFileProtection`: the system asks for new entries while the phone is locked, too.
        try JSONEncoder().encode(value).write(
            to: folder.appending(path: name),
            options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }
}
