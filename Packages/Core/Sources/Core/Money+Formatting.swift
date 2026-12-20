import Foundation

extension Money {
    /// Display rounding is the formatter's rule for the currency (its usual decimals).
    /// Arithmetic rounding (splitting, fees) gets its own explicit rule when module 3 or 4 needs it.
    ///
    /// Formats the amount with the currency symbol and digits of `locale`.
    public func formatted(locale: Locale) -> String {
        amount.formatted(
            .currency(code: currency.rawValue).locale(locale)
        )
    }
}
