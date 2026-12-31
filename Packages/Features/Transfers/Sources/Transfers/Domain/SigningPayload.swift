import Core
import Foundation

/// The signature under one transfer, and which key of the bank's list made it.
struct TransferApproval: Equatable, Sendable {
    let keyID: String
    /// ECDSA on P-256 with SHA-256, in DER, written in base64.
    let signature: String
}

/// The exact bytes that a person approves: seven lines, joined by a line feed.
///
/// The bank builds the same lines from the request it gets, so a changed amount or recipient does not fit the
/// signature.
/// The recipient's name and the reference are not part of it. See ADR 038.
enum SigningPayload {
    /// Names the format, so that a later one can never be mistaken for this one.
    private static let format = "moneta-transfer-v1"

    /// Nil when a field has a space, a line break or anything else that could make two transfers look alike.
    static func make(for review: TransferReview, key: IdempotencyKey) -> Data? {
        let transfer = review.transfer
        let fields = [
            format, review.quote.id, transfer.fromAccountID, transfer.amount.twoDecimals,
            transfer.amount.currency.rawValue, transfer.iban.value, key.value
        ]
        let printable = UInt8(ascii: "!") ... UInt8(ascii: "~")
        guard fields.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy(printable.contains) }) else { return nil }
        return Data(fields.joined(separator: "\n").utf8)
    }
}

extension Money {
    /// Two decimals, ASCII, no sign: how an amount is sent and signed.
    var twoDecimals: String {
        amount.formatted(
            .number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(2)).grouping(.never)
        )
    }
}
