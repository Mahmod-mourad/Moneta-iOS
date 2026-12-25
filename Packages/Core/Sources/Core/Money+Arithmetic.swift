import Foundation

/// An exchange rate: one unit of `from` is worth `rate` units of `to`.
public struct ExchangeRate: Hashable, Sendable {
    public let from: Currency
    public let to: Currency
    public let rate: Decimal

    public init(from: Currency, to: Currency, rate: Decimal) {
        self.from = from
        self.to = to
        self.rate = rate
    }
}

extension Money {
    /// Every supported currency has two decimals.
    static let decimalPlaces = 2

    /// Reads a server amount such as "-12.50": ASCII digits, an optional minus, a "." and at
    /// most two decimals. Anything else is nil, so a bad value is never silently truncated.
    public init?(decimalString: String, currency: Currency) {
        guard Money.isPlainAmount(decimalString),
              let amount = Decimal(string: decimalString, locale: Locale(identifier: "en_US_POSIX"))
        else { return nil }
        self.init(amount: amount, currency: currency)
    }

    /// The amount in cents, for storage that must sort and compare exactly.
    public init(minorUnits: Int64, currency: Currency) {
        self.init(amount: Decimal(minorUnits) / 100, currency: currency)
    }

    /// Nil when the amount has a fraction of a cent or does not fit in an `Int64`.
    public var minorUnits: Int64? {
        let cents = amount * 100
        guard cents == Money.round(cents, places: 0),
              cents >= Decimal(Int64.min), cents <= Decimal(Int64.max)
        else { return nil }
        return Int64(exactly: NSDecimalNumber(decimal: cents))
    }

    /// Commercial rounding to the currency's decimals: halves go away from zero.
    public func rounded() -> Money {
        Money(amount: Money.round(amount, places: Money.decimalPlaces), currency: currency)
    }

    public var negated: Money { Money(amount: -amount, currency: currency) }

    /// Nil when the currencies differ.
    public func subtracting(_ other: Money) -> Money? {
        adding(other.negated)
    }

    /// Nil when any amount is in another currency.
    public static func sum(_ values: [Money], in currency: Currency) -> Money? {
        values.reduce(Money(amount: 0, currency: currency) as Money?) { total, value in
            total?.adding(value)
        }
    }

    /// Full precision: round once, after summing. Nil when the rate is for another currency.
    public func converted(using rate: ExchangeRate) -> Money? {
        guard rate.from == currency else { return nil }
        return Money(amount: amount * rate.rate, currency: rate.to)
    }

    private static func round(_ value: Decimal, places: Int) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, places, .plain)
        return output
    }

    private static func isPlainAmount(_ text: String) -> Bool {
        let unsigned = text.hasPrefix("-") ? text.dropFirst() : Substring(text)
        let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, parts.allSatisfy(isDigits) else { return false }
        return parts.count == 1 || parts[1].count <= decimalPlaces
    }

    /// Asks each character for itself. A range such as "0"..."9" also holds a digit with an accent or a keycap.
    private static func isDigits(_ part: Substring) -> Bool {
        !part.isEmpty && part.allSatisfy { $0.isASCII && $0.isNumber }
    }
}
