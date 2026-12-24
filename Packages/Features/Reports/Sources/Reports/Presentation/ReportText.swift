import Core
import Foundation

/// Text that SwiftUI does not translate by itself: the PDF, titles on screen, and what charts say to VoiceOver.
struct ReportText: Sendable {
    let locale: Locale
    let timeZone: TimeZone
    /// The name of a server category in a language.
    let categoryName: @Sendable (String, Locale) -> String

    func callAsFunction(_ key: String, _ arguments: String...) -> String {
        let format = Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
        return arguments.isEmpty ? format : String(format: format, arguments: arguments)
    }

    func category(_ name: String) -> String { categoryName(name, locale) }

    func percent(_ part: Decimal) -> String {
        part.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .toNearestOrAwayFromZero).locale(locale))
    }

    /// Always Gregorian, as the periods are, whatever calendar the phone shows.
    private var style: Date.FormatStyle {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = timeZone
        return Date.FormatStyle(locale: locale, calendar: gregorian, timeZone: timeZone)
    }

    func month(_ date: Date) -> String { date.formatted(style.month(.wide).year()) }
    func shortMonth(_ date: Date) -> String { date.formatted(style.month(.abbreviated)) }
    func day(_ date: Date) -> String { date.formatted(style.day().month(.abbreviated).year()) }
    func shortDay(_ date: Date) -> String { date.formatted(style.day().month(.abbreviated)) }

    func title(of period: ReportPeriod) -> String {
        switch period.length {
        case .week: "\(shortDay(period.start)) – \(day(period.end.addingTimeInterval(-1)))"
        case .month: month(period.start)
        case .quarter: period.start.formatted(style.quarter(.abbreviated).year())
        case .year: period.start.formatted(style.year())
        }
    }

    /// For an axis, where a rounded number is enough.
    func axis(_ value: Double) -> String {
        value.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)).locale(locale))
    }
}

extension Money {
    /// Only for the length of a bar or the height of a line. Every number that is written comes from the `Decimal`.
    var plotted: Double { NSDecimalNumber(decimal: amount).doubleValue }
}
