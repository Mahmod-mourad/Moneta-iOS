import Accounts
import Auth
import Core
import Foundation
import Insights
import MonetaNetworking
import Observability
import Transactions
import Transfers

/// The features that hold one person's data, wired to their folder.
@MainActor
struct UserSession {
    let user: SessionUser
    let accounts: AccountsModule
    let transactions: TransactionsModule
    let transfers: TransfersModule
    let insights: InsightsModule
    let counts: SessionCounts

    init(
        user: SessionUser, folder: URL?, client: APIClient, connectivity: any ConnectivityMonitoring,
        defaults: UserDefaults,
        deviceOwner: @escaping @Sendable (String) async -> DeviceOwnerCheck
    ) {
        self.user = user
        let counts = SessionCounts(folder: folder)
        self.counts = counts
        let accounts = AccountsModule(
            client: client, storeURL: folder?.appending(path: "accounts.store"), connectivity: connectivity
        )
        let directory = accounts.makeDirectory()
        self.accounts = accounts
        let transactions = TransactionsModule(
            client: client,
            storeURL: folder?.appending(path: "transactions.store"),
            connectivity: connectivity
        ) {
            try await directory().map { TransactionsAccount(id: $0.id, name: $0.name) }
        }
        self.transactions = transactions
        insights = Self.makeInsights(
            directory: directory, transactions: transactions, defaults: defaults, counts: counts
        )
        let balances = accounts.makeBalances()
        // Transfers asks the app, not Accounts or Auth, so it depends on neither (ADR 013).
        transfers = TransfersModule(
            client: client,
            accounts: { try await balances().map { TransferAccount(id: $0.id, name: $0.name, balance: $0.balance) } },
            confirmOwner: { reason in await OwnerCheckResult(deviceOwner(reason)) },
            // Money moved, so Home and the list load again. This is the only place the three meet.
            onBalancesChanged: { await accounts.reload(); await transactions.reload() },
            onResult: { counts.count(AnalyticsEvent($0)) }
        )
    }

    /// Insights asks the app, so it depends on neither Accounts nor Transactions.
    private static func makeInsights(
        directory: @escaping @Sendable () async throws -> [AccountSummary], transactions: TransactionsModule,
        defaults: UserDefaults, counts: SessionCounts
    ) -> InsightsModule {
        InsightsModule(
            history: { date in
                let history = try await transactions.history(since: date)
                let rows = history.rows.map {
                    InsightsTransaction(
                        id: $0.id, accountID: $0.accountID, bookedAt: $0.bookedAt,
                        merchant: $0.merchant, category: $0.category, amount: $0.amount
                    )
                }
                return InsightsHistory(transactions: rows, isComplete: history.isComplete, isStale: history.isStale)
            },
            accounts: { try await directory().map { InsightsAccount(id: $0.id, name: $0.name) } },
            defaults: defaults,
            onEvent: { counts.count(AnalyticsEvent($0)) }
        )
    }

    func erase() async {
        await counts.finish()
        await accounts.erase()
        await transactions.erase()
    }
}
