import DesignSystem
import SwiftUI

/// The whole flow in one place: the form, the review, and what happened. The state decides which.
struct TransferFlowView: View {
    @Bindable var viewModel: TransferFlowViewModel
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        content
            // Also behind the keyboard, or there is a white gap under the content when it goes away.
            .background { DSColor.background.ignoresSafeArea() }
            .animation(reducesMotion ? nil : .default, value: viewModel.state.name)
            // VoiceOver must hear that the screen changed, and what a new notice says.
            .onChange(of: viewModel.state.name) { AccessibilityNotification.ScreenChanged().post() }
            .onChange(of: viewModel.notice) { _, notice in
                guard let notice else { return }
                let text = TransferStrings.string(TransferMessage(notice).key, locale: locale)
                AccessibilityNotification.Announcement(text).post()
            }
            .task {
                await viewModel.restore()
                await viewModel.loadAccounts()
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .draft:
            TransferFormView(viewModel: viewModel)
        case let .awaitingAuth(review):
            // Nobody may approve an amount that they cannot see, so this shows it even while balances are hidden.
            TransferReviewView(viewModel: viewModel, review: review).environment(\.hidesAmounts, false)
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
