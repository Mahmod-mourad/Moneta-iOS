import DesignSystem
import SwiftUI

/// The whole flow in one place: the form, the review, and what happened. The state decides which.
struct TransferFlowView: View {
    @Bindable var viewModel: TransferFlowViewModel

    var body: some View {
        content
            .background(DSColor.background)
            .animation(.default, value: viewModel.state.name)
            .task { await viewModel.loadAccounts() }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .draft:
            TransferFormView(viewModel: viewModel)
        case let .awaitingAuth(review):
            TransferReviewView(viewModel: viewModel, review: review)
        case .submitting:
            LoadingView(message: Text("transfers.sending", bundle: .module))
        case .outcomeUnknown, .pending, .completed, .failed, .cancelled:
            TransferResultView(viewModel: viewModel)
        }
    }
}

/// A notice above the current screen. Icon and words, never colour alone.
struct NoticeBanner: View {
    let notice: FlowNotice?

    var body: some View {
        if let notice {
            StatusBanner(systemImage: "exclamationmark.triangle", message: TransferMessage(notice).text)
        }
    }
}
