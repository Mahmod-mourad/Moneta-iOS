import DesignSystem
import SwiftUI

struct TransactionNotices: View {
    let viewModel: TransactionsViewModel

    var body: some View {
        if !viewModel.isOnline {
            StatusBanner(systemImage: "wifi.slash", message: Text("transactions.notice.offline", bundle: .module))
        }
        history
        if viewModel.trimmedQuery.isEmpty {
            if viewModel.failure != nil, viewModel.isOnline {
                StatusBanner(
                    systemImage: "exclamationmark.icloud",
                    message: Text("transactions.notice.saved", bundle: .module)
                )
            }
        } else if viewModel.search?.truncated == true {
            StatusBanner(
                systemImage: "ellipsis.circle",
                message: Text("transactions.notice.searchNewest", bundle: .module)
            )
        } else if viewModel.search?.savedOnly == true {
            StatusBanner(
                systemImage: "wifi.slash",
                message: Text("transactions.notice.searchSaved", bundle: .module)
            )
        }
    }

    /// How far back a filtered list reaches while older rows are missing.
    @ViewBuilder private var history: some View {
        if viewModel.filter.isActive, let since = viewModel.coveredSince {
            if viewModel.isLoadingHistory {
                StatusBanner(
                    systemImage: "clock.arrow.circlepath",
                    message: Text(
                        "transactions.history.through \(since, format: .dateTime.month().year())", bundle: .module
                    )
                )
            } else if viewModel.historyFailed {
                StatusBanner(
                    systemImage: "exclamationmark.triangle",
                    message: Text(
                        "transactions.history.covers \(since, format: .dateTime.day().month().year())",
                        bundle: .module
                    )
                )
            }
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
            Button { Task { await viewModel.loadOlder(retrying: true) } } label: {
                Text("transactions.more.retry", bundle: .module)
            }
            .buttonStyle(.ds(.secondary))
        }
    }
}
