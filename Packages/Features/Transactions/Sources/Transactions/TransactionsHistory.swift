import Core
import Foundation

/// A transaction as other features may see it.
public struct TransactionsHistoryRow: Sendable {
    public let id: String
    public let accountID: String
    public let bookedAt: Date
    public let merchant: String
    public let category: String
    public let amount: Money
}

public struct TransactionsHistory: Sendable {
    /// Newest first. May reach further back than asked.
    public let rows: [TransactionsHistoryRow]
    /// False when a total over the range would be too small.
    public let isComplete: Bool
    /// True when only saved rows are here.
    public let isStale: Bool
}

extension TransactionsHistory {
    init(_ history: HistorySince) {
        self.init(
            rows: history.rows.map {
                TransactionsHistoryRow(
                    id: $0.id, accountID: $0.accountID, bookedAt: $0.bookedAt,
                    merchant: $0.merchant, category: $0.category, amount: $0.amount
                )
            },
            isComplete: history.isComplete,
            isStale: history.isStale
        )
    }
}
