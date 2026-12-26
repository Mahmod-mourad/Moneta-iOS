import Core
import Foundation

/// A transaction as the app hands it to this feature.
public struct ReceiptTransaction: Identifiable, Hashable, Sendable {
    public let id: String
    public let merchant: String
    public let bookedAt: Date
    public let amount: Money
    public let category: String

    public init(id: String, merchant: String, bookedAt: Date, amount: Money, category: String) {
        self.id = id
        self.merchant = merchant
        self.bookedAt = bookedAt
        self.amount = amount
        self.category = category
    }
}

/// What the person confirmed, not what was read.
struct ReceiptDetails: Equatable, Sendable {
    var merchant = ""
    var total: Money?
    var day: ReceiptDay?
}

/// A kept picture. It never moves money and never changes a transaction.
struct Receipt: Identifiable, Equatable, Sendable {
    let id: UUID
    /// Nil while it waits for its transaction, for example one that the bank has not booked yet.
    var transactionID: String?
    let details: ReceiptDetails
    let addedAt: Date
    /// False for one that was added on another phone, or before a log out: only what it says is synced.
    var hasPicture = true
}

/// A picture that was read and not kept yet.
struct ReceiptDraft: Equatable, Sendable {
    let jpeg: Data
    let reading: ReceiptReading
}
