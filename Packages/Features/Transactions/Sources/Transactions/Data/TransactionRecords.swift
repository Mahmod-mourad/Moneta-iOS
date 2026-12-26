import Core
import Foundation
import SwiftData

@Model
final class TransactionRecord {
    #Unique<TransactionRecord>([\.id])
    #Index<TransactionRecord>([\.accountID])

    var id: String
    var accountID: String
    var bookedAt: Date
    var summary: String
    var merchant: String
    var category: String
    /// Cents, so that the stored value is exact.
    var amountMinor: Int64
    var currencyCode: String

    init(_ transaction: Transaction, amountMinor: Int64) {
        id = transaction.id
        accountID = transaction.accountID
        bookedAt = transaction.bookedAt
        summary = transaction.summary
        merchant = transaction.merchant
        category = transaction.bankCategory
        self.amountMinor = amountMinor
        currencyCode = transaction.amount.currency.rawValue
    }

    var transaction: Transaction? {
        guard let currency = Currency(rawValue: currencyCode) else { return nil }
        return Transaction(
            id: id,
            accountID: accountID,
            bookedAt: bookedAt,
            summary: summary,
            merchant: merchant,
            category: category,
            amount: Money(minorUnits: amountMinor, currency: currency)
        )
    }
}

@Model
final class FeedWindowRecord {
    #Unique<FeedWindowRecord>([\.accountID])

    var accountID: String
    var nextCursor: String?
    var oldestBookedAt: Date?
    var newestUnreadable: Date?

    init(_ window: FeedWindow) {
        accountID = window.accountID
        nextCursor = window.nextCursor
        oldestBookedAt = window.oldestBookedAt
        newestUnreadable = window.newestUnreadable
    }

    var window: FeedWindow {
        FeedWindow(
            accountID: accountID, nextCursor: nextCursor, oldestBookedAt: oldestBookedAt,
            newestUnreadable: newestUnreadable
        )
    }
}

enum TransactionsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [TransactionRecord.self, FeedWindowRecord.self] }
}

enum TransactionsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [TransactionsSchemaV1.self, TransactionsSchemaV2.self] }
    /// Two new tables, nothing to convert.
    static var stages: [MigrationStage] {
        [.lightweight(fromVersion: TransactionsSchemaV1.self, toVersion: TransactionsSchemaV2.self)]
    }
}
