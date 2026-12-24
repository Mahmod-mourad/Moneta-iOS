import Core
import DesignSystem
import SwiftUI

/// All receipts. Those without a transaction are first, because there is something left to do.
struct ReceiptsView: View {
    @Bindable var viewModel: ReceiptsViewModel
    let flow: AddReceiptFlow
    let hint: CategoryHint
    @State private var adding: AddReceiptViewModel?
    @State private var opened: Receipt?
    @Environment(\.locale) private var locale

    var body: some View {
        content
            .navigationTitle(receiptText("receipts.title", locale))
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = flow.start(for: nil, locale: locale) } label: {
                        Label { Text("receipts.add", bundle: .module) } icon: { Image(systemName: "plus") }
                    }
                    .accessibilityIdentifier("receipts.add")
                }
            }
            .task {
                await viewModel.load()
                await viewModel.follow()
            }
            .addsReceipt($adding, viewModel: viewModel, hint: hint)
            .showsReceipt($opened, viewModel: viewModel)
    }

    @ViewBuilder private var content: some View {
        if viewModel.hasFailed {
            ErrorStateView(
                title: Text("receipts.error.title", bundle: .module),
                message: Text("receipts.error.message", bundle: .module),
                onRetry: { Task { await viewModel.load() } }
            )
        } else if let receipts = viewModel.receipts {
            if receipts.isEmpty {
                EmptyStateView(
                    systemImage: "doc.text.viewfinder", title: Text("receipts.empty.title", bundle: .module),
                    message: Text("receipts.empty.message", bundle: .module),
                    action: DSAction(title: Text("receipts.add", bundle: .module)) {
                        adding = flow.start(for: nil, locale: locale)
                    }
                )
            } else {
                List {
                    section("receipts.waiting", viewModel.waiting)
                    section("receipts.linked", viewModel.linked)
                }
            }
        } else {
            LoadingView()
        }
    }

    @ViewBuilder private func section(_ title: LocalizedStringKey, _ receipts: [Receipt]) -> some View {
        if !receipts.isEmpty {
            Section {
                ForEach(receipts) { receipt in
                    Button { opened = receipt } label: { ReceiptRowView(receipt: receipt, viewModel: viewModel) }
                        .accessibilityIdentifier("receipts.row")
                }
            } header: {
                Text(title, bundle: .module).foregroundStyle(DSColor.textSecondary)
            }
        }
    }
}

private struct ReceiptRowView: View {
    let receipt: Receipt
    let viewModel: ReceiptsViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: DSSpacing.md) {
            Thumbnail(receipt: receipt, viewModel: viewModel).frame(width: 48, height: 64)
            AdaptiveRow {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    ShopName(receipt: receipt).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                    Text(verbatim: receipt.shownDay(locale))
                        .font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
                }
            } value: {
                if let total = receipt.details.total { AmountLabel(total) }
            }
        }
    }
}

struct ShopName: View {
    let receipt: Receipt

    var body: some View {
        if receipt.details.merchant.isEmpty {
            Text("receipts.noShop", bundle: .module)
        } else {
            Text(verbatim: receipt.details.merchant)
        }
    }
}

/// Decoded at the size it is shown, and gone from memory with its row.
struct Thumbnail: View {
    let receipt: Receipt
    let viewModel: ReceiptsViewModel
    @State private var image: CGImage?
    @State private var isMissing = false

    var body: some View {
        RoundedRectangle(cornerRadius: DSRadius.sm)
            .fill(DSColor.surface)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                } else if isMissing {
                    Image(systemName: receipt.hasPicture ? "photo.badge.exclamationmark" : "doc.text")
                        .foregroundStyle(DSColor.textSecondary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: DSRadius.sm))
            .overlay(RoundedRectangle(cornerRadius: DSRadius.sm).stroke(DSColor.border))
            .accessibilityHidden(true)
            .task(id: receipt.id) {
                image = receipt.hasPicture ? await viewModel.image(receipt.id, pixels: 300) : nil
                isMissing = image == nil
            }
    }
}

extension View {
    func addsReceipt(
        _ adding: Binding<AddReceiptViewModel?>, viewModel: ReceiptsViewModel, hint: CategoryHint?
    ) -> some View {
        dsSheet(isPresented: Binding(
            get: { adding.wrappedValue != nil }, set: { if !$0 { adding.wrappedValue = nil } }
        )) {
            if let model = adding.wrappedValue {
                AddReceiptView(viewModel: model, hint: hint) { Task { await viewModel.load() } }
            }
        }
    }

    func showsReceipt(_ opened: Binding<Receipt?>, viewModel: ReceiptsViewModel) -> some View {
        dsSheet(isPresented: Binding(
            get: { opened.wrappedValue != nil }, set: { if !$0 { opened.wrappedValue = nil } }
        )) {
            if let receipt = opened.wrappedValue { ReceiptDetailView(receipt: receipt, viewModel: viewModel) }
        }
    }
}
