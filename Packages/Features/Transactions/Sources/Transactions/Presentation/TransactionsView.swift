import Core
import DesignSystem
import SwiftUI

struct TransactionsView: View {
    @Bindable var viewModel: TransactionsViewModel
    let onSelect: (String) -> Void
    /// The pull to refresh, which also sends what is waiting.
    let onRefresh: () async -> Void
    @State private var isFiltering = false

    var body: some View {
        content
            .background(DSColor.background)
            .searchable(text: $viewModel.query, prompt: Text("transactions.search.prompt", bundle: .module))
            .toolbar {
                Button { isFiltering = true } label: {
                    Label {
                        // Not an accessibility value: a button in a toolbar loses it, and VoiceOver never says it.
                        Text(
                            viewModel.filter.isActive ? "transactions.filter.title.on" : "transactions.filter.title",
                            bundle: .module
                        )
                    } icon: {
                        Image(systemName: viewModel.filter.isActive
                            ? "line.3.horizontal.decrease.circle.fill"
                            : "line.3.horizontal.decrease.circle")
                    }
                }
            }
            .dsSheet(isPresented: $isFiltering) {
                FilterSheet(accounts: viewModel.accounts, filter: viewModel.filter) { viewModel.filter = $0 }
            }
            .task { await viewModel.load() }
            .task { await viewModel.watchConnectivity() }
            .task { await viewModel.watchSync() }
            .task(id: HistoryRequest(
                filter: viewModel.filter, hasMore: viewModel.feed?.hasMore == true, isOnline: viewModel.isOnline
            )) {
                await viewModel.completeHistory()
            }
            .task(id: viewModel.settledQuery) { await viewModel.runSearch() }
    }

    /// The baseline the UIKit list is measured against (ADR 011). Debug builds only.
    private static var usesSwiftUIList: Bool {
        #if DEBUG
            ProcessInfo.processInfo.arguments.contains("-swiftUIList")
        #else
            false
        #endif
    }

    @ViewBuilder private var content: some View {
        if !viewModel.rows.isEmpty {
            if Self.usesSwiftUIList {
                TransactionList(viewModel: viewModel, onSelect: onSelect, onRefresh: onRefresh)
            } else {
                CollectionTransactionList(viewModel: viewModel, onSelect: onSelect, onRefresh: onRefresh)
            }
        } else if viewModel.filter.isActive, viewModel.feed != nil, viewModel.trimmedQuery.isEmpty {
            noFilterMatches
        } else if viewModel.trimmedQuery.isEmpty {
            emptyFeed
        } else if viewModel.searchFailure != nil {
            ErrorStateView(
                title: Text("transactions.search.failed", bundle: .module),
                message: Text("transactions.error.message", bundle: .module),
                onRetry: { Task { await viewModel.runSearch() } }
            )
        } else if viewModel.isSearching {
            LoadingView(message: Text("transactions.search.loading", bundle: .module))
        } else {
            EmptyStateView(
                systemImage: "magnifyingglass",
                title: Text("transactions.search.none", bundle: .module),
                message: Text(
                    viewModel.search?.savedOnly == true
                        ? "transactions.notice.searchSaved"
                        : "transactions.search.noneMessage",
                    bundle: .module
                )
            )
        }
    }

    @ViewBuilder private var noFilterMatches: some View {
        if viewModel.isLoadingHistory {
            LoadingView(message: Text("transactions.history.loading", bundle: .module))
        } else {
            EmptyStateView(
                systemImage: "line.3.horizontal.decrease.circle",
                title: Text("transactions.filter.none", bundle: .module),
                message: Text(
                    viewModel.historyFailed ? "transactions.history.failed" : "transactions.filter.noneMessage",
                    bundle: .module
                ),
                action: DSAction(title: Text("transactions.filter.clear", bundle: .module)) {
                    viewModel.filter = TransactionFilter()
                }
            )
        }
    }

    @ViewBuilder private var emptyFeed: some View {
        if viewModel.failure != nil {
            ErrorStateView(
                title: Text("transactions.error.title", bundle: .module),
                message: Text("transactions.error.message", bundle: .module),
                onRetry: { Task { await viewModel.load() } }
            )
        } else if viewModel.feed != nil {
            EmptyStateView(
                systemImage: "list.bullet.rectangle",
                title: Text("transactions.empty.title", bundle: .module),
                message: Text("transactions.empty.message", bundle: .module)
            )
        } else {
            LoadingView(message: Text("transactions.loading", bundle: .module))
        }
    }
}

/// The history is checked again when the filter changes, when older rows appear on the server
/// and when the network comes back.
private struct HistoryRequest: Equatable {
    let filter: TransactionFilter
    let hasMore: Bool
    let isOnline: Bool
}
