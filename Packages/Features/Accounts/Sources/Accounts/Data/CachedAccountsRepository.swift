import Core
import Foundation
import MonetaNetworking
import NetworkingBridge
import os

/// The server is the truth; the store keeps the last answer for when it cannot be reached.
struct CachedAccountsRepository: AccountsRepository {
    private let client: APIClient
    private let store: Task<AccountStore?, Never>
    private let now: @Sendable () -> Date
    private let logger = AppLogger.make(category: "accounts")

    init(client: APIClient, storeURL: URL?, now: @escaping @Sendable () -> Date = { Date() }) {
        self.client = client
        self.now = now
        // Off the main actor, so the store's work never runs on the main thread.
        store = Task.detached { try? AccountStoreFactory.make(url: storeURL) }
    }

    func cached() async -> AccountsSnapshot? {
        do {
            return try await store.value?.snapshot()
        } catch {
            logger.error("The saved accounts could not be read")
            return nil
        }
    }

    func refresh() async throws -> AccountsSnapshot {
        let store = await store.value
        let request = await store?.startRequest() ?? 0
        let list: AccountListDTO
        do {
            list = try await client.send(AccountsEndpoints.list())
        } catch {
            throw APIErrorMapping.translate(error)
        }
        let accounts = list.items.compactMap(AccountMapper.account(from:))
        if accounts.count < list.items.count {
            logger.error("An account was skipped: unsupported currency or unreadable balance")
        }
        let snapshot = AccountsSnapshot(
            accounts: accounts, updatedAt: now(), isComplete: accounts.count == list.items.count
        )
        // An answer that cannot be saved is still worth showing.
        do {
            try await store?.replace(with: snapshot, request: request)
        } catch {
            logger.error("The accounts could not be saved")
        }
        return snapshot
    }

    func erase() async {
        try? await store.value?.erase()
    }
}
