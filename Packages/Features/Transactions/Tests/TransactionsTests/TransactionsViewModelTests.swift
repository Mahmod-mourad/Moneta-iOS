import Combine
import Core
import Foundation
import Synchronization
import Testing
@testable import Transactions

/// Answers searches when the test says so.
private final class ScriptedRepository: TransactionsRepository {
    private struct State {
        var waiting: [String: CheckedContinuation<[Transaction], Never>] = [:]
        var searched: [String] = []
        var loadMoreCalls = 0
        var backfillCalls = 0
        var failure: AppError?
        var saved: [Transaction] = []
    }

    private let state = Mutex(State())

    var searched: [String] { state.withLock { $0.searched } }
    var loadMoreCalls: Int { state.withLock { $0.loadMoreCalls } }
    var backfillCalls: Int { state.withLock { $0.backfillCalls } }
    func fail(_ error: AppError?, saved: [Transaction] = []) {
        state.withLock { ($0.failure, $0.saved) = (error, saved) }
    }

    func cached() async -> FeedSnapshot {
        FeedSnapshot(rows: state.withLock { $0.saved }, hasMore: false)
    }

    func refresh(accountIDs: [String]) async throws -> FeedSnapshot {
        if let failure = state.withLock({ $0.failure }) { throw failure }
        return FeedSnapshot(rows: [row("new", at: 2)], hasMore: true)
    }

    func loadMore() async throws -> FeedSnapshot {
        state.withLock { $0.loadMoreCalls += 1 }
        if let failure = state.withLock({ $0.failure }) { throw failure }
        return FeedSnapshot(rows: [row("new", at: 2), row("old", at: 1)], hasMore: false)
    }

    func backfill() async throws -> FeedReach {
        state.withLock { $0.backfillCalls += 1 }
        if let failure = state.withLock({ $0.failure }) { throw failure }
        return FeedReach(hasMore: false, oldest: nil)
    }

    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult {
        if let failure = state.withLock({ $0.failure }) { throw failure }
        let rows = await withCheckedContinuation { continuation in
            state.withLock {
                $0.searched.append(text)
                $0.waiting[text] = continuation
            }
        }
        return SearchResult(rows: rows, savedOnly: false)
    }

    func answer(_ text: String, with rows: [Transaction]) {
        state.withLock { $0.waiting.removeValue(forKey: text) }?.resume(returning: rows)
    }
}

private struct FixedConnectivity: ConnectivityMonitoring {
    func updates() -> AsyncStream<Bool> { AsyncStream { $0.finish() } }
}

@MainActor
struct TransactionsViewModelTests {
    private let repository = ScriptedRepository()
    private let annotations = FakeAnnotations()

    /// Typing settles at once unless the test says otherwise.
    private func viewModel(settling: @escaping TransactionsViewModel.Settling = { $0 }) -> TransactionsViewModel {
        let accounts: AccountsProvider = { [FeedAccount(id: "a", name: "Main")] }
        return TransactionsViewModel(
            loadFeed: LoadTransactionsUseCase(repository: repository, accounts: accounts),
            loadMore: LoadMoreTransactionsUseCase(repository: repository),
            searchRows: SearchTransactionsUseCase(repository: repository, accounts: accounts),
            loadHistory: LoadHistoryUseCase(repository: repository),
            annotateRows: AnnotateRowsUseCase(repository: annotations),
            syncStatuses: { AsyncStream { $0.finish() } },
            connectivity: FixedConnectivity(),
            settling: settling
        )
    }

    private func waitForSearch(_ text: String) async {
        while !repository.searched.contains(text) { await Task.yield() }
    }

    @Test func loadsThenPagesOnceAndStopsAtTheEnd() async {
        let viewModel = viewModel()
        await viewModel.load()
        #expect(viewModel.rows.map(\.id) == ["new"])
        async let first: Void = viewModel.loadOlder()
        async let second: Void = viewModel.loadOlder()
        _ = await (first, second)
        await viewModel.loadOlder()
        #expect(repository.loadMoreCalls == 1)
        #expect(viewModel.rows.map(\.id) == ["new", "old"])
    }

