import Foundation

/// Currencies the app supports. Raw value is the ISO 4217 code.
public enum Currency: String, CaseIterable, Codable, Sendable {
    case eur = "EUR"
    case usd = "USD"
    case egp = "EGP"
    case aed = "AED"
    case sar = "SAR"
}

/// An amount of money in one currency. Always `Decimal`, never `Double`.
public struct Money: Hashable, Codable, Sendable {
    public let amount: Decimal
    public let currency: Currency

    public init(amount: Decimal, currency: Currency) {
        self.amount = amount
        self.currency = currency
    }

    public var isNegative: Bool { amount < 0 }
    public var isZero: Bool { amount == 0 }

    /// Adds two amounts. Returns nil when the currencies differ.
    public func adding(_ other: Money) -> Money? {
        guard currency == other.currency else { return nil }
        return Money(amount: amount + other.amount, currency: currency)
    }
}
