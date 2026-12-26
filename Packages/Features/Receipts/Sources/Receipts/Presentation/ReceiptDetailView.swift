import Core
import DesignSystem
import SwiftUI

/// One kept receipt: the picture, what the person confirmed, its transaction, and deleting it.
struct ReceiptDetailView: View {
    let receipt: Receipt
    @Bindable var viewModel: ReceiptsViewModel
    @State private var image: CGImage?
    @State private var isMissing = false
    @State private var isZoomed = false
    @State private var asksToDelete = false
    /// Nil while they are looked for, or when they cannot be read.
    @State private var matches: [ReceiptMatch]?
    @State private var matchesAreUnknown = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            List {
                Section { picture.listRowInsets(EdgeInsets()) }
                details
                if receipt.transactionID == nil { choices }
                Section {
                    Button(role: .destructive) { asksToDelete = true } label: {
                        Text("receipts.delete", bundle: .module).foregroundStyle(DSColor.danger)
                    }
                    .accessibilityIdentifier("receipts.delete")
                }
            }
            .navigationTitle(receiptText("receipts.one", locale))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Text("receipts.close", bundle: .module) }
                        .accessibilityIdentifier("receipts.close")
                }
            }
            .alert(Text("receipts.delete.question", bundle: .module), isPresented: $asksToDelete) {
                Button(role: .destructive) { end("receipts.deleted") { await viewModel.delete(receipt.id) } } label: {
                    Text("receipts.delete", bundle: .module)
                }
                Button(role: .cancel) {} label: { Text("receipts.cancel", bundle: .module) }
            } message: {
                Text(
                    receipt.hasPicture ? "receipts.delete.message" : "receipts.delete.messageElsewhere", bundle: .module
                )
            }
            .alert(Text("receipts.changeFailed", bundle: .module), isPresented: $viewModel.showsChangeProblem) {}
        }
        .task {
            guard receipt.hasPicture else { return }
            image = await viewModel.image(receipt.id, pixels: ImagePreparer.fullSize)
            isMissing = image == nil
        }
        .task {
            guard receipt.transactionID == nil else { return }
            matches = await viewModel.matches(for: receipt)
            matchesAreUnknown = matches == nil
        }
        .dsCover(isPresented: $isZoomed) { if let image { ZoomView(image: image) } }
    }

    @ViewBuilder private var picture: some View {
        if let image {
            Button { isZoomed = true } label: {
                Image(decorative: image, scale: 1).resizable().scaledToFit()
                    .frame(maxWidth: .infinity).frame(height: 320)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("receipts.picture", bundle: .module))
            .accessibilityHint(Text("receipts.picture.hint", bundle: .module))
            .accessibilityIdentifier("receipts.picture")
        } else if isMissing || !receipt.hasPicture {
            Label {
                Text(receipt.hasPicture ? "receipts.picture.missing" : "receipts.picture.elsewhere", bundle: .module)
            } icon: {
                Image(systemName: receipt.hasPicture ? "photo.badge.exclamationmark" : "doc.text")
            }
            .foregroundStyle(DSColor.textSecondary)
            .padding(DSSpacing.md)
        } else {
            LoadingView().frame(height: 320)
        }
    }

    private var details: some View {
        Section {
            AdaptiveRow { Text("receipts.shop", bundle: .module) } value: { ShopName(receipt: receipt) }
            if let total = receipt.details.total {
                AdaptiveRow { Text("receipts.total", bundle: .module) } value: { AmountLabel(total) }
            }
            if let date = receipt.details.day?.date(in: .receipts) {
                AdaptiveRow { Text("receipts.date", bundle: .module) } value: {
                    Text(verbatim: date.receiptDay(locale))
                }
            }
        }
        .foregroundStyle(DSColor.textPrimary)
    }

    private var choices: some View {
        Section {
            ForEach(matches ?? []) { match in
                Button { end("receipts.saved") { await viewModel.link(receipt.id, to: match.id) } } label: {
                    MatchRow(transaction: match.transaction)
                }
                .accessibilityHint(Text("receipts.match.link", bundle: .module))
                .accessibilityIdentifier("receipts.match.\(match.id)")
            }
            if matches?.isEmpty == true { Text("receipts.match.nothing", bundle: .module) }
            if matchesAreUnknown { Text("receipts.match.unknown", bundle: .module) }
        } header: {
            Text("receipts.match.title", bundle: .module)
        } footer: {
            if matches?.isEmpty == false { Text("receipts.match.link", bundle: .module) }
        }
        .foregroundStyle(DSColor.textSecondary)
    }

    /// - Parameter key: What is said when it worked, because the sheet closes.
    private func end(_ key: String, _ work: @escaping () async -> Bool) {
        Task {
            guard await work() else { return }
            say(key, locale)
            dismiss()
        }
    }
}
