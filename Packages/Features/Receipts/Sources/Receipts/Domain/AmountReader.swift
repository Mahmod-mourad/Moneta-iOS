import Core
import Foundation

/// Reads `1,234.50`, `1.234,50` and `1234.5`. Text must be normalized first.
enum AmountReader {
    struct Amount: Equatable {
        let value: Decimal
        /// With cents written out. "3" may be a number of things, "3.00" is money.
        let hasDecimals: Bool
        /// False for `1.234`, which is one thousand in one country and one and a bit in another.
        var isCertain: Bool
        /// The value together with the digits before it: "1 234,50" is one amount, "3 125.00" may be three things.
        var joined: Decimal?
    }

    static func amounts(in text: String) -> [Amount] {
        DigitText.tokens(in: text).compactMap { token in
            // The whole token, so that no part of a date, a time or a telephone number is taken for money.
            let money = /\d{1,3}(?:[.,']\d{3})+(?:[.,]\d{1,2})?|\d{1,7}(?:[.,]\d{1,2})?/
            guard token.wholeMatch(of: money) != nil, var amount = amount(token) else { return nil }
            if let front = front(of: token, in: text) {
                amount.isCertain = false
                amount.joined = Self.amount(front + token)?.value
            }
            return amount
        }
    }

    /// Without the sign, so that "-10.00", "$-10.00" and "10.00" are found alike. "90.00/100.00" is two amounts.
    static func magnitudes(in text: String) -> [Amount] {
        let unsigned = text.replacing(/(^|[^\d\-+])[-+]+(?=\d)/) { "\($0.output.1) " }
        let parted = unsigned.replacing(/(\d[.,]\d{2})[-+\/:](?=\d+[.,]\d{2}(?!\d))/) { "\($0.output.1) " }
        return amounts(in: parted)
    }

    /// Digits that stand one space before an amount that starts with three digits.
    private static func front(of token: String, in text: String) -> String? {
        guard token.contains(/^\d{3}(?:\D|$)/), let range = text.range(of: token) else { return nil }
        let before = text[..<range.lowerBound]
        return before.firstMatch(of: /(?:^|[^\d.,'\/:-])(\d{1,3})[.,']? $/).map { String($0.output.1) }
    }

    private static func amount(_ text: String) -> Amount? {
        let parts = text.split(whereSeparator: { ".,'".contains($0) }).map(String.init)
        guard let last = parts.last else { return nil }
        // Money has two decimals or none, so three digits after a mark are thousands.
        let hasDecimals = parts.count > 1 && last.count < 3
        let whole = (hasDecimals ? parts.dropLast() : parts[...]).joined()
        let plain = hasDecimals ? "\(whole).\(last)" : whole
        guard let value = Decimal(string: plain, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        return Amount(value: value, hasDecimals: hasDecimals, isCertain: hasDecimals || parts.count != 2)
    }
}

enum CurrencyReader {
    private static let marks: [(Currency, [String])] = [
        (.egp, ["egp", "e£", "l.e", "ج.م", "جنيه"]), (.aed, ["aed", "dhs", "dh", "د.إ", "درهم"]),
        (.sar, ["sar", "s.r", "sr", "ر.س", "ريال", "﷼"]), (.eur, ["eur", "€"]), (.usd, ["usd", "$"])
    ]

    /// The currencies that a line names.
    static func currencies(in text: String) -> [Currency] {
        // "A$" and "HK$" are other dollars.
        let text = withoutOtherDollars(text).lowercased()
        return marks.compactMap { currency, words in
            let isNamed = words.contains { has($0, in: text) }
            // "LE" is also a French word, so it counts only next to a number.
            let isPounds = currency == .egp && text.contains(/\d\s*le\b|\ble\s*\d/)
            return isNamed || isPounds ? currency : nil
        }
    }

    /// A currency that the app does not have stands next to an amount: `CHF 45.00`, `£45.00` or `A$45.00`.
    static func namesAnother(in text: String) -> Bool {
        let codes = text.matches(of: /(?:^|[^\p{L}])([A-Z]{3})\s?\d|\d\s?([A-Z]{3})(?!\p{L})/)
            .compactMap { ($0.output.1 ?? $0.output.2).map(String.init) }
        let known = Set(Currency.allCases.map(\.rawValue))
        return codes.contains { !known.contains($0) && Locale.commonISOCurrencyCodes.contains($0) }
            || text.contains(/[\p{Sc}--[$€﷼]]/)
            || withoutOtherDollars(text) != text
    }

    private static func withoutOtherDollars(_ text: String) -> String {
        text.replacing(/(^|[^\p{L}])(\p{L}{1,2})\$/) { match in
            match.output.2.uppercased() == "US" ? String(match.output.0) : "\(match.output.1) "
        }
    }

    /// Letters must stand alone, so that "sr" is not found in "israel".
    private static func has(_ mark: String, in text: String) -> Bool {
        guard mark.unicodeScalars.contains(where: CharacterSet.letters.contains) else { return text.contains(mark) }
        var rest = text[...]
        while let range = rest.range(of: mark) {
            let before = range.lowerBound > text.startIndex ? text[text.index(before: range.lowerBound)] : " "
            let after = range.upperBound < text.endIndex ? text[range.upperBound] : " "
            if !before.isLetter, !after.isLetter { return true }
            rest = text[range.upperBound...]
        }
        return false
    }
}
