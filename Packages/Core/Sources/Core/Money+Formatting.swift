import Foundation

extension Money {
    /// Display rounding is the formatter's rule for the currency (its usual decimals).
    /// Arithmetic rounding is `rounded()`.
    ///
    /// Formats the amount with the currency symbol and digits of `locale`.
    public func formatted(locale: Locale) -> String {
        amount.formatted(
            .currency(code: currency.rawValue).locale(locale)
        )
    }
}
