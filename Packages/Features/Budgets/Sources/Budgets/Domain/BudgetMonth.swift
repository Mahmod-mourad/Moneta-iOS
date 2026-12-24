import Foundation

/// A calendar month in the person's time zone.
struct BudgetMonth: Equatable, Sendable {
    let start: Date
    /// The first moment of the next month, which is not part of this one.
    let end: Date
    /// Such as "2026-12". The same in every language and calendar.
    let key: String
    let previousKey: String

    init(containing date: Date, calendar: Calendar = .current) {
        // Always the Gregorian month, as on a bank statement, whatever calendar the phone shows.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let interval = gregorian.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 0)
        (start, end) = (interval.start, interval.end)
        key = Self.key(start, gregorian)
        previousKey = Self.key(start.addingTimeInterval(-1), gregorian)
    }

    private static func key(_ date: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month], from: date)
        let (year, month) = (parts.year ?? 0, parts.month ?? 0)
        return "\(year)-\(month < 10 ? "0" : "")\(month)"
    }

    /// The name of the month of a key, such as "December".
    static func name(of key: String, locale: Locale) -> String {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = .gmt
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 2, let date = gregorian.date(from: DateComponents(year: parts[0], month: parts[1]))
        else { return key }
        var style = Date.FormatStyle(locale: locale, calendar: gregorian, timeZone: .gmt)
        style = style.month(.wide)
        return date.formatted(style)
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }
}
