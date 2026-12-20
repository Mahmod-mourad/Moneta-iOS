import Foundation
import Testing

/// Parses a decimal string for tests. Records a failure instead of crashing on bad input.
func dec(_ text: String, sourceLocation: SourceLocation = #_sourceLocation) -> Decimal {
    guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) else {
        Issue.record("Not a decimal: \(text)", sourceLocation: sourceLocation)
        return 0
    }
    return value
}
