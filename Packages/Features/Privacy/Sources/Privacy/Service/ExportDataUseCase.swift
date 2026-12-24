import Foundation

struct PreparedExport: Sendable {
    let json: Data
    let pdf: Data
    let day: String
    let isComplete: Bool
    let isStale: Bool
}

struct ExportResult: Equatable, Sendable {
    let json: URL
    let pdf: URL
    let isComplete: Bool
    let isStale: Bool
}

/// Collects the data and turns it into two files. Two steps, so that nothing is written for someone who has left
/// the screen in the meantime.
struct ExportDataUseCase: Sendable {
    let source: PersonalDataSource
    var files = ExportFiles()
    var now: @Sendable () -> Date = { Date() }

    /// Away from the main thread: a long history is a few hundred pages.
    @concurrent
    func prepare(locale: Locale) async throws -> PreparedExport {
        let data = try await source()
        let date = now()
        return try PreparedExport(
            json: ExportJSON.data(data, exportedAt: date),
            pdf: ExportPDF.data(data, exportedAt: date, locale: locale, timeZone: .current),
            day: date.formatted(.iso8601.year().month().day()),
            isComplete: data.isComplete, isStale: data.isStale
        )
    }

    func save(_ export: PreparedExport) throws -> ExportResult {
        let written = try files.write(json: export.json, pdf: export.pdf, day: export.day)
        return ExportResult(
            json: written.json, pdf: written.pdf, isComplete: export.isComplete, isStale: export.isStale
        )
    }

    func discard() { files.removeAll() }
}
