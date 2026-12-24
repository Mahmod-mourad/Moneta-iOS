import Core
import Foundation

struct ExportedFiles: Equatable, Sendable {
    let json: URL
    let pdf: URL
}

/// The export on disk, only for as long as the person shares it. Temporary files are never in a backup, and with
/// complete protection these cannot be read while the phone is locked.
struct ExportFiles: Sendable {
    var folder = URL.temporaryDirectory.appending(path: "MonetaExport")

    func write(json: Data, pdf: Data, day: String) throws -> ExportedFiles {
        removeAll()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let files = ExportedFiles(
            json: folder.appending(path: "Moneta-\(day).json"), pdf: folder.appending(path: "Moneta-\(day).pdf")
        )
        do {
            try json.write(to: files.json, options: [.atomic, .completeFileProtection])
            try pdf.write(to: files.pdf, options: [.atomic, .completeFileProtection])
        } catch {
            removeAll()
            throw error
        }
        return files
    }

    func removeAll() {
        do {
            try FileManager.default.removeItem(at: folder)
        } catch CocoaError.fileNoSuchFile {
            // The usual case: there was no export.
        } catch {
            // No path and no error text: both can name the folder.
            AppLogger.make(category: "privacy").error("Export files could not be removed")
        }
    }
}
