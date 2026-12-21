import DesignSystem
import SwiftUI

struct TransactionNotices: View {
    let viewModel: TransactionsViewModel

    var body: some View {
        if viewModel.trimmedQuery.isEmpty {
            if viewModel.failure != nil {
                StatusBanner(
                    systemImage: "exclamationmark.icloud",
                    message: Text("transactions.notice.saved", bundle: .module)
                )
            }
        } else if viewModel.search?.savedOnly == true {
            StatusBanner(
                systemImage: "wifi.slash",
                message: Text("transactions.notice.searchSaved", bundle: .module)
            )
        }
    }
}

/// The spinner or the retry button under the last row.
struct TransactionListFooter: View {
    let viewModel: TransactionsViewModel

    var body: some View {
        if viewModel.isLoadingMore {
            ProgressView().frame(maxWidth: .infinity)
        } else if viewModel.moreFailed, viewModel.trimmedQuery.isEmpty {
            Button { Task { await viewModel.loadOlder() } } label: {
                Text("transactions.more.retry", bundle: .module)
            }
            .buttonStyle(.ds(.secondary))
        }
    }
}
