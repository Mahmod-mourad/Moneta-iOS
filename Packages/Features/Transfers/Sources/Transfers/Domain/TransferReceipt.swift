import Core
import Foundation

enum TransferStatus: Equatable, Sendable {
    case pending
    case completed
    case failed
}

/// What the server says about a transfer it accepted.
struct TransferReceipt: Equatable, Sendable, Identifiable {
    let id: String
    let status: TransferStatus
    let amount: Money
    let debit: Money
    let fee: Money
    let rate: Decimal?
    let recipientName: String
    let iban: String
    let reference: String
    let createdAt: Date
    let updatedAt: Date
}

/// Why the server refused a transfer before moving any money.
enum TransferRejection: Equatable, Sendable {
    case insufficientFunds
    case invalidIBAN
    case limitExceeded
    case sameAccount
    /// The quote is gone, used or does not match. Starting again fixes it.
    case quoteUnusable
    /// The signature does not fit the request, or the bank does not know the key.
    case approvalInvalid
    case invalidRequest
    case other
}
