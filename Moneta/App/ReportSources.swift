import Accounts
import Budgets
import Foundation
import Reports
import Transactions

/// Reports ask the app, so they depend on neither Transactions nor Budgets.
extension UserSession {
    static func makeReports(
        accounts: AccountsModule, transactions: TransactionsModule, budgets: BudgetsModule
    ) -> ReportsModule {
        ReportsModule(sources: ReportSources(
            history: reportHistory(accounts: accounts, transactions: transactions),
            budgets: { date in
                try await budgets.use(inMonthOf: date)?.map {
                    ReportBudget(category: $0.category, limit: $0.limit, spent: $0.spent, percent: $0.percent)
                }
            },
            categoryName: { TransactionsModule.categoryName($0, locale: $1) }
        ))
    }

    /// Without one of the accounts, a total would be too small and look right.
    static func reportHistory(
        accounts: AccountsModule, transactions: TransactionsModule
    ) -> @Sendable (Date) async throws -> ReportHistory {
        let hasEveryAccount = accounts.makeCompleteness()
        return { date in
            let history = try await transactions.history(since: date)
            let isEveryAccountHere = try await hasEveryAccount()
            return ReportHistory(
                transactions: history.rows.map {
                    ReportTransaction(
                        id: $0.id, bookedAt: $0.bookedAt, merchant: $0.merchant,
                        category: $0.category, amount: $0.amount
                    )
                },
                isComplete: history.isComplete && isEveryAccountHere, isStale: history.isStale
            )
        }
    }
}
