import Foundation

enum PeriodLength: String, CaseIterable, Sendable {
    case week, month, quarter, year
}

/// A calendar period in the person's time zone. The end is the first moment that is not part of it.
struct ReportPeriod: Hashable, Sendable {
    let length: PeriodLength
    let start: Date
    let end: Date

    init(_ length: PeriodLength, containing date: Date, calendar: Calendar) {
        self.length = length
        start = Self.start(of: length, for: date, calendar: calendar)
        end = Self.date(start, plus: 1, length, calendar)
    }

    func contains(_ date: Date) -> Bool { date >= start && date < end }

    /// The period this many steps later, or earlier when below zero.
    func moved(by steps: Int, calendar: Calendar) -> ReportPeriod {
        ReportPeriod(length, containing: Self.date(start, plus: steps, length, calendar), calendar: calendar)
    }

    private static func start(of length: PeriodLength, for date: Date, calendar: Calendar) -> Date {
        let component: Calendar.Component = switch length {
        case .week: .weekOfYear
        case .month, .quarter: .month
        case .year: .year
        }
        let start = calendar.dateInterval(of: component, for: date)?.start ?? calendar.startOfDay(for: date)
        guard length == .quarter else { return start }
        let extra = (calendar.component(.month, from: start) - 1) % 3
        return calendar.date(byAdding: .month, value: -extra, to: start) ?? start
    }

    private static func date(_ start: Date, plus steps: Int, _ length: PeriodLength, _ calendar: Calendar) -> Date {
        let moved = switch length {
        case .week: calendar.date(byAdding: .day, value: 7 * steps, to: start)
        case .month: calendar.date(byAdding: .month, value: steps, to: start)
        case .quarter: calendar.date(byAdding: .month, value: 3 * steps, to: start)
        case .year: calendar.date(byAdding: .year, value: steps, to: start)
        }
        // From a day that begins at 01:00 because of a clock change, the next period would begin at 01:00 too, and the hour
        // before would be in both.
        return calendar.startOfDay(for: moved ?? start)
    }
}

extension Calendar {
    /// Gregorian months as on a bank statement, in the time zone the phone is in now. The week starts as `locale` has it.
    static func reports(locale: Locale) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        calendar.firstWeekday = locale.calendar.firstWeekday
        return calendar
    }
}
