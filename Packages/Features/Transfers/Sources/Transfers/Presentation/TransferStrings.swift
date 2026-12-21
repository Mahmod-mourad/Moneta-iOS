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
            review.quote.debit.formatted(locale: locale), review.transfer.recipientName, tail
        )
    }
}
