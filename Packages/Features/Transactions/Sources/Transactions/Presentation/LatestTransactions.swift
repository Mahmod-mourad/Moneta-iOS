import DesignSystem
import SwiftUI

/// The newest few transactions, for Home. What the person searched or filtered in the list does not change them.
struct LatestTransactions: View {
    let viewModel: TransactionsViewModel
    let onSelect: (String) -> Void
    let onAll: () -> Void

    var body: some View {
        let rows = viewModel.latest
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            if !rows.isEmpty {
                AdaptiveHeader(title: Text("transactions.latest", bundle: .module)) {
                    Button(action: onAll) { Text("transactions.latest.all", bundle: .module) }
                        .frame(minHeight: DSTarget.minimum)
                        .accessibilityIdentifier("transactions.latest.all")
                }
                DSCard(ofRows: true) {
                    VStack(spacing: 0) {
                        ForEach(rows) { row in
                            Button { onSelect(row.id) } label: {
                                TransactionRow(transaction: row)
                                    .padding(.vertical, DSSpacing.sm)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("transactions.latest.row")
                            if row.id != rows.last?.id { Divider() }
                        }
                    }
                }
            }
        }
        .task { if viewModel.feed == nil { await viewModel.load() } }
    }
}
