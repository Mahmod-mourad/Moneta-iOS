import DesignSystem
import SwiftUI

/// The UIKit list with the same notices and footer as the SwiftUI one.
struct CollectionTransactionList: View {
    let viewModel: TransactionsViewModel
    let onSelect: (String) -> Void
    @Environment(\.calendar) private var calendar

    var body: some View {
        TransactionCollectionView(
            content: CollectionContent(
                viewModel.rows, groupedByDay: !viewModel.filter.sort.isByAmount, calendar: calendar
            ),
            onSelect: onSelect,
            onNearEnd: { Task { await viewModel.loadOlder() } },
            onRefresh: { await viewModel.load() }
        )
        .ignoresSafeArea(.container)
        .safeAreaInset(edge: .top) {
            VStack(spacing: 0) { TransactionNotices(viewModel: viewModel) }
                .padding(.horizontal)
                .frame(maxWidth: .infinity)
                .background(DSColor.background)
        }
        .safeAreaInset(edge: .bottom) {
            TransactionListFooter(viewModel: viewModel)
                .padding(.horizontal)
                .frame(maxWidth: .infinity)
                .background(DSColor.background)
        }
    }
}
