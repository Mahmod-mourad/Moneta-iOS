import Core
import Foundation
import MonetaNetworking
import SwiftUI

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

    /// Removes what this feature saved, before the person's folder is deleted.
    public func erase() async {
        await repository.erase()
    }
}
