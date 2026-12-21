import Core
import DesignSystem
import SwiftUI

struct TransactionsView: View {
    @Bindable var viewModel: TransactionsViewModel
    let onSelect: (String) -> Void

    var body: some View {
        content
            .background(DSColor.background)
            .searchable(text: $viewModel.query, prompt: Text("transactions.search.prompt", bundle: .module))
            .task { await viewModel.load() }
            .task(id: viewModel.trimmedQuery) { await viewModel.runSearch() }
    }

    @ViewBuilder private var content: some View {
        if !viewModel.rows.isEmpty {
            TransactionList(viewModel: viewModel, onSelect: onSelect)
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
