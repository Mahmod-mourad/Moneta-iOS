import DesignSystem
import SwiftUI

/// Rows grouped by day. Asks for older rows as the end comes near.
struct TransactionList: View {
    let viewModel: TransactionsViewModel
    let onSelect: (String) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.calendar) private var calendar

    var body: some View {
        let rows = viewModel.rows
        // Paging starts a few rows before the end, so scrolling does not stop to wait.
        let trigger = rows.dropLast(10).last?.id ?? rows.last?.id
        List {
            TransactionNotices(viewModel: viewModel)
            if viewModel.filter.sort.isByAmount {
                // Ordered by size, days would repeat all over the list.
                ForEach(rows) { line($0, trigger: trigger) }
            } else {
                ForEach(DayGroup.grouping(rows, calendar: calendar)) { group in
                    Section {
                        ForEach(group.rows) { line($0, trigger: trigger) }
                    } header: {
                        Text(group.day.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(locale)))
                    }
                }
            }
            TransactionListFooter(viewModel: viewModel)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .refreshable { await viewModel.load() }
    }

    private func line(_ row: Transaction, trigger: String?) -> some View {
        Button { onSelect(row.id) } label: { TransactionRow(transaction: row) }
            .onAppear {
                if row.id == trigger { Task { await viewModel.loadOlder() } }
            }
    }
}
