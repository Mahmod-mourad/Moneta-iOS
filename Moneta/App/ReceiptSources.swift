import Foundation
import MonetaNetworking
import Receipts
import Sync
import Transactions

/// Receipts ask the app, so they do not depend on Transactions.
extension UserSession {
    static func makeReceipts(
        client: APIClient, folder: URL?, sync: SyncEngine, transactions: TransactionsModule
    ) -> ReceiptsModule {
        ReceiptsModule(client: client, folder: folder, sync: sync) { date in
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
