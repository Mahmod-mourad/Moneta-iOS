import Accounts
import Auth
import Core
import Foundation
import MonetaNetworking
import Transactions
import Transfers

/// The features that hold one person's data, wired to their folder.
@MainActor
struct UserSession {
    let user: SessionUser
    let accounts: AccountsModule
    let transactions: TransactionsModule
    let transfers: TransfersModule

    init(
        user: SessionUser, folder: URL?, client: APIClient, connectivity: any ConnectivityMonitoring,
        deviceOwner: @escaping @Sendable (String) async -> DeviceOwnerCheck
    ) {
        self.user = user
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
        let balances = accounts.makeBalances()
        // Transfers asks the app, not Accounts or Auth, so it depends on neither (ADR 013).
        transfers = TransfersModule(
            client: client,
            accounts: { try await balances().map { TransferAccount(id: $0.id, name: $0.name, balance: $0.balance) } },
            confirmOwner: { reason in
                switch await deviceOwner(reason) {
                case .passed: .passed
                case .cancelled: .cancelled
                case .failed: .failed
                case .unavailable: .unavailable
                }
            },
            // Money moved, so Home and the list load again. This is the only place the three meet.
            onBalancesChanged: { await accounts.reload(); await transactions.reload() }
        )
    }

    func erase() async {
        await accounts.erase()
        await transactions.erase()
    }
}
