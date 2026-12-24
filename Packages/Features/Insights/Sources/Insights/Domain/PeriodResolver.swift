import Foundation

extension Calendar {
    /// Gregorian months, in the time zone the phone is in now, also after a trip.
    static let spending = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }()
}

/// Turns a period into dates. Nil when it makes no sense.
struct PeriodResolver {
    let now: Date
    let calendar: Calendar

    func range(_ period: SpendingPeriod) -> Range<Date>? {
        switch period {
        case .thisMonth: month(monthsBack: 0)
        case .lastMonth: month(monthsBack: 1)
        case let .month(number): named(number)
        case .thisYear: calendar.dateInterval(of: .year, for: now).map { $0.start ..< $0.end }
        case let .lastDays(days): last(days)
        }
    }

    private func month(monthsBack: Int) -> Range<Date>? {
        guard let day = calendar.date(byAdding: .month, value: -monthsBack, to: now),
              let month = calendar.dateInterval(of: .month, for: day) else { return nil }
        return month.start ..< month.end
    }

    private func named(_ number: Int) -> Range<Date>? {
        guard (1 ... 12).contains(number) else { return nil }
        let current = calendar.component(.month, from: now)
        return month(monthsBack: (current - number + 12) % 12)
    }

    private func last(_ days: Int) -> Range<Date>? {
        guard (1 ... 366).contains(days),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
              let start = calendar.date(byAdding: .day, value: -days, to: tomorrow) else { return nil }
        return start ..< tomorrow
    }
}
