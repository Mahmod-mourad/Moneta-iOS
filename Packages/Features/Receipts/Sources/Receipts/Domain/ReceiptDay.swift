import Foundation

/// The day that is printed on a receipt. Not a moment: midnight in Cairo is still the day before in London, and the
/// receipt says the same in both.
struct ReceiptDay: Hashable, Sendable {
    let year: Int
    let month: Int
    let day: Int

    /// The day of `date` where the phone is.
    init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        (year, month, day) = (parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// `2026-12-05`, as it is kept and sent. Nil for a day that does not exist.
    init?(_ text: String) {
        guard let parts = text.wholeMatch(of: /(\d{4})-(\d{2})-(\d{2})/)?.output,
              let year = Int(parts.1), let month = Int(parts.2), let day = Int(parts.3),
              DateComponents(calendar: Calendar(identifier: .gregorian), year: year, month: month, day: day).isValidDate
        else { return nil }
        (self.year, self.month, self.day) = (year, month, day)
    }

    var text: String {
        func padded(_ number: Int, _ length: Int) -> String {
            let digits = String(number)
            return String(repeating: "0", count: max(0, length - digits.count)) + digits
        }
        return "\(padded(year, 4))-\(padded(month, 2))-\(padded(day, 2))"
    }

    /// Its start where the phone is.
    func date(in calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }
}
