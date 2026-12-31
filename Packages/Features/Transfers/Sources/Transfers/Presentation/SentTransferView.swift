import Core
import DesignSystem
import SwiftUI

/// What a push about a transfer opens.
struct SentTransferView: View {
    @State private var viewModel: SentTransferViewModel
    @Environment(\.hidesAmounts) private var hidesAmounts
    @Environment(\.locale) private var locale

    init(viewModel: SentTransferViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DSColor.background)
            .navigationTitle(Text(verbatim: TransferStrings.string("transfers.sent.title", locale: locale)))
            .task { await viewModel.load() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            LoadingView()
        case let .shown(receipt):
            shown(receipt)
        case .missing:
            EmptyStateView(
                systemImage: "tray", title: Text("transfers.sent.missing.title", bundle: .module),
                message: Text("transfers.sent.missing.message", bundle: .module)
            )
        case .failed:
            ErrorStateView(
                title: Text("transfers.sent.failed.title", bundle: .module),
                message: Text("transfers.notice.statusUnavailable", bundle: .module),
                onRetry: { Task { await viewModel.load() } }
            )
        }
    }

    private func shown(_ receipt: TransferReceipt) -> some View {
        ScrollView {
            VStack(spacing: DSSpacing.md) {
                NoticeBanner(notice: viewModel.notice)
                TransferHeadline(receipt.status)
                TransferReceiptCard(receipt: receipt, hidesAmounts: hidesAmounts)
            }
            .padding(DSSpacing.md)
        }
        .refreshable { await viewModel.load() }
    }
}
