import SwiftUI

/// Edits a copy of the filter and hands it back on Apply.
struct FilterSheet: View {
    let accounts: [FeedAccount]
    let onApply: (TransactionFilter) -> Void
    @State private var draft: TransactionFilter
    @Environment(\.dismiss) private var dismiss

    init(accounts: [FeedAccount], filter: TransactionFilter, onApply: @escaping (TransactionFilter) -> Void) {
        self.accounts = accounts
        self.onApply = onApply
        _draft = State(initialValue: filter)
    }

    var body: some View {
        NavigationStack {
            Form {
                accountAndSort
                DateRangeSection(from: $draft.from, through: $draft.through)
                if draft.accountID != nil { amounts }
                CategorySection(selection: $draft.categories)
            }
            .navigationTitle(Text("transactions.filter.title", bundle: .module))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { draft = TransactionFilter() } label: {
                        Text("transactions.filter.clear", bundle: .module)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onApply(draft.normalized)
                        dismiss()
                    } label: {
                        Text("transactions.filter.apply", bundle: .module)
                    }
                }
            }
        }
    }

    private var accountAndSort: some View {
        Section {
            Picker(selection: $draft.accountID) {
                Text("transactions.filter.allAccounts", bundle: .module).tag(String?.none)
                ForEach(accounts) { Text(verbatim: $0.name).tag(String?.some($0.id)) }
            } label: {
                Text("transactions.detail.account", bundle: .module)
            }
            Picker(selection: $draft.sort) {
                ForEach(TransactionSort.allCases.filter { draft.accountID != nil || !$0.isByAmount }, id: \.self) {
                    Text($0.title, bundle: .module).tag($0)
                }
            } label: {
                Text("transactions.sort.title", bundle: .module)
            }
        } footer: {
            if draft.accountID == nil {
                Text("transactions.filter.amountNeedsAccount", bundle: .module)
            }
        }
    }

    private var amounts: some View {
        Section {
            amountField("transactions.filter.minimum", value: $draft.minimum)
            amountField("transactions.filter.maximum", value: $draft.maximum)
        } header: {
            Text("transactions.filter.amount", bundle: .module)
        }
    }

    private func amountField(_ label: LocalizedStringKey, value: Binding<Decimal?>) -> some View {
        LabeledContent {
            TextField(value: value, format: .number) { Text(label, bundle: .module) }
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        } label: {
            Text(label, bundle: .module)
        }
    }
}

private extension TransactionSort {
    var title: LocalizedStringKey {
        switch self {
        case .newest: "transactions.sort.newest"
        case .oldest: "transactions.sort.oldest"
        case .largest: "transactions.sort.largest"
        case .smallest: "transactions.sort.smallest"
        }
    }
}
