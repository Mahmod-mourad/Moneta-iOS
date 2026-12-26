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
                guard let uses = try await budgets.use(inMonthOf: date) else { return nil }
                return ReportBudgets(items: uses.items.map {
                    ReportBudget(category: $0.category, limit: $0.limit, spent: $0.spent, percent: $0.percent)
                }, isStale: uses.isStale)
            },
            categoryName: { TransactionsModule.categoryName($0, locale: $1) }
        ))
    }

    static func reportHistory(
        accounts: AccountsModule, transactions: TransactionsModule
    ) -> @Sendable (Date) async throws -> ReportHistory {
        { date in
            let history = try await AccountsHistory(accounts: accounts, transactions: transactions, since: date)
            return ReportHistory(
                transactions: history.rows.map {
                    ReportTransaction(
                        id: $0.id, bookedAt: $0.bookedAt, merchant: $0.merchant,
                        category: $0.category, amount: $0.amount
                    )
                },
                isComplete: history.isComplete, isStale: history.isStale
            )
        }
    }
}
