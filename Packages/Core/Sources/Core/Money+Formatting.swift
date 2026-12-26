import Foundation

extension Money {
    /// Display rounding is the formatter's rule for the currency (its usual decimals).
    /// Arithmetic rounding is `rounded()`.
    ///
    /// Formats the amount with the currency symbol and digits of `locale`.
    public func formatted(locale: Locale) -> String {
        let text = amount.formatted(
            .currency(code: currency.rawValue).locale(locale)
        )
        // A sign has no direction of its own, so an Arabic line would show the "US$" at its end as "$US". The mark is
        // not visible and gives the sign the direction of its letters.
        guard text.hasSuffix("$"), locale.language.characterDirection == .rightToLeft else { return text }
        return text + "\u{200E}"
    }
}
