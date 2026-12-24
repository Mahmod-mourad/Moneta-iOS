import Core
import Foundation
@testable import Reports

enum Fixtures {
    static let cairo = calendar("Africa/Cairo")

    static func calendar(_ zone: String, firstWeekday: Int = 2) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
        calendar.firstWeekday = firstWeekday
        return calendar
    }

    static func date(_ text: String, _ calendar: Calendar = cairo) -> Date {
        let parts = text.split { "- :".contains($0) }.compactMap { Int($0) }
        return calendar.date(from: DateComponents(
            year: parts[0], month: parts[1], day: parts[2],
            hour: parts.count > 3 ? parts[3] : 0, minute: parts.count > 4 ? parts[4] : 0,
            second: parts.count > 5 ? parts[5] : 0
        )) ?? .distantPast
    }

    static func entry(
        _ day: String, _ amount: String, _ category: String = "Dining", shop: String = "Cafe",
        currency: Currency = .eur, calendar: Calendar = cairo
    ) -> ReportEntry {
        ReportEntry(
            id: "\(day)|\(amount)|\(shop)", bookedAt: date(day, calendar), merchant: shop, category: category,
            amount: Money(amount: Decimal(string: amount) ?? .nan, currency: currency)
        )
    }

    static func reports(
        _ entries: [ReportEntry], _ length: PeriodLength = .month, on day: String = "2026-11-15",
        now: String = "2026-12-24 12:00", calendar: Calendar = cairo
    ) -> [Report] {
        let period = ReportPeriod(length, containing: date(day, calendar), calendar: calendar)
        let scope = ReportScope(period: period, now: date(now, calendar), calendar: calendar)
        return ReportBuilder.reports(for: scope, entries: entries)
    }

    static func eur(_ text: String) -> Money { Money(amount: Decimal(string: text) ?? .nan, currency: .eur) }
}
