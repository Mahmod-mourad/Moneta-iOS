import DesignSystem
import SwiftUI

/// The receipts of one transaction, under its details.
struct ReceiptSection: View {
    let viewModel: ReceiptsViewModel
    let flow: AddReceiptFlow
    let transaction: ReceiptTransaction
    @State private var adding: AddReceiptViewModel?
    @State private var opened: Receipt?
    @Environment(\.locale) private var locale

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text("receipts.title", bundle: .module)
                    .font(DSFont.headline)
                    .foregroundStyle(DSColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if viewModel.hasFailed {
                    Text("receipts.error.title", bundle: .module)
                        .font(DSFont.body).foregroundStyle(DSColor.textSecondary)
                } else if !receipts.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: DSSpacing.md) { ForEach(receipts) { thumbnail($0) } }
                    }
                }
                Button { adding = flow.start(for: transaction, locale: locale) } label: {
                    Label { Text("receipts.add", bundle: .module) } icon: { Image(systemName: "plus") }
                }
                .buttonStyle(.ds(.secondary))
                .accessibilityIdentifier("receipts.add")
            }
        }
        .task { await viewModel.load() }
        // The suggestion card for the category is on this screen already.
        .addsReceipt($adding, viewModel: viewModel, hint: nil)
        .showsReceipt($opened, viewModel: viewModel)
    }

    private var receipts: [Receipt] { viewModel.receipts(of: transaction.id) }

    private func thumbnail(_ receipt: Receipt) -> some View {
        Button { opened = receipt } label: {
            Thumbnail(receipt: receipt, viewModel: viewModel).frame(width: 84, height: 112)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label(receipt))
        .accessibilityIdentifier("receipts.thumbnail")
    }

    private func label(_ receipt: Receipt) -> Text {
        let day = (receipt.details.date ?? receipt.addedAt).receiptDay(locale)
        let shop = receipt.details.merchant.isEmpty ? receiptText("receipts.noShop", locale) : receipt.details.merchant
        return Text(verbatim: "\(receiptText("receipts.picture", locale)), \(shop), \(day)")
    }
}
