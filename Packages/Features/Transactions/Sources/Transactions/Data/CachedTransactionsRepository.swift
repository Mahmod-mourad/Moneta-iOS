import Core
import Foundation
import MonetaNetworking
import NetworkingBridge

/// The server is the truth; the store keeps what was seen for when it cannot be reached.
struct CachedTransactionsRepository: TransactionsRepository {
    let client: APIClient
    let store: Task<TransactionStore?, Never>
    let logger = AppLogger.make(category: "transactions")

    init(client: APIClient, storeURL: URL?) {
        self.client = client
        // Off the main actor, so the store's work never runs on the main thread.
        store = Task.detached { try? TransactionStoreFactory.make(url: storeURL) }
    }

    func cached() async -> FeedSnapshot {
        do {
            guard let store = await store.value else { return FeedSnapshot(rows: [], hasMore: false) }
            let windows = try await store.windows()
            return FeedSnapshot(
                rows: Feed.visible(try await store.rows(), windows),
                hasMore: windows.contains { !$0.reachedEnd }
            )
        } catch {
            logger.error("The saved transactions could not be read")
            return FeedSnapshot(rows: [], hasMore: false)
        }
    }

    func refresh(accountIDs: [String]) async throws -> FeedSnapshot {
        let store = try await openStore()
        let pages = try await firstPages(accountIDs: accountIDs, search: nil)
        let windows = try await store.windows()
        for (accountID, page) in pages {
            let change = Feed.refreshing(
                accountID: accountID,
                window: windows.first { $0.accountID == accountID },
                saved: try await store.rows(accountID: accountID),
                with: page
            )
            try await store.apply(change, rows: page.items)
        }
        return await cached()
    }

    func loadMore() async throws -> FeedSnapshot {
        let store = try await openStore()
        for window in Feed.windowsToPage(try await store.windows()) {
            let next = TransactionsEndpoints.page(accountID: window.accountID, cursor: window.nextCursor)
            let page = try await fetch(next)
            try await store.apply(Feed.appending(page, to: window), rows: page.items)
        }
        return await cached()
    }

    func backfill() async throws -> Bool {
        let store = try await openStore()
        var hasMore = false
        for window in try await store.windows() where !window.reachedEnd {
            let endpoint = TransactionsEndpoints.page(
                accountID: window.accountID, cursor: window.nextCursor, limit: TransactionsEndpoints.largestPage
            )
            let page = try await fetch(endpoint)
            try await store.apply(Feed.appending(page, to: window), rows: page.items)
            hasMore = hasMore || page.nextCursor != nil
        }
        return hasMore
    }

    func search(_ text: String, accountIDs: [String]) async throws -> [Transaction] {
        let pages = try await firstPages(accountIDs: accountIDs, search: text)
        let found = pages.flatMap(\.page.items).sorted(by: Transaction.newestFirst)
        // Kept so that a found row can be opened, also offline.
        try? await store.value?.save(found)
        return found
    }

    func erase() async {
        try? await store.value?.erase()
    }

    private func openStore() async throws -> TransactionStore {
        guard let store = await store.value else { throw AppError.unknown }
        return store
    }

    private func firstPages(
        accountIDs: [String],
        search: String?
    ) async throws -> [(accountID: String, page: TransactionPage)] {
        try await withThrowingTaskGroup(of: (String, TransactionPage).self) { group in
            for id in accountIDs {
                group.addTask { (id, try await fetch(TransactionsEndpoints.page(accountID: id, search: search))) }
            }
            var pages: [(accountID: String, page: TransactionPage)] = []
            for try await (id, page) in group { pages.append((id, page)) }
            return pages
        }
    }

    private func fetch(_ endpoint: Endpoint<TransactionPageDTO>) async throws -> TransactionPage {
        let dto: TransactionPageDTO
        do {
            dto = try await client.send(endpoint)
        } catch {
            throw APIErrorMapping.translate(error)
        }
        let items = dto.items.compactMap(TransactionMapper.transaction(from:))
        if items.count < dto.items.count { logger.error("A transaction could not be read and was skipped") }
        return TransactionPage(items: items, nextCursor: dto.nextCursor)
    }
}
