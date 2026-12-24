import Core
import Foundation
import MonetaNetworking
import NetworkingBridge

/// The server is the truth; the store keeps what was seen for when it cannot be reached.
struct CachedTransactionsRepository: TransactionsRepository, CategorySaving {
    let client: APIClient
    let store: Task<TransactionStore?, Never>
    let overrides: CategoryOverrideStore
    let logger = AppLogger.make(category: "transactions")

    init(client: APIClient, storeURL: URL?) {
        self.client = client
        // Off the main actor, so the store's work never runs on the main thread.
        store = Task.detached { try? TransactionStoreFactory.make(url: storeURL) }
        overrides = CategoryOverrideStore(
            url: storeURL?.deletingLastPathComponent().appending(path: "category-overrides.json")
        )
    }

    func cached() async -> FeedSnapshot {
        do {
            guard let store = await store.value else { return FeedSnapshot(rows: [], hasMore: false) }
            let (rows, windows) = try await store.contents()
            return FeedSnapshot(
                rows: await withAcceptedCategories(Feed.visible(rows, windows)),
                hasMore: windows.contains { !$0.reachedEnd },
                newestUnreadable: windows.compactMap(\.newestUnreadable).max()
            )
        } catch {
            logger.error("The saved transactions could not be read")
            return FeedSnapshot(rows: [], hasMore: false)
        }
    }

    func refresh(accountIDs: [String]) async throws -> FeedSnapshot {
        let store = try await openStore()
        let pages = try await firstPages(accountIDs: accountIDs, search: nil)
        try await store.keepOnly(accountIDs: Set(accountIDs))
        for (accountID, page) in pages {
            try await store.refresh(accountID: accountID, with: page)
        }
        return await cached()
    }

    func loadMore() async throws -> FeedSnapshot {
        let store = try await openStore()
        for window in Feed.windowsToPage(try await store.windows()) {
            try await appendOlderPage(to: window, in: store, limit: TransactionsEndpoints.pageSize)
        }
        return await cached()
    }

    func backfill() async throws -> FeedReach {
        let store = try await openStore()
        for window in try await store.windows() where !window.reachedEnd {
            try await appendOlderPage(to: window, in: store, limit: TransactionsEndpoints.largestPage)
        }
        let windows = try await store.windows()
        return FeedReach(hasMore: windows.contains { !$0.reachedEnd }, oldest: Feed.horizon(windows))
    }

    /// Answers with the first page of each account. Where one account has more, the merged list is
    /// cut there, so that it has no hole. Found rows are not saved: they would look like the feed.
    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult {
        let pages = try await firstPages(accountIDs: accountIDs, search: text).map(\.page)
        let cuts = pages.filter { $0.nextCursor != nil }.compactMap { $0.items.last?.bookedAt }
        let limit = cuts.max() ?? .distantPast
        let found = pages.flatMap(\.items).filter { $0.bookedAt >= limit }.sorted(by: Transaction.newestFirst)
        return SearchResult(rows: await withAcceptedCategories(found), savedOnly: false, truncated: !cuts.isEmpty)
    }

    private func appendOlderPage(to window: FeedWindow, in store: TransactionStore, limit: Int) async throws {
        guard let cursor = window.nextCursor else { return }
        let endpoint = TransactionsEndpoints.page(accountID: window.accountID, cursor: cursor, limit: limit)
        let page = try await fetch(endpoint)
        try await store.append(page, accountID: window.accountID, after: cursor)
    }

    func erase() async {
        try? await store.value?.erase()
        await overrides.erase()
    }

    func setCategory(_ category: String, for transactionID: String) async throws {
        try await overrides.set(category, for: transactionID)
    }

    private func withAcceptedCategories(_ rows: [Transaction]) async -> [Transaction] {
        let accepted = await overrides.all()
        return rows.map { row in accepted[row.id].map(row.with(category:)) ?? row }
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
        var items: [Transaction] = []
        var unreadable: [Date] = []
        for item in dto.items {
            // Without cents it could not be saved either.
            if let row = TransactionMapper.transaction(from: item), row.amount.minorUnits != nil {
                items.append(row)
            } else {
                unreadable.append(TransactionMapper.bookedAt(ofUnreadable: item))
            }
        }
        if !unreadable.isEmpty { logger.error("A transaction could not be read and was skipped") }
        return TransactionPage(items: items, nextCursor: dto.nextCursor, newestUnreadable: unreadable.max())
    }
}
