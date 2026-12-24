import Core
import Foundation
import Testing
@testable import Transactions

private struct Offline: ConnectivityMonitoring {
    let values: [Bool]
    func updates() -> AsyncStream<Bool> {
        AsyncStream { continuation in
            values.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }
}

@MainActor
struct TransactionNoticesTests {
    private func viewModel(network: [Bool] = []) -> TransactionsViewModel {
        let repository = IdleRepository()
        let accounts: AccountsProvider = { [] }
        return TransactionsViewModel(
            loadFeed: LoadTransactionsUseCase(repository: repository, accounts: accounts),
            loadMore: LoadMoreTransactionsUseCase(repository: repository),
            searchRows: SearchTransactionsUseCase(repository: repository, accounts: accounts),
            loadHistory: LoadHistoryUseCase(repository: repository),
            connectivity: Offline(values: network)
        )
    }

    @Test func nothingToSayWhenAllIsWell() {
        #expect(viewModel().notices.isEmpty)
        #expect(viewModel().footer == nil)
    }

    @Test func offlineIsTheFirstNotice() async {
        let viewModel = viewModel(network: [false])
        await viewModel.watchConnectivity()
        #expect(viewModel.notices == [.offline])
    }

    @Test func aFailedRefreshWhileOnlineSaysSavedData() async {
        let viewModel = viewModel()
        await viewModel.load()
        #expect(viewModel.notices == [.savedData])
    }

    @Test func offlineWithAFailedRefreshSaysItOnce() async {
        let viewModel = viewModel(network: [false])
        await viewModel.load()
        await viewModel.watchConnectivity()
        #expect(viewModel.notices == [.offline])
    }
}

/// Fails every server call, as when the bank cannot be reached.
private struct IdleRepository: TransactionsRepository {
    func cached() async -> FeedSnapshot { FeedSnapshot(rows: [], hasMore: false) }
    func refresh(accountIDs: [String]) async throws -> FeedSnapshot { throw AppError.offline }
    func loadMore() async throws -> FeedSnapshot { throw AppError.offline }
    func backfill() async throws -> FeedReach { throw AppError.offline }
    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult { throw AppError.offline }
}

struct CategoryNameTests {
    @Test func followsTheLanguageAndKeepsAnUnknownOne() {
        #expect(CategoryStyle.name("Groceries", locale: Locale(identifier: "de")) == "Lebensmittel")
        #expect(CategoryStyle.name("Groceries", locale: Locale(identifier: "ar")) != "Groceries")
        #expect(CategoryStyle.name("Pets", locale: Locale(identifier: "de")) == "Pets")
    }
}
