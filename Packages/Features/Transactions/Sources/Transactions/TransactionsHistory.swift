import Core
import Foundation

/// A transaction as other features may see it.
public struct TransactionsHistoryRow: Sendable {
    public let id: String
    public let accountID: String
    public let bookedAt: Date
    public let merchant: String
    /// The bank's own line about it.
    public let summary: String
    public let category: String
    public let amount: Money
    /// What the person wrote.
    public let note: String
    public let tags: [String]
}

public struct TransactionsHistory: Sendable {
    /// Newest first. May reach further back than asked.
    public let rows: [TransactionsHistoryRow]
    /// False when a total over the range would be too small.
    public let isComplete: Bool
    /// True when only saved rows are here.
    public let isStale: Bool
}

extension TransactionsHistoryRow {
    init(_ row: Transaction) {
        self.init(
            id: row.id, accountID: row.accountID, bookedAt: row.bookedAt,
            merchant: row.merchant, summary: row.summary, category: row.category, amount: row.amount,
            note: row.annotation.note, tags: row.annotation.tags
        )
    }
}

extension TransactionsHistory {
    init(_ history: HistorySince) {
        self.init(
            rows: history.rows.map(TransactionsHistoryRow.init),
            isComplete: history.isComplete,
            isStale: history.isStale
        )
    }
}
