import Foundation

/// Reads dates written with digits or with the name of the month in English, German or Arabic.
enum DateReader {
    struct Found: Equatable {
        let date: Date
        /// Lower when day and month could be the other way round.
        let score: Double
    }

    /// Whole names. The first three letters or more of one are its short form.
    private static let months: [[String]] = [
        ["january", "januar", "يناير"], ["february", "februar", "فبراير"], ["march", "märz", "mrz", "مارس"],
        ["april", "أبريل", "ابريل"], ["may", "mai", "مايو"], ["june", "juni", "يونيو"], ["july", "juli", "يوليو"],
        ["august", "أغسطس", "اغسطس"], ["september", "سبتمبر"], ["october", "oktober", "أكتوبر", "اكتوبر"],
        ["november", "نوفمبر"], ["december", "dezember", "ديسمبر"]
    ]

    /// - Parameter now: Dates after tomorrow or more than ten years ago are misread and left out.
    static func dates(in text: String, now: Date, calendar: Calendar) -> [Found] {
        (yearFirst(text, calendar) + yearLast(text, now, calendar) + named(text, calendar)).filter { found in
            let age = now.timeIntervalSince(found.date)
            return age > -86400 && age < 10 * 366 * 86400
        }
    }

    private static func yearFirst(_ text: String, _ calendar: Calendar) -> [Found] {
        DigitText.tokens(in: text).compactMap { token in
            token.wholeMatch(of: /(20\d\d)[-\/.](\d{1,2})[-\/.](\d{1,2})/)
        }.compactMap {
            date($0.output.1, $0.output.2, $0.output.3, calendar).map { Found(date: $0, score: 0.95) }
        }
    }

    private static func yearLast(_ text: String, _ now: Date, _ calendar: Calendar) -> [Found] {
        DigitText.tokens(in: text).compactMap { token in
            token.wholeMatch(of: /(\d{1,2})[-\/.](\d{1,2})[-\/.](20\d\d|\d\d)/)
        }.flatMap { match -> [Found] in
            let (first, second, year) = (match.output.1, match.output.2, match.output.3)
            let dayFirst = date(year, second, first, calendar)
            let monthFirst = date(year, first, second, calendar)
            // "26-12-21" can begin with the year. Newer is more likely, as a receipt is seldom years old.
            if year.count == 2, !match.output.0.contains("."), let yearFirst = date(first, second, year, calendar),
               yearFirst < now.addingTimeInterval(86400), let other = dayFirst ?? monthFirst, other < yearFirst {
                return [Found(date: yearFirst, score: 0.6), Found(date: other, score: 0.4)]
            }
            if let dayFirst, let monthFirst, dayFirst != monthFirst {
                // Both are real days. Most countries write the day first.
                return [Found(date: dayFirst, score: 0.6), Found(date: monthFirst, score: 0.4)]
            }
            return [dayFirst ?? monthFirst].compactMap { $0 }.map { Found(date: $0, score: 0.9) }
        }
    }

    private static func named(_ text: String, _ calendar: Calendar) -> [Found] {
        let lower = text.lowercased()
        let dayFirst = lower.matches(of: /\b(\d{1,2})[.\s-]*(\p{L}{3,})[.,\s-]*(20\d\d|\d\d(?![\d:.,h]))/).compactMap {
            named($0.output.3, $0.output.2, $0.output.1, calendar)
        }
        let monthFirst = lower.matches(of: /(\p{L}{3,})[.\s]*(\d{1,2})[,\s]+(20\d\d|\d\d(?![\d:.,h]))/).compactMap {
            named($0.output.3, $0.output.1, $0.output.2, calendar)
        }
        return (dayFirst + monthFirst).map { Found(date: $0, score: 0.95) }
    }

    private static func named(
        _ year: Substring, _ name: Substring, _ day: Substring, _ calendar: Calendar
    ) -> Date? {
        guard let month = months.firstIndex(where: { $0.contains { $0.hasPrefix(name) } }) else { return nil }
        return date(year, "\(month + 1)", day, calendar)
    }

    private static func date(
        _ year: Substring, _ month: Substring, _ day: Substring, _ calendar: Calendar
    ) -> Date? {
        guard let year = Int(year), let month = Int(month), let day = Int(day) else { return nil }
        var parts = DateComponents(year: year < 100 ? 2000 + year : year, month: month, day: day)
        parts.calendar = calendar
        // The calendar would turn 31 February into 3 March.
        return parts.isValidDate ? parts.date : nil
    }
}
