import SwiftUI

/// The UIKit list. Notices and the footer are rows of the same scroll view, as in the SwiftUI one.
struct CollectionTransactionList: View {
    let viewModel: TransactionsViewModel
    let onSelect: (String) -> Void
    let onRefresh: () async -> Void
    @Environment(\.calendar) private var calendar

    var body: some View {
        TransactionCollectionView(
            content: CollectionContent(
                viewModel.rows,
                groupedByDay: !viewModel.filter.sort.isByAmount,
                notices: viewModel.notices,
                footer: viewModel.footer,
                calendar: calendar
            ),
            onSelect: onSelect,
            onNearEnd: { Task { await viewModel.loadOlder() } },
            onRetry: { Task { await viewModel.loadOlder(retrying: true) } },
            onRefresh: onRefresh
        )
        .ignoresSafeArea(.container)
    }
}
