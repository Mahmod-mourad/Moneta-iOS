import Foundation

/// A calendar month in the person's time zone.
struct BudgetMonth: Equatable, Sendable {
    let start: Date
    /// The first moment of the next month, which is not part of this one.
    let end: Date
    /// Such as "2026-12". The same in every language and calendar.
    let key: String

    init(containing date: Date, calendar: Calendar = .current) {
        // Always the Gregorian month, as on a bank statement, whatever calendar the phone shows.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let interval = gregorian.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 0)
        (start, end) = (interval.start, interval.end)
        let parts = gregorian.dateComponents([.year, .month], from: start)
        let (year, month) = (parts.year ?? 0, parts.month ?? 0)
        key = "\(year)-\(month < 10 ? "0" : "")\(month)"
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }
}
