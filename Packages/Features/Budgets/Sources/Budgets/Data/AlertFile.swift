import Core
import Foundation

/// The alert choices and the alerts that were given, as one small file. Nothing in it is an amount.
actor AlertFile: AlertMemory {
    private struct Contents: Codable {
        var settings = AlertSettings()
        var known: Set<BudgetAlert> = []
    }

    private let url: URL?
    private var loaded: Contents?

    /// - Parameter url: Nil keeps it in memory.
    init(url: URL?) {
        self.url = url
    }

    func settings() -> AlertSettings { contents().settings }

    func known() -> Set<BudgetAlert> { contents().known }

    func save(_ settings: AlertSettings) throws {
        var new = contents()
        new.settings = settings
        try write(new)
    }

    func remember(_ alerts: Set<BudgetAlert>) throws {
        var new = contents()
        guard new.known != alerts else { return }
        new.known = alerts
        try write(new)
    }

    func erase() {
        loaded = Contents()
        if let url { try? FileManager.default.removeItem(at: url) }
    }

    /// A damaged file starts again with the usual choices. At worst one alert comes twice.
    private func contents() -> Contents {
        if let loaded { return loaded }
        let data = url.flatMap { try? Data(contentsOf: $0) }
        let contents = data.flatMap { try? JSONDecoder().decode(Contents.self, from: $0) } ?? Contents()
        loaded = contents
        return contents
    }

    /// Kept in memory only after it is on disk, so the screen never shows a choice that would be gone tomorrow.
    private func write(_ new: Contents) throws {
        if let url {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            // The background check runs with a locked phone, so it has to be readable then.
            try JSONEncoder().encode(new).write(
                to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
        }
        loaded = new
    }
}
