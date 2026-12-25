import DesignSystem
import SwiftUI

/// Edits a copy of the filter and hands it back on Apply.
struct FilterSheet: View {
    let accounts: [FeedAccount]
    let onApply: (TransactionFilter) -> Void
    @State private var draft: TransactionFilter
    @State private var minimum = ""
    @State private var maximum = ""
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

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
            // The system's blue is under 4.5:1 on white.
            .tint(DSColor.accent)
            .navigationTitle(Text("transactions.filter.title", bundle: .module))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        draft = TransactionFilter()
                        (minimum, maximum) = ("", "")
                    } label: {
                        Text("transactions.filter.clear", bundle: .module)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        onApply(chosen)
                        dismiss()
                    } label: {
                        Text("transactions.filter.apply", bundle: .module)
                    }
                    .disabled(hasUnreadableLimit)
                }
            }
        }
        .onAppear { (minimum, maximum) = (text(of: draft.minimum), text(of: draft.maximum)) }
    }

    private var chosen: TransactionFilter {
        var filter = draft
        (filter.minimum, filter.maximum) = (TypedLimit(minimum).value, TypedLimit(maximum).value)
        return filter.normalized
    }

    /// Without an account the two fields are not on the screen, and their text does not count.
    private var hasUnreadableLimit: Bool {
        draft.accountID != nil && [minimum, maximum].contains { TypedLimit($0) == .unreadable }
    }

    private func text(of limit: Decimal?) -> String {
        limit?.formatted(.number.locale(locale).grouping(.never)) ?? ""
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
                Text("transactions.filter.amountNeedsAccount", bundle: .module).foregroundStyle(DSColor.textSecondary)
            }
        }
    }

    private var amounts: some View {
        Section {
            AmountField(label: "transactions.filter.minimum", text: $minimum)
            AmountField(label: "transactions.filter.maximum", text: $maximum)
        } header: {
            Text("transactions.filter.amount", bundle: .module).foregroundStyle(DSColor.textSecondary)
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