    @Test func aFailedPageCanBeRetried() async {
        let viewModel = viewModel()
        await viewModel.load()
        repository.fail(.offline)
        await viewModel.loadOlder()
        #expect(viewModel.moreFailed)
        #expect(viewModel.rows.count == 1)
        repository.fail(nil)
        await viewModel.loadOlder()
        #expect(repository.loadMoreCalls == 1)
        await viewModel.loadOlder(retrying: true)
        #expect(!viewModel.moreFailed)
    }

    @Test func aFailedRefreshKeepsSavedRows() async {
        repository.fail(.offline, saved: [row("saved", at: 1)])
        let viewModel = viewModel()
        await viewModel.load()
        #expect(viewModel.rows.map(\.id) == ["saved"])
        #expect(viewModel.failure == .offline)
    }

    @Test func anAcceptedCategoryShowsInTheListAndInOpenSearchResults() async {
        let viewModel = viewModel()
        await viewModel.load()
        viewModel.query = "co"
        let search = Task { await viewModel.runSearch() }
        await waitForSearch("co")
        repository.answer("co", with: [row("new", at: 2), row("found", at: 0)])
        await search.value

        annotations.set(Annotation(category: "Rent"), for: "new")
        annotations.set(Annotation(category: "Health"), for: "found")
        await viewModel.annotateAgain()
        #expect(viewModel.rows.map(\.category) == ["Rent", "Health"])
        #expect(viewModel.transaction("found")?.category == "Health")
        viewModel.query = ""
        #expect(viewModel.rows.first?.category == "Rent")
    }

    /// Opened from a filtered list, the details must not turn into "not found" after accepting.
    @Test func detailsStayWhenTheNewCategoryIsFilteredOut() async {
        let viewModel = viewModel()
        await viewModel.load()
        viewModel.filter.categories = ["Dining"]
        annotations.set(Annotation(category: "Rent"), for: "new")
        await viewModel.annotateAgain()
        #expect(viewModel.rows.isEmpty)
        #expect(viewModel.transaction("new")?.category == "Rent")
        #expect(viewModel.transaction("nobody") == nil)
    }

    @Test func aLateAnswerToAnOlderQueryIsDropped() async {
        let viewModel = viewModel()
        viewModel.query = "co"
        let older = Task { await viewModel.runSearch() }
        await waitForSearch("co")
        viewModel.query = "coffee"
        older.cancel()
        let newer = Task { await viewModel.runSearch() }
        await waitForSearch("coffee")
        repository.answer("coffee", with: [row("right", at: 1)])
        await newer.value
        repository.answer("co", with: [row("stale", at: 1)])
        await older.value
        #expect(viewModel.rows.map(\.id) == ["right"])
        #expect(!viewModel.isSearching)
    }

    @Test func nothingIsSentWhileThePersonIsStillTyping() async {
        let settled = PassthroughSubject<String, Never>()
        let viewModel = viewModel { _ in settled.eraseToAnyPublisher() }
        viewModel.query = "c"
        #expect(viewModel.settledQuery == nil)
        #expect(viewModel.isSearching, "it must not say that nothing was found yet")
        await viewModel.runSearch()
        #expect(repository.searched.isEmpty)
        viewModel.query = "co"
        settled.send("c")
        #expect(viewModel.settledQuery == nil, "an older text settled")
        settled.send("co")
        #expect(viewModel.settledQuery == "co")
    }

    /// The real pause, with the real clock: three quick letters are one search.
    @Test(.timeLimit(.minutes(1))) func quickTypingSettlesOnceOnTheLastText() async throws {
        let viewModel = viewModel(settling: TransactionsViewModel.pause)
        var settled: [String] = []
        for text in ["c", "co", "cof"] {
            viewModel.query = text
            if let now = viewModel.settledQuery { settled.append(now) }
        }
        #expect(settled.isEmpty)
        while viewModel.settledQuery == nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(viewModel.settledQuery == "cof")
    }

