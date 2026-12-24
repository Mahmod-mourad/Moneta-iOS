import Core
import Foundation

struct ExportedFiles: Equatable, Sendable {
    let json: URL
    let pdf: URL
}

/// The export on disk, only for as long as the person shares it.
struct ExportFiles: Sendable {
    var folder = URL.temporaryDirectory.appending(path: "MonetaExport")
    private var files: TemporaryFiles { TemporaryFiles(folder: folder) }

    func write(json: Data, pdf: Data, day: String) throws -> ExportedFiles {
        let urls = try files.write([("Moneta-\(day).json", json), ("Moneta-\(day).pdf", pdf)])
        return ExportedFiles(json: urls[0], pdf: urls[1])
    }

    func removeAll() { files.removeAll() }
}
