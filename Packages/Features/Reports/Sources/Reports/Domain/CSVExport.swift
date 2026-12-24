import Foundation

/// The transactions of a report as a table for a spreadsheet (RFC 4180).
enum CSVExport {
    static let header = ["Date", "Merchant", "Category", "Amount", "Currency"]

    /// Dates and amounts look the same in every language, so that a program can read them. Newest first.
    static func text(_ entries: [ReportEntry], calendar: Calendar) -> String {
        let style = Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day()
        let rows = entries.sorted { ($0.bookedAt, $0.id) > ($1.bookedAt, $1.id) }.map { entry in
            [
                entry.bookedAt.formatted(style), safe(entry.merchant), safe(entry.category),
                "\(entry.amount.amount)", entry.amount.currency.rawValue
            ]
        }
        return ([header] + rows).map { $0.map(quoted).joined(separator: ",") + "\r\n" }.joined()
    }

    /// A shop's name comes from outside. Starting with one of these, a spreadsheet would run it as a formula.
    private static func safe(_ text: String) -> String {
        // Some spreadsheets start a new cell at one of these, and what follows would be the start of a formula.
        let text = text.components(separatedBy: CharacterSet(charactersIn: ";\t\r\n")).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        // Invisible characters in front may be dropped, and some spreadsheets take the full-width and small signs too.
        let first = text.unicodeScalars.first { !isInvisible($0.properties) }
        guard let first, "=+-@＝＋－＠﹦﹢﹣﹫".unicodeScalars.contains(first) else { return text }
        return "'" + text
    }

    private static func isInvisible(_ character: Unicode.Scalar.Properties) -> Bool {
        character.isWhitespace || character.isDefaultIgnorableCodePoint
            || [.format, .control].contains(character.generalCategory)
    }

    private static func quoted(_ field: String) -> String {
        // Unicode scalars, because Swift sees "\r\n" as one character that is neither of the two.
        guard field.unicodeScalars.contains(where: { ",\"\r\n".unicodeScalars.contains($0) }) else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
