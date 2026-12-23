import DesignSystem
import SwiftUI

struct TransactionDetailView<Accessory: View>: View {
    let transaction: Transaction
    let accountName: String?
    /// Scrolls with the details, so that large text can never push its buttons off the screen.
    @ViewBuilder let accessory: Accessory
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    Text(verbatim: transaction.merchant).font(DSFont.title)
                    AmountLabel(transaction.amount)
                }
                .accessibilityElement(children: .combine)
            }
            Section {
                line("transactions.detail.date", Text(transaction.bookedAt.formatted(
                    Date.FormatStyle(date: .long, time: .shortened).locale(locale)
                )))
                line("transactions.detail.category", CategoryStyle(transaction.category).title)
                line("transactions.detail.description", Text(verbatim: transaction.summary))
                if let accountName {
                    line("transactions.detail.account", Text(verbatim: accountName))
                }
                line("transactions.detail.reference", Text(verbatim: transaction.id))
            }
            Section {
                accessory
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
        }
    }

    private func line(_ label: LocalizedStringKey, _ value: Text) -> some View {
        LabeledContent {
            value
        } label: {
            Text(label, bundle: .module)
        }
        .accessibilityElement(children: .combine)
    }
}
