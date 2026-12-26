import Core
import Foundation

/// One value in one file. A file that cannot be read counts as empty: losing a count is not worth an error
/// on the screen.
struct JSONFile<Value: Codable & Sendable>: Sendable {
    let url: URL

    func read() -> Value? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    func write(_ value: Value) {
        do {
            var folder = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try folder.setResourceValues(values)
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let data = try encoder.encode(value)
            // MetricKit may deliver while the phone is locked, so complete protection would lose the report.
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            AppLogger.make(category: "observability").error("A diagnostics file could not be written")
        }
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
