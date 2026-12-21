import Core
import Foundation

/// The server's price for one transfer: valid for a few minutes, once, and only while the
/// account balance does not change.
struct Quote: Equatable, Sendable {
    let id: String
    let fromAccountID: String
    /// What the recipient gets.
    let amount: Money
    /// One unit of `amount`'s currency in the account currency. Nil for the same currency.
    let rate: Decimal?
    let fee: Money
    /// What leaves the account: the converted amount plus the fee.
    let debit: Money
    let expiresAt: Date
}

/// A validated transfer with its price, as shown on the review screen. `draft` is exactly what was
/// typed, so going back to edit restores it.
struct TransferReview: Equatable, Sendable {
    let draft: TransferDraft
    let transfer: ValidatedTransfer
    let quote: Quote
}

/// One key per confirmed transfer. A retry of that transfer sends the same key.
struct IdempotencyKey: Hashable, Sendable {
    let value: String

    init(_ value: String) {
        self.value = value
    }

    static func generate() -> IdempotencyKey {
        IdempotencyKey(UUID().uuidString)
    }
}
