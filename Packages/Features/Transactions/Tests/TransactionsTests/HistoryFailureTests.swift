import Core
import Foundation
import Synchronization
import Testing
@testable import Transactions

/// A server with more pages, where one of the reads or pages goes wrong.
private final class FaultyRepository: TransactionsRepository {
    private let snapshot: FeedSnapshot
    private let page: @Sendable (Int) async throws -> FeedReach
    private let pages = Mutex(0)

    init(_ snapshot: FeedSnapshot, page: @escaping @Sendable (Int) async throws -> FeedReach) {
        self.snapshot = snapshot
        self.page = page
    }

    func cached() async -> FeedSnapshot { snapshot }
    func refresh(accountIDs: [String]) async throws -> FeedSnapshot { snapshot }
    func loadMore() async throws -> FeedSnapshot { snapshot }
    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult { throw AppError.offline }
    func backfill() async throws -> FeedReach {
        try await page(pages.withLock { $0 += 1; return $0 })
    }
}

/// When something breaks on the way, the total must be called incomplete and never look finished.
struct HistoryFailureTests {
    private let start = Date(timeIntervalSince1970: 0)

    private func useCase(_ repository: FaultyRepository) -> HistorySinceUseCase {
        HistorySinceUseCase(repository: repository, accounts: { [FeedAccount(id: "a", name: "A")] })
    }

    @Test func aSavedListThatCannotBeReadIsNotACompleteTotalOfZero() async throws {
        let repository = FaultyRepository(.unreadable) { _ in FeedReach(hasMore: false, oldest: nil) }
        let history = try await useCase(repository).execute(start)
        #expect(history.rows.isEmpty)
        #expect(!history.isComplete)
    }

    @Test func aPageThatFailsHalfWayLeavesTheTotalIncomplete() async throws {
        let repository = FaultyRepository(FeedSnapshot(rows: [row("new", at: 9)], hasMore: true)) { page in
            guard page == 1 else { throw AppError.offline }
            return FeedReach(hasMore: true, oldest: Date(timeIntervalSince1970: 300))
        }
        let history = try await useCase(repository).execute(start)
        #expect(history.rows.map(\.id) == ["new"])
        #expect(!history.isComplete)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingWhileAPageLoadsStopsTheQuestion() async {
        let (started, signal) = AsyncStream.makeStream(of: Void.self)
        let repository = FaultyRepository(FeedSnapshot(rows: [row("new", at: 9)], hasMore: true)) { _ in
            signal.yield()
            try await Task.sleep(for: .seconds(600))
            return FeedReach(hasMore: true, oldest: nil)
        }
        let question = Task { try await useCase(repository).execute(start) }
        for await _ in started { break }
        question.cancel()
        await #expect(throws: CancellationError.self) { try await question.value }
    }
}