    @Test func clearingTheTextEndsTheSearchAtOnce() async {
        let settled = PassthroughSubject<String, Never>()
        let viewModel = viewModel { _ in settled.eraseToAnyPublisher() }
        await viewModel.load()
        viewModel.query = "co"
        viewModel.query = " "
        #expect(viewModel.settledQuery?.isEmpty == true)
        #expect(!viewModel.isSearching)
        settled.send("co")
        #expect(viewModel.settledQuery?.isEmpty == true)
        #expect(viewModel.rows.map(\.id) == ["new"])
    }

    @Test func offlineSearchLooksInSavedRowsAndSaysSo() async {
        repository.fail(.offline, saved: [row("hit", at: 2, summary: "Coffee"), row("miss", at: 1, summary: "Rent")])
        let viewModel = viewModel()
        viewModel.query = "coff"
        await viewModel.runSearch()
        #expect(viewModel.rows.map(\.id) == ["hit"])
        #expect(viewModel.search?.savedOnly == true)
    }

    @Test func anExpiredSessionIsNotHiddenBySavedRows() async {
        repository.fail(.sessionExpired)
        let viewModel = viewModel()
        viewModel.query = "x"
        await viewModel.runSearch()
        #expect(viewModel.searchFailure == .sessionExpired)
    }

    @Test func aFilterLoadsTheHistoryAndAPlainListDoesNot() async {
        let viewModel = viewModel()
        await viewModel.load()
        await viewModel.completeHistory()
        #expect(repository.backfillCalls == 0)
        viewModel.filter.categories = ["Dining"]
        await viewModel.completeHistory()
        #expect(repository.backfillCalls == 1)
    }

    @Test func aFilterNarrowsTheRowsAndStopsScrollPaging() async {
        let viewModel = viewModel()
        await viewModel.load()
        viewModel.filter.categories = ["Rent"]
        await viewModel.loadOlder()
        #expect(viewModel.rows.isEmpty)
        #expect(repository.loadMoreCalls == 0)
    }

    @Test func aHistoryThatCannotBeLoadedIsReported() async {
        let viewModel = viewModel()
        await viewModel.load()
        repository.fail(.offline)
        viewModel.filter.sort = .oldest
        await viewModel.completeHistory()
        #expect(viewModel.historyFailed)
        #expect(!viewModel.isLoadingHistory)
    }

    @Test func clearingTheQueryReturnsToTheList() async {
        let viewModel = viewModel()
        await viewModel.load()
        viewModel.query = "  "
        await viewModel.runSearch()
        #expect(viewModel.search == nil)
        #expect(viewModel.rows.map(\.id) == ["new"])
    }

    /// Five letters typed 20 ms apart, with a real pause of one second, long enough for a slow machine. Runs a search whenever `settledQuery` changes,
    /// as the view does with `.task(id:)`, so only the last word reaches the repository.
    @Test func fastTypingSendsOneRequest() async throws {
        let viewModel = viewModel { typing in
            typing.debounce(for: .seconds(1), scheduler: DispatchQueue.main).eraseToAnyPublisher()
        }
        var running: Task<Void, Never>?
        for word in ["c", "co", "cof", "coff", "coffe"] {
            viewModel.query = word
            if viewModel.settledQuery != nil {
                running?.cancel()
                running = Task { await viewModel.runSearch() }
            }
            try await Task.sleep(for: .milliseconds(20))
        }
        while viewModel.settledQuery == nil { try await Task.sleep(for: .milliseconds(20)) }
        running = Task { await viewModel.runSearch() }
        await waitForSearch("coffe")
        repository.answer("coffe", with: [row("hit", at: 1, summary: "Coffee")])
        await running?.value
        #expect(repository.searched == ["coffe"])
        #expect(viewModel.rows.map(\.id) == ["hit"])
    }
}

extension TransactionsViewModelTests {
    @Test func homeShowsTheNewestWhateverTheListIsFilteredFor() async {
        let viewModel = viewModel()
        await viewModel.load()
        await viewModel.loadOlder()
        viewModel.filter = TransactionFilter(accountID: "another")
        viewModel.query = "nothing"
        #expect(viewModel.rows.isEmpty)
        #expect(viewModel.latest.map(\.id) == ["new", "old"])
    }
}
