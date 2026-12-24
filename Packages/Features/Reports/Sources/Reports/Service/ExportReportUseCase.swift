import Core
import Foundation

struct ReportFiles: Equatable, Sendable {
    let pdf: URL
    let csv: URL
}

/// Turns what is on screen into a PDF to read and a table to calculate with.
struct ExportReportUseCase: Sendable {
    /// Drawing needs UIKit, so it is handed in.
    typealias Draw = @MainActor @Sendable (ReportSet, Report, ReportText) -> Data

    let draw: Draw
    var files = TemporaryFiles(name: "MonetaReport")

    func execute(_ set: ReportSet, _ report: Report, text: ReportText, calendar: Calendar) async throws -> ReportFiles {
        // The byte order mark tells Excel that it is UTF-8. Without it Arabic names are unreadable there.
        let csv = Data([0xEF, 0xBB, 0xBF] + CSVExport.text(set.entries, calendar: calendar).utf8)
        let pdf = await draw(set, report, text)
        // Nothing is written for someone who has left.
        try Task.checkCancellation()
        let day = set.period.start.formatted(Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day())
        // The table has no place to say that the bank could not be reached.
        let name = "Moneta-\(set.period.length.rawValue)-\(day)\(set.isStale ? "-saved" : "")"
        let urls = try files.write([("\(name)-\(report.currency.rawValue).pdf", pdf), ("\(name).csv", csv)])
        return ReportFiles(pdf: urls[0], csv: urls[1])
    }

    func discard() { files.removeAll() }
}
