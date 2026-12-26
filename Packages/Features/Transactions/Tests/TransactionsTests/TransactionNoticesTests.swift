import Core
import Foundation
import Sync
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
    private func viewModel(network: [Bool] = [], statuses: [SyncStatus] = []) -> TransactionsViewModel {
        let repository = IdleRepository()
        let accounts: AccountsProvider = { [] }
        return TransactionsViewModel(
            loadFeed: LoadTransactionsUseCase(repository: repository, accounts: accounts),
            loadMore: LoadMoreTransactionsUseCase(repository: repository),
            searchRows: SearchTransactionsUseCase(repository: repository, accounts: accounts),
            loadHistory: LoadHistoryUseCase(repository: repository),
            annotateRows: AnnotateRowsUseCase(repository: FakeAnnotations()),
            syncStatuses: { [statuses] in
                AsyncStream { continuation in
                    statuses.forEach { continuation.yield($0) }
                    continuation.finish()
                }
            },
            connectivity: Offline(values: network)
        )
    }

    @Test func unsentEditsAndDecisionsAreSaid() async {
        let viewModel = viewModel(statuses: [SyncStatus(phase: .waiting(.offline), pending: 2, needsAttention: 1)])
        await viewModel.watchSync()
        #expect(viewModel.notices == [.needsAttention(1, first: nil), .unsent(2, isSending: false)])
    }

    @Test func aFailedReadIsSaidWhenNothingIsUnsent() async {
        let viewModel = viewModel(statuses: [SyncStatus(phase: .waiting(.serverUnavailable))])
        await viewModel.watchSync()
        #expect(viewModel.notices == [.notesNotUpdated])
    }

    @Test func aNoticeAboutOneTransactionOpensIt() {
        let notices: [TransactionNotice] = [.offline, .needsAttention(1, first: "x")]
        let content = CollectionContent([], groupedByDay: false, notices: notices, footer: nil, calendar: .current)
        #expect(content.sections.flatMap(\.ids).map(content.transactionToOpen) == [nil, "x"])
    }

    /// The status is the same before and after, so a screen that only compares it would keep showing an old conflict.
    @Test(arguments: [SyncStatus.Phase.idle, .waiting(.offline)])
    func everyRunThatEndsIsNoticed(phase: SyncStatus.Phase) async {
        let around = SyncStatus(phase: phase, needsAttention: 1)
        let running = SyncStatus(phase: .syncing, needsAttention: 1)
        let viewModel = viewModel(statuses: [around, running, around, running, around])
        await viewModel.watchSync()
        #expect(viewModel.syncStatus == around)
        #expect(viewModel.endedSyncs == 2)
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
