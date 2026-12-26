import Foundation
import Synchronization
import Testing
@testable import Transactions

/// Counts how often the whole saved list is read. Reading it after every page makes a long history take a time
/// that grows with the square of its length.
private final class CountingRepository: TransactionsRepository {
    private let real: CachedTransactionsRepository
    private let reads = Mutex(0)
    private let pages = Mutex(0)

    init(_ bank: FakeBank) { real = CachedTransactionsRepository(client: bank.client, storeURL: nil) }

    var timesRead: Int { reads.withLock { $0 } }
    var pagesLoaded: Int { pages.withLock { $0 } }

    func cached() async -> FeedSnapshot {
        reads.withLock { $0 += 1 }
        return await real.cached()
    }

    func refresh(accountIDs: [String]) async throws -> FeedSnapshot { try await real.refresh(accountIDs: accountIDs) }
    func loadMore() async throws -> FeedSnapshot { try await real.loadMore() }
    func backfill() async throws -> FeedReach {
        pages.withLock { $0 += 1 }
        return try await real.backfill()
    }

    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult {
        try await real.search(text, accountIDs: accountIDs)
    }
}

struct HistoryReadsTests {
    private let bank = FakeBank(pageSize: 2)
    private let accounts: AccountsProvider = { [FeedAccount(id: "a", name: "A"), FeedAccount(id: "b", name: "B")] }

    private func date(_ minute: Int) -> Date { Date(timeIntervalSince1970: Double(minute) * 60) }

    @Test func aQuestionReadsTheSavedListOnceHoweverManyPagesItNeeds() async throws {
        bank.set(Array(1...100), for: "a")
        let repository = CountingRepository(bank)
        let history = try await HistorySinceUseCase(repository: repository, accounts: accounts).execute(date(0))
        #expect(history.rows.count == 100)
        #expect(history.isComplete)
        #expect(repository.pagesLoaded > 40)
        #expect(repository.timesRead == 1)
    }

    /// The account that reaches back the least decides, as in the list.
    @Test func itStopsAtTheFirstPageThatPassesTheDateInEveryAccount() async throws {
        bank.set(Array(1...100), for: "a")
        bank.set([99, 50, 10, 5], for: "b")
        let repository = CountingRepository(bank)
        let history = try await HistorySinceUseCase(repository: repository, accounts: accounts).execute(date(90))
        #expect(history.isComplete)
        #expect(history.rows.filter { $0.bookedAt >= date(90) }.count == 12)
        #expect(repository.pagesLoaded == 5)
    }

    @Test func theListIsReadLessAndLessOftenWhileALongHistoryLoads() async throws {
        bank.set(Array(1...400), for: "a")
        let repository = CountingRepository(bank)
        _ = try await repository.refresh(accountIDs: ["a"])
        var sizes: [Int] = []
        for try await next in LoadHistoryUseCase(repository: repository).execute() { sizes.append(next.rows.count) }
        #expect(sizes.last == 400)
        #expect(sizes == sizes.sorted())
        #expect(repository.pagesLoaded == 199)
        #expect(repository.timesRead == 7, "after 5, 10, 20, 40, 80 and 160 pages, and at the end")
    }
}
