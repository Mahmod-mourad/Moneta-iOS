import Combine
import Core
import Foundation
import Observation

@MainActor
@Observable
final class TransactionsViewModel {
    private(set) var feed: FeedSnapshot? { didSet { rebuild() } }
    /// What the list shows, kept so that scrolling never filters again.
    private(set) var rows: [Transaction] = []
    var filter = TransactionFilter() { didSet { rebuild() } }
    private(set) var isLoadingHistory = false
    private(set) var historyFailed = false
    private(set) var isOnline = true
    /// Set when the last load of the list failed. Saved rows stay on screen.
    private(set) var failure: AppError?
    private(set) var isLoadingMore = false
    private(set) var moreFailed = false
    /// Nil when the person is not searching.
    private(set) var search: SearchResult? { didSet { rebuild() } }
    private(set) var searchFailure: AppError?
    private(set) var isSearching = false
    var query = "" { didSet { typed(after: oldValue) } }
    /// The text to search for. Nil while the person is still typing, which also cancels an older search.
    private(set) var settledQuery: String? = ""
    private(set) var accounts: [FeedAccount] = []

    private let loadFeed: LoadTransactionsUseCase
    private let loadMore: LoadMoreTransactionsUseCase
    private let loadHistory: LoadHistoryUseCase
    private let connectivity: any ConnectivityMonitoring
    private let calendar: Calendar
    private let searchRows: SearchTransactionsUseCase
    private let typing = PassthroughSubject<String, Never>()
    private var settling: AnyCancellable?
    private var generation = 0

    init(
        loadFeed: LoadTransactionsUseCase,
        loadMore: LoadMoreTransactionsUseCase,
        searchRows: SearchTransactionsUseCase,
        loadHistory: LoadHistoryUseCase,
        connectivity: any ConnectivityMonitoring,
        calendar: Calendar = .current,
        settling: Settling = TransactionsViewModel.pause
    ) {
        self.loadFeed = loadFeed
        self.loadMore = loadMore
        self.searchRows = searchRows
        self.loadHistory = loadHistory
        self.connectivity = connectivity
        self.calendar = calendar
        // Delivered on the main queue, by `pause` or by the test.
        self.settling = settling(typing.eraseToAnyPublisher()).sink { [weak self] text in
            MainActor.assumeIsolated { self?.settle(on: text) }
        }
    }

    /// Decides when typed text is worth searching for (ADR 010).
    typealias Settling = (AnyPublisher<String, Never>) -> AnyPublisher<String, Never>

    /// 300 ms without a new letter.
    static let pause: @Sendable (AnyPublisher<String, Never>) -> AnyPublisher<String, Never> = { typing in
        typing.debounce(for: .milliseconds(300), scheduler: DispatchQueue.main).eraseToAnyPublisher()
    }

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The oldest time the list reaches, while there is more on the server.
    var coveredSince: Date? { feed?.hasMore == true ? feed?.rows.last?.bookedAt : nil }

    var notices: [TransactionNotice] {
        var notices: [TransactionNotice] = []
        if !isOnline { notices.append(.offline) }
        if filter.isActive, let since = coveredSince {
            if isLoadingHistory {
                notices.append(.loadingHistory(since: since))
            } else if historyFailed {
                notices.append(.historyFailed(since: since))
            }
        }
        if trimmedQuery.isEmpty {
            if failure != nil, isOnline { notices.append(.savedData) }
        } else if search?.truncated == true {
            notices.append(.searchNewest)
        } else if search?.savedOnly == true {
            notices.append(.searchSaved)
        }
        return notices
    }

    var footer: TransactionFooter? {
        if isLoadingMore { return .loading }
        return moreFailed && trimmedQuery.isEmpty ? .retry : nil
    }

    private func rebuild() {
        let base = (trimmedQuery.isEmpty ? feed?.rows : search?.rows) ?? []
        rows = filter.apply(to: base, calendar: calendar)
    }

    private func typed(after old: String) {
        rebuild()
        guard trimmedQuery != old.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        searchFailure = nil
        guard !trimmedQuery.isEmpty else {
            (search, isSearching, settledQuery) = (nil, false, "")
            return
        }
        (isSearching, settledQuery) = (true, nil)
        typing.send(trimmedQuery)
    }

    private func settle(on text: String) {
        // The text may have been cleared or changed since.
        if text == trimmedQuery { settledQuery = text }
    }

    func load() async {
        generation += 1
        let current = generation
        if let latest = try? await loadFeed.accounts() { accounts = latest }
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
    func loadOlder(retrying: Bool = false) async {
        // After a failure only the button asks again, not every row that comes into view.
        guard retrying || !moreFailed,
              trimmedQuery.isEmpty,
              !filter.isActive,
              feed?.hasMore == true,
              !isLoadingMore
        else { return }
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

    /// Run in a task keyed by the filter and by whether a list exists. Loads older pages only when
    /// the filter could be wrong without them.
    func completeHistory() async {
        historyFailed = false
        guard feed?.hasMore == true, let oldest = feed?.rows.last?.bookedAt,
              filter.needsHistory(before: oldest, calendar: calendar)
        else { return }
        isLoadingHistory = true
        defer { isLoadingHistory = false }
        do {
            for try await next in loadHistory.execute() { feed = next }
        } catch is CancellationError {
            return
        } catch {
            historyFailed = true
        }
    }

    /// Loads again when the network comes back. Runs until its task is cancelled.
    func watchConnectivity() async {
        for await online in connectivity.updates() {
            let cameBack = online && !isOnline
            isOnline = online
            if cameBack {
                await load()
                await runSearch()
            }
        }
    }

    /// Run in a task keyed by `settledQuery`, so that more typing cancels this one.
    func runSearch() async {
        guard let text = settledQuery, !text.isEmpty else { return }
        (searchFailure, isSearching) = (nil, true)
        do {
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

    func accountName(_ id: String) -> String? {
        accounts.first { $0.id == id }?.name
    }
}

/// The details of one row.
extension TransactionsViewModel {
    /// Also a row that the filter hides, so that its details stay open when a change filters it out.
    func transaction(_ id: String) -> Transaction? {
        let shown = trimmedQuery.isEmpty ? feed?.rows : search?.rows
        return (shown ?? []).first { $0.id == id } ?? feed?.rows.first { $0.id == id }
    }

    /// Shows a category that was saved, in the list and in the search results, without the server.
    func show(category: String, for id: String) {
        func changed(_ rows: [Transaction]) -> [Transaction] {
            rows.map { $0.id == id ? $0.with(category: category) : $0 }
        }
        if let feed {
            self.feed = FeedSnapshot(
                rows: changed(feed.rows), hasMore: feed.hasMore, newestUnreadable: feed.newestUnreadable
            )
        }
        if let search {
            self.search = SearchResult(
                rows: changed(search.rows), savedOnly: search.savedOnly, truncated: search.truncated
            )
        }
    }
}
