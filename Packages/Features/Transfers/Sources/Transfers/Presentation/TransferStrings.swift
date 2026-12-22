import Core
import Foundation

/// The feature's strings as plain text, for what SwiftUI does not translate by itself: the Face ID
/// prompt. It follows the in-app language, not the device's.
enum TransferStrings {
    static func string(_ key: String, locale: Locale) -> String {
        Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
    }

    /// The text under the Face ID prompt. It names the exact amount and the recipient, so what the
    /// person approves is what they read. The IBAN is shortened to its last four characters.
    static func confirmationReason(for review: TransferReview, locale: Locale) -> String {
        let format = string("transfers.confirm.reason", locale: locale)
        let tail = String(review.transfer.iban.value.suffix(4))
        return String(
            format: format, locale: locale,
            isolated(review.quote.debit.formatted(locale: locale)), isolated(review.transfer.recipientName), tail
        )
    }

    /// "1 USD = 0.92 EUR", with each piece kept in its own direction so Arabic cannot reorder it.
    static func rate(_ rate: Decimal, from: Currency, to: Currency, locale: Locale) -> String {
        let number = rate.formatted(.number.precision(.fractionLength(2 ... 6)).locale(locale))
        return String(
            format: string("transfers.review.rate", locale: locale), locale: locale,
            isolated(from.rawValue), isolated(number), isolated(to.rawValue)
        )
    }

    /// Wraps text in first-strong isolates (U+2068 ... U+2069). A name or amount of another
    /// direction then stays put inside the sentence.
    static func isolated(_ text: String) -> String {
        "\u{2068}\(text)\u{2069}"
    }
}
