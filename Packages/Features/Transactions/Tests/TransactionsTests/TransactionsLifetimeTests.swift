import Core
import Foundation
import Synchronization
import Testing
@testable import Transactions

private final class Flag: Sendable {
    private let state = Mutex(false)
    var isSet: Bool { state.withLock { $0 } }
    func set() { state.withLock { $0 = true } }
}

/// A connectivity feed that never ends by itself, like the real one. It records when the consumer
/// lets go of it, which is when the real `NWPathMonitor` would be cancelled.
private struct EndlessConnectivity: ConnectivityMonitoring {
    let started = Flag()
    let terminated = Flag()

    func updates() -> AsyncStream<Bool> {
        AsyncStream { [started, terminated] continuation in
            started.set()
            continuation.onTermination = { _ in terminated.set() }
        }
    }
}

private struct EmptyRepository: TransactionsRepository {
    func cached() async -> FeedSnapshot { FeedSnapshot(rows: [], hasMore: false) }
    func refresh(accountIDs: [String]) async throws -> FeedSnapshot { throw AppError.offline }
    func loadMore() async throws -> FeedSnapshot { throw AppError.offline }
    func backfill() async throws -> FeedReach { FeedReach(hasMore: false, oldest: nil) }
    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult { throw AppError.offline }
}

/// The list listens to the network while it is on screen. These tests make sure that cancelling
/// its task stops the listening and does not keep the view model alive.
@MainActor
struct TransactionsLifetimeTests {
    @Test(.timeLimit(.minutes(1)))
    func cancellingTheWatcherStopsListeningAndReleasesTheViewModel() async {
        let connectivity = EndlessConnectivity()
        let repository = EmptyRepository()
        weak var released: TransactionsViewModel?
        var watcher: Task<Void, Never>?
        do {
            let accounts: AccountsProvider = { [FeedAccount(id: "a", name: "Main")] }
            let viewModel = TransactionsViewModel(
                loadFeed: LoadTransactionsUseCase(repository: repository, accounts: accounts),
                loadMore: LoadMoreTransactionsUseCase(repository: repository),
                searchRows: SearchTransactionsUseCase(repository: repository, accounts: accounts),
                loadHistory: LoadHistoryUseCase(repository: repository),
                annotateRows: AnnotateRowsUseCase(repository: FakeAnnotations()),
                syncStatuses: { AsyncStream { $0.finish() } },
                connectivity: connectivity,
                settling: { $0 }
            )
            released = viewModel
            watcher = Task { await viewModel.watchConnectivity() }
            for _ in 0 ..< 1000 where !connectivity.started.isSet { await Task.yield() }
            #expect(connectivity.started.isSet, "the watcher never started listening")
            watcher?.cancel()
            await watcher?.value
        }
        watcher = nil
        #expect(connectivity.terminated.isSet, "the connectivity feed was left running")
        #expect(released == nil, "something still holds the view model")
    }
}
