import DesignSystem
import SwiftUI

/// Loads the feed and shows one screen for the newest row.
struct NewestTransactionView<Detail: View>: View {
    let viewModel: TransactionsViewModel
    @ViewBuilder let detail: (String) -> Detail
    /// Stays the same when a newer transaction arrives while the person writes.
    @State private var newest: String?
    @State private var hasLooked = false

    var body: some View {
        content
            // Another load may have taken over from the one below, and brings the rows later.
            .onChange(of: viewModel.feed?.rows.first?.id) { _, id in if hasLooked, newest == nil { newest = id } }
    }

    @ViewBuilder private var content: some View {
        if let newest {
            detail(newest)
        } else if viewModel.failure != nil, hasLooked {
            ErrorStateView(
                title: Text("transactions.error.title", bundle: .module),
                message: Text("transactions.error.message", bundle: .module),
                onRetry: { Task { await find() } }
            )
        } else if let feed = viewModel.feed, feed.rows.isEmpty, hasLooked {
            EmptyStateView(
                systemImage: "tray", title: Text("transactions.empty.title", bundle: .module),
                message: Text("transactions.empty.message", bundle: .module)
            )
        } else {
            LoadingView().task { await find() }
        }
    }

    private func find() async {
        await viewModel.load()
        newest = viewModel.feed?.rows.first?.id
        hasLooked = true
    }
}
