import Core
import Foundation
import Observation

@MainActor
@Observable
final class TransactionsViewModel {
    private(set) var feed: FeedSnapshot?
    /// Set when the last load of the list failed. Saved rows stay on screen.
    private(set) var failure: AppError?
    private(set) var isLoadingMore = false
    private(set) var moreFailed = false
    /// Nil when the person is not searching.
    private(set) var search: SearchResult?
    private(set) var searchFailure: AppError?
    private(set) var isSearching = false
    var query = ""
    private(set) var accountNames: [String: String] = [:]

    private let loadFeed: LoadTransactionsUseCase
    private let loadMore: LoadMoreTransactionsUseCase
    private let searchRows: SearchTransactionsUseCase
    private let debounce: @Sendable () async throws -> Void
    private var generation = 0

    init(
        loadFeed: LoadTransactionsUseCase,
        loadMore: LoadMoreTransactionsUseCase,
        searchRows: SearchTransactionsUseCase,
        debounce: @escaping @Sendable () async throws -> Void = { try await Task.sleep(for: .milliseconds(300)) }
    ) {
        self.loadFeed = loadFeed
        self.loadMore = loadMore
        self.searchRows = searchRows
        self.debounce = debounce
    }

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var rows: [Transaction] { (trimmedQuery.isEmpty ? feed?.rows : search?.rows) ?? [] }

    func load() async {
        generation += 1
        let current = generation
        accountNames = await names()
        do {
            for try await next in loadFeed.execute() where current == generation {
                feed = next
            }
            if current == generation, !Task.isCancelled { (failure, moreFailed) = (nil, false) }
        } catch is CancellationError {
            return
        } catch {
            if current == generation { failure = error as? AppError ?? .unknown }
        }
    }

    /// Called as the end of the list comes near. Safe to call many times.
    func loadOlder() async {
        guard trimmedQuery.isEmpty, feed?.hasMore == true, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let current = generation
        do {
            let next = try await loadMore.execute()
            if current == generation { (feed, moreFailed) = (next, false) }
        } catch is CancellationError {
            return
        } catch {
            moreFailed = true
        }
    }

    /// Run in a task keyed by the query, so a newer query cancels this one.
    func runSearch() async {
        let text = trimmedQuery
        searchFailure = nil
        guard !text.isEmpty else {
            (search, isSearching) = (nil, false)
            return
        }
        isSearching = true
        do {
            try await debounce()
            let result = try await searchRows.execute(text)
            // A late answer to an older query must not replace a newer one.
            guard !Task.isCancelled, text == trimmedQuery else { return }
            (search, isSearching) = (result, false)
        } catch is CancellationError {
            return
        } catch {
            guard text == trimmedQuery else { return }
            (search, isSearching) = (nil, false)
            searchFailure = error as? AppError ?? .unknown
        }
    }

    private func names() async -> [String: String] {
        guard let accounts = try? await loadFeed.accounts() else { return accountNames }
        return Dictionary(accounts.map { ($0.id, $0.name) }) { first, _ in first }
    }
}
