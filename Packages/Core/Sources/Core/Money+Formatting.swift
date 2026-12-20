import Foundation

extension Money {
    /// Formats the amount with the currency symbol and digits of `locale`.
    public func formatted(locale: Locale) -> String {
        amount.formatted(
            .currency(code: currency.rawValue).locale(locale)
        )
    }
}
