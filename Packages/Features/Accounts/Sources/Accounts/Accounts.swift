import Core
import Foundation
import MonetaNetworking
import SwiftUI

/// An account as other features may see it.
public struct AccountSummary: Sendable {
    public let id: String
    public let name: String
    public let balance: Money

    public init(id: String, name: String, balance: Money) {
        self.id = id
        self.name = name
        self.balance = balance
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
            return accounts.map { AccountSummary(id: $0.id, name: $0.name, balance: $0.balance) }
        }
    }

    /// The accounts and balances as the server has them now. For a screen that must not show a
    /// saved balance, such as the transfer form. Throws the app's error when the server fails.
    public func makeBalances() -> @Sendable () async throws -> [AccountSummary] {
        let repository = repository
        return {
            try await repository.refresh().accounts.map {
                AccountSummary(id: $0.id, name: $0.name, balance: $0.balance)
            }
        }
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
