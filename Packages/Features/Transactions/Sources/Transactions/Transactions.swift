import Core
import DesignSystem
import Foundation
import MonetaNetworking
import Sync
import SwiftUI

/// An account as the app hands it to this feature.
public struct TransactionsAccount: Sendable {
    let id: String
    let name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// The public entry point of the Transactions feature. One instance serves one signed-in person.
@MainActor
public final class TransactionsModule {
    private let repository: CachedTransactionsRepository
    private let list: TransactionsViewModel
    private let saveCategory: SetCategoryUseCase
    private let sync: SyncEngine
    private let historySince: HistorySinceUseCase

    /// - Parameters:
    ///   - client: Sends requests with the person's session.
    ///   - storeURL: Where their transactions are cached. Nil keeps them in memory only.
    ///   - sync: Sends the person's notes, tags and categories. Its file is deleted with the engine, not here.
    ///   - accounts: The person's accounts, saved ones if the server cannot be reached.
    public init(
        client: APIClient,
        storeURL: URL?,
        connectivity: any ConnectivityMonitoring,
        sync: SyncEngine,
        accounts: @escaping @Sendable () async throws -> [TransactionsAccount]
    ) {
        let repository = CachedTransactionsRepository(client: client, storeURL: storeURL, sync: sync)
        let provider: AccountsProvider = {
            try await accounts().map { FeedAccount(id: $0.id, name: $0.name) }
        }
        self.repository = repository
        historySince = HistorySinceUseCase(repository: repository, accounts: provider)
        self.sync = sync
        saveCategory = SetCategoryUseCase(repository: repository.annotations)
        list = TransactionsViewModel(
            loadFeed: LoadTransactionsUseCase(repository: repository, accounts: provider),
            loadMore: LoadMoreTransactionsUseCase(repository: repository),
            searchRows: SearchTransactionsUseCase(repository: repository, accounts: provider),
            loadHistory: LoadHistoryUseCase(repository: repository),
            annotateRows: AnnotateRowsUseCase(repository: repository.annotations),
            syncStatuses: { await sync.statuses(of: AnnotationParticipant.name) },
            connectivity: connectivity
        )
    }

    /// The list with search. `onSelect` gets the id of the tapped transaction.
    public func makeList(onSelect: @escaping (String) -> Void) -> some View {
        TransactionsView(viewModel: list, onSelect: onSelect, onRefresh: { [list, sync] in
            async let sent: Void = sync.sync()
            await list.load()
            await sent
        })
    }

    /// The newest three with a way to the whole list, or nothing while there are none.
    public func makeLatest(onSelect: @escaping (String) -> Void, onAll: @escaping () -> Void) -> some View {
        LatestTransactions(viewModel: list, onSelect: onSelect, onAll: onAll)
    }

    /// The details of a transaction that is in the list or in the search results.
    ///
    /// `accessory` adds something under the details, such as a category suggestion.
    ///
    /// - Parameter noteToAdd: Opens the editor with this text under the note. Nothing is saved before the person says so.
    @ViewBuilder
    public func makeDetail(
        id: String, noteToAdd: String? = nil, onNoteOffered: @escaping () -> Void = {},
        @ViewBuilder accessory: (TransactionsHistoryRow) -> some View
    ) -> some View {
        if let row = list.transaction(id) {
            TransactionDetailView(
                transaction: row, accountName: list.accountName(row.accountID),
                syncStatus: list.syncStatus, endedSyncs: list.endedSyncs,
                noteToAdd: noteToAdd, onNoteOffered: onNoteOffered,
                viewModel: AnnotationViewModel(
                    transactionID: id,
                    edit: EditAnnotationUseCase(repository: repository.annotations),
                    problems: AnnotationProblemUseCase(repository: repository.annotations)
                )
            ) {
                accessory(TransactionsHistoryRow(row))
            }
            .task { [list] in await list.watchSync() }
        } else {
            EmptyStateView(
                systemImage: "questionmark.circle",
                title: Text("transactions.detail.gone", bundle: .module),
                message: Text("transactions.detail.goneMessage", bundle: .module)
            )
        }
    }

    /// The newest transaction, with the editor open and `note` in it, for a shortcut.
    ///
    /// - Parameters:
    ///   - note: Nil when it was offered before.
    ///   - onNoteOffered: Called when the person saved the note or closed the editor.
    public func makeNewestDetail(noteToAdd note: String?, onNoteOffered: @escaping () -> Void) -> some View {
        NewestTransactionView(viewModel: list) { [self] id in
            makeDetail(id: id, noteToAdd: note, onNoteOffered: onNoteOffered) { _ in EmptyView() }
        }
    }

    /// Loads the feed again, for after money moved.
    public func reload() async {
        await list.load()
    }

    /// Makes the list show one category since a date, instead of what the person searched or filtered before.
    public func show(category: String, since date: Date) {
        list.query = ""
        list.filter = TransactionFilter(from: date, categories: [category])
    }

    /// Makes the list show one account, instead of what the person searched or filtered before.
    public func show(accountID: String) {
        list.query = ""
        list.filter = TransactionFilter(accountID: accountID)
    }

    /// Makes the list show everything.
    public func showAll() {
        list.query = ""
        list.filter = TransactionFilter()
    }

    /// Every account's rows back to `date`, loading older pages when needed.
    /// Not on the main actor, because it goes through all of them.
    public nonisolated func history(since date: Date) async throws -> TransactionsHistory {
        TransactionsHistory(try await historySince.execute(date))
    }

    /// A category in `locale`'s language, for text outside a view. An unknown one keeps the server's word.
    public nonisolated static func categoryName(_ category: String, locale: Locale) -> String {
        CategoryStyle.name(category, locale: locale)
    }

    /// Saves the category the person accepted. It shows at once and is sent when there is a connection.
    public func setCategory(_ category: String, for transactionID: String) async throws {
        try await saveCategory.execute(category, for: transactionID)
        await list.annotateAgain()
    }

    /// Removes what this feature saved, before the person's folder is deleted.
    public func erase() async {
        await repository.erase()
    }
}
