import Core
import Foundation
import MonetaNetworking
import SwiftUI

/// An account as other features may see it.
public struct AccountSummary: Sendable {
    public let id: String
    public let name: String
    /// "current", "travel", "savings" or "other".
    public let kind: String
    public let balance: Money

    init(_ account: Account) {
        id = account.id
        name = account.name
        kind = account.kind.rawValue
        balance = account.balance
    }
}

/// Every account, with what is known about the list itself.
public struct AccountsList: Sendable {
    public let accounts: [AccountSummary]
    /// False when the server sent an account this app cannot read or save. Its transactions are missing too.
    public let isComplete: Bool
    /// True when the server could not be asked and these are the saved ones.
    public let isStale: Bool

    init(_ snapshot: AccountsSnapshot, isStale: Bool) {
        accounts = snapshot.accounts.map(AccountSummary.init)
        isComplete = snapshot.isComplete
        self.isStale = isStale
    }
}

/// The public entry point of the Accounts feature. One instance serves one signed-in person.
@MainActor
public final class AccountsModule {
    private let repository: CachedAccountsRepository
    private let home: AccountsHomeViewModel

    /// - Parameters:
    ///   - client: Sends requests with the person's session.
    ///   - storeURL: Where their accounts are cached. Nil keeps them in memory only.
    public init(client: APIClient, storeURL: URL?, connectivity: any ConnectivityMonitoring) {
        let repository = CachedAccountsRepository(client: client, storeURL: storeURL)
        self.repository = repository
        home = AccountsHomeViewModel(
            loadAccounts: LoadAccountsUseCase(repository: repository),
            connectivity: connectivity
        )
    }

    /// The Home screen: `header`, the total and one card per account, then `footer`.
    public func makeHome(
        header: some View,
        footer: some View,
        onRefresh: @escaping () async -> Void
    ) -> some View {
        AccountsHomeView(viewModel: home, header: header, footer: footer, onRefresh: onRefresh)
    }

    /// The saved accounts, or the server's when nothing is saved yet.
    public func makeDirectory() -> @Sendable () async throws -> [AccountSummary] {
        let repository = repository
        return {
            let accounts: [Account] = if let saved = await repository.cached() {
                saved.accounts
            } else {
                try await repository.refresh().accounts
            }
            return accounts.map(AccountSummary.init)
        }
    }

    /// Whether `makeDirectory` gives every account. False when one could not be read or saved, so that a total
    /// over their transactions would be too small.
    public func makeCompleteness() -> @Sendable () async throws -> Bool {
        let repository = repository
        return {
            if let saved = await repository.cached() { return saved.isComplete }
            return try await repository.refresh().isComplete
        }
    }

    /// The accounts and balances as the server has them now. For a screen that must not show a
    /// saved balance, such as the transfer form. Throws the app's error when the server fails.
    public func makeBalances() -> @Sendable () async throws -> [AccountSummary] {
        let repository = repository
        return {
            try await repository.refresh().accounts.map(AccountSummary.init)
        }
    }

    /// The server's accounts, or the saved ones when it cannot be reached. For the export of a person's data.
    public func list() async throws -> AccountsList {
        do {
            var snapshot = try await repository.refresh()
            // The history covers the saved accounts, so one that could not be saved has no transactions there.
            if let saved = await repository.cached() {
                let missing = Set(snapshot.accounts.map(\.id)).subtracting(saved.accounts.map(\.id))
                snapshot.isComplete = snapshot.isComplete && missing.isEmpty
            }
            return AccountsList(snapshot, isStale: false)
        } catch {
            try Task.checkCancellation()
            guard let saved = await repository.cached() else { throw error }
            return AccountsList(saved, isStale: true)
        }
    }

    /// Converts with the same fixed demo rates as the total on Home. Not rounded.
    public nonisolated static func convert(_ money: Money, to currency: Currency) -> Money? {
        DemoExchangeRates.convert(money, to: currency)
    }

    /// The total that Home shows, from the saved accounts. Nil when one of them is missing.
    ///
    /// - Returns: The total, and whether an account in another currency was converted for it.
    public func savedTotal() async -> (amount: Money, isConverted: Bool)? {
        guard let saved = await repository.cached() else { return nil }
        guard let total = LoadAccountsUseCase.overview(saved).total else { return nil }
        return (total, saved.accounts.contains { $0.balance.currency != total.currency })
    }

    /// Loads the accounts again, for after money moved.
    public func reload() async {
        await home.load()
    }

    /// Removes what this feature saved, before the person's folder is deleted.
    public func erase() async {
        await repository.erase()
    }
}
