import Accounts
import Auth
import Core
import Foundation
import MonetaNetworking
import Transactions

/// The features that hold one person's data, wired to their folder.
@MainActor
struct UserSession {
    let user: SessionUser
    let accounts: AccountsModule
    let transactions: TransactionsModule

    init(user: SessionUser, folder: URL?, client: APIClient, connectivity: any ConnectivityMonitoring) {
        self.user = user
        let accounts = AccountsModule(
            client: client, storeURL: folder?.appending(path: "accounts.store"), connectivity: connectivity
        )
        let directory = accounts.makeDirectory()
        self.accounts = accounts
        transactions = TransactionsModule(
            client: client,
            storeURL: folder?.appending(path: "transactions.store"),
            connectivity: connectivity
        ) {
            try await directory().map { TransactionsAccount(id: $0.id, name: $0.name) }
        }
    }

    func erase() async {
        await accounts.erase()
        await transactions.erase()
    }
}
