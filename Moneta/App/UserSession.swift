import Accounts
import Auth
import Budgets
import Core
import Foundation
import Insights
import MonetaNetworking
import Observability
import Privacy
import Receipts
import Reports
import Sync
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
    let budgets: BudgetsModule
    let privacy: PrivacyModule
    let reports: ReportsModule
    let receipts: ReceiptsModule
    let counts: SessionCounts
    let sync: SyncEngine
    let triggers: SyncTriggers

    init(
        user: SessionUser, folder: URL?, client: APIClient, connectivity: any ConnectivityMonitoring,
        defaults: UserDefaults, about: PersonDetails,
        deviceOwner: @escaping @Sendable (String) async -> DeviceOwnerCheck
    ) {
        self.user = user
        let counts = SessionCounts(folder: folder)
        self.counts = counts
        // A file of its own, because the caches are deleted when they cannot be opened.
        let sync = SyncEngine(url: folder?.appending(path: "sync-queue.store"))
        self.sync = sync
        triggers = SyncTriggers(sync: sync, connectivity: connectivity)
        let accounts = AccountsModule(
            client: client, storeURL: folder?.appending(path: "accounts.store"), connectivity: connectivity
        )
        let directory = accounts.makeDirectory()
        self.accounts = accounts
        let transactions = TransactionsModule(
            client: client, storeURL: folder?.appending(path: "transactions.store"),
            connectivity: connectivity, sync: sync
        ) {
            try await directory().map { TransactionsAccount(id: $0.id, name: $0.name) }
        }
        self.transactions = transactions
        insights = Self.makeInsights(accounts: accounts, transactions: transactions, defaults: defaults, counts: counts)
        let sources = Self.budgetSources(accounts: accounts, transactions: transactions, locale: about.locale)
        let budgets = BudgetsModule(client: client, folder: folder, sync: sync, sources: sources)
        self.budgets = budgets
        reports = Self.makeReports(accounts: accounts, transactions: transactions, budgets: budgets)
        let receipts = Self.makeReceipts(client: client, folder: folder, sync: sync, transactions: transactions)
        self.receipts = receipts
        let balances = accounts.makeBalances()
        privacy = PrivacyModule(source: PersonalDataCollector(
            about: about, accounts: accounts, transactions: transactions,
            insights: insights, budgets: budgets, receipts: receipts, counts: counts
        ).collect)
        // Transfers asks the app, not Accounts or Auth, so it depends on neither (ADR 013).
        transfers = TransfersModule(
            client: client,
            accounts: { try await balances().map { TransferAccount(id: $0.id, name: $0.name, balance: $0.balance) } },
            confirmOwner: { reason in await OwnerCheckResult(deviceOwner(reason)) },
            // Money moved, so Home and the list load again and a budget may be used up. This is the only place they meet.
            onBalancesChanged: {
                await accounts.reload(); await transactions.reload(); await budgets.checkAlerts()
            },
            onResult: { counts.count(AnalyticsEvent($0)) }
        )
    }

    /// Insights asks the app, so it depends on neither Accounts nor Transactions.
    private static func makeInsights(
        accounts: AccountsModule, transactions: TransactionsModule, defaults: UserDefaults, counts: SessionCounts
    ) -> InsightsModule {
        let directory = accounts.makeDirectory()
        return InsightsModule(
            history: insightsHistory(accounts: accounts, transactions: transactions),
            accounts: { try await directory().map { InsightsAccount(id: $0.id, name: $0.name) } },
            defaults: defaults,
            onEvent: { counts.count(AnalyticsEvent($0)) }
        )
    }

    /// The rows for questions about spending. Without one of the accounts, a total would be too small and look right.
    static func insightsHistory(
        accounts: AccountsModule, transactions: TransactionsModule
    ) -> @Sendable (Date) async throws -> InsightsHistory {
        let hasEveryAccount = accounts.makeCompleteness()
        return { date in
            let history = try await transactions.history(since: date)
            let isEveryAccountHere = try await hasEveryAccount()
            let rows = history.rows.map {
                InsightsTransaction(
                    id: $0.id, accountID: $0.accountID, bookedAt: $0.bookedAt,
                    merchant: $0.merchant, category: $0.category, amount: $0.amount
                )
            }
            return InsightsHistory(
                transactions: rows, isComplete: history.isComplete && isEveryAccountHere, isStale: history.isStale
            )
        }
    }

    private static func budgetSources(
        accounts: AccountsModule, transactions: TransactionsModule, locale: @escaping @MainActor @Sendable () -> Locale
    ) -> BudgetSources {
        BudgetSources(
            spending: budgetSpending(accounts: accounts, transactions: transactions),
            convert: { AccountsModule.convert($0, to: $1) },
            categoryName: { TransactionsModule.categoryName($0, locale: $1) },
            locale: locale
        )
    }

    /// The rows that budgets are compared with. Also here a missing account makes the total too small.
    static func budgetSpending(
        accounts: AccountsModule, transactions: TransactionsModule
    ) -> @Sendable (Date) async throws -> BudgetSpending {
        let hasEveryAccount = accounts.makeCompleteness()
        return { date in
            let history = try await transactions.history(since: date)
            let isEveryAccountHere = try await hasEveryAccount()
            return BudgetSpending(
                items: history.rows.map { .init(category: $0.category, bookedAt: $0.bookedAt, amount: $0.amount) },
                isComplete: history.isComplete && isEveryAccountHere, isStale: history.isStale
            )
        }
    }

    /// Asks the system for time later, when there is something to send or a budget to watch.
    func scheduleBackgroundSync() async {
        let hasUnsentEdits = await sync.hasUnsentEdits()
        let watchesBudgets = await budgets.wantsBackgroundChecks()
        if hasUnsentEdits || watchesBudgets { BackgroundSync.schedule() }
    }

    func erase() async {
        privacy.erase()
        reports.erase()
        await receipts.erase()
        await counts.finish()
        // Before the caches are empty, or it would think that every budget is fine again.
        await budgets.erase()
        await sync.erase()
        await accounts.erase()
        await transactions.erase()
    }
}
