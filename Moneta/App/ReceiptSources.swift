import Foundation
import Receipts
import Transactions

/// Receipts ask the app, so they do not depend on Transactions.
extension UserSession {
    static func makeReceipts(folder: URL?, transactions: TransactionsModule) -> ReceiptsModule {
        ReceiptsModule(folder: folder) { date in
            // Also an incomplete history is of use here: it is only offered from, and never added up.
            try await transactions.history(since: date).rows.map(ReceiptTransaction.init)
        }
    }
}

extension ReceiptTransaction {
    init(_ row: TransactionsHistoryRow) {
        self.init(
            id: row.id, merchant: row.merchant, bookedAt: row.bookedAt, amount: row.amount, category: row.category
        )
    }
}
