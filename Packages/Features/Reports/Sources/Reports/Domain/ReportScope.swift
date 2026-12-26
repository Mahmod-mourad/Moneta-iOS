import Foundation

/// Every date boundary of a report, worked out once and not for each transaction.
struct ReportScope: Sendable {
    let period: ReportPeriod
    /// The period before. While the period is still going on, only as much of it as has passed of this one: a month
    /// that is three days old would otherwise always look cheap.
    let previous: Range<Date>
    /// True when `previous` was cut like that.
    let isPreviousCut: Bool
    /// The first moments of the days up to today.
    let days: [Date]
    /// The first moments of the months in the chart over time, and the end of the last one.
    let months: [Date]
    let calendar: Calendar

    /// How far back transactions are needed.
    var historyStart: Date { min(previous.lowerBound, months.first ?? period.start) }

    init(period: ReportPeriod, now: Date, calendar: Calendar) {
        self.period = period
        self.calendar = calendar
        let before = period.moved(by: -1, calendar: calendar)
        isPreviousCut = period.contains(now)
        previous = before.start..<(isPreviousCut ? Self.samePoint(of: now, period, before, calendar) : before.end)
        days = Self.days(from: period.start, to: min(period.end, max(now, period.start)), calendar)
        months = Self.months(for: period, calendar)
    }

    /// The end of the same day, counted from the start, and never past the end of the period before.
    private static func samePoint(
        of now: Date, _ period: ReportPeriod, _ before: ReportPeriod, _ calendar: Calendar
    ) -> Date {
        // A quarter is counted in days: its months are not equally long, so with months the number of days would jump.
        let units: Set<Calendar.Component> = period.length == .year ? [.month, .day] : [.day]
        // To the middle of today, because a period can begin at 01:00, and to midnight the last day would not be whole.
        let noon = calendar.startOfDay(for: now).addingTimeInterval(12 * 3600)
        let passed = calendar.dateComponents(units, from: period.start, to: noon)
        var end = calendar.date(byAdding: .month, value: passed.month ?? 0, to: before.start) ?? before.start
        end = calendar.date(byAdding: .day, value: (passed.day ?? 0) + 1, to: end) ?? end
        return min(calendar.startOfDay(for: end), before.end)
    }

    private static func days(from start: Date, to end: Date, _ calendar: Calendar) -> [Date] {
        var days = [start]
        // Counted from the start, because after a day that begins at 01:00 every next one would, too.
        while let day = calendar.date(byAdding: .day, value: days.count, to: start) {
            let next = calendar.startOfDay(for: day)
            guard next < end else { break }
            days.append(next)
        }
        return days
    }

    /// Six months that end with the period's last one, or all twelve of a year.
    private static func months(for period: ReportPeriod, _ calendar: Calendar) -> [Date] {
        let last = calendar.dateInterval(of: .month, for: period.end.addingTimeInterval(-1))?.start ?? period.start
        let count = period.length == .year ? 12 : 6
        return (-(count - 1)...1).compactMap { calendar.date(byAdding: .month, value: $0, to: last) }
    }
}
