import Foundation

/// The one JSON setup for the whole package.
enum JSONCoding {
    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    /// Reads ISO 8601 dates with or without fractional seconds. The server sends
    /// `2026-12-17T17:14:03.426Z`. Measured on iOS 27.2, the default parsers accept that too, but
    /// only the explicit fractional-seconds style is guaranteed by its API, and iOS 26 (the
    /// deployment target) has not been run. So the explicit style is tried first. No test can tell
    /// the two apart on 27.x, so removing this branch would not fail one.
    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(text) {
                return date
            }
            if let date = try? Date.ISO8601FormatStyle().parse(text) {
                return date
            }
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Not an ISO 8601 date")
            )
        }
        return decoder
    }
}
