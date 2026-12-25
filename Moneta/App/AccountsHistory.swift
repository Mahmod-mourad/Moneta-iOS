import Accounts
import Foundation
import Transactions

/// The transactions of every account, for insights, budgets and reports. Without one of the accounts a total would be
/// too small and look right.
struct AccountsHistory {
    let rows: [TransactionsHistoryRow]
    let isComplete: Bool
    let isStale: Bool

    /// Asks for the bank's accounts first: the history covers the saved ones, and there may be a new one.
    @MainActor
    init(accounts: AccountsModule, transactions: TransactionsModule, since date: Date) async throws {
        let list = try await accounts.list()
        let history = try await transactions.history(since: date)
        rows = history.rows
        isComplete = history.isComplete && list.isComplete
        isStale = history.isStale || list.isStale
    }
}
