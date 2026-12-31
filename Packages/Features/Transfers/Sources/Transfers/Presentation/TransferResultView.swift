import DesignSystem
import SwiftUI

/// Everything after Face ID: processing, done, declined, refused, cancelled, or not known yet.
struct TransferResultView: View {
    @Bindable var viewModel: TransferFlowViewModel

    var body: some View {
        ScrollView {
            VStack(spacing: DSSpacing.md) {
                NoticeBanner(notice: viewModel.notice)
                headline
                if let receipt { TransferReceiptCard(receipt: receipt) }
                if case let .outcomeUnknown(confirmed) = viewModel.state { UnansweredCard(review: confirmed.review) }
                actions
            }
            .padding(DSSpacing.md)
        }
        .task(id: viewModel.trackingRound) { await viewModel.trackPending() }
    }

    private var receipt: TransferReceipt? {
        switch viewModel.state {
        case let .pending(receipt), let .completed(receipt), let .failed(.declined(receipt)): receipt
        default: nil
        }
    }

    @ViewBuilder private var headline: some View {
        switch viewModel.state {
        case let .pending(receipt), let .completed(receipt), let .failed(.declined(receipt)):
            TransferHeadline(receipt.status)
        case let .failed(.rejected(reason, _)):
            VStack(spacing: DSSpacing.sm) {
                TransferHeadline("xmark.octagon.fill", "transfers.result.rejected", nil, DSColor.danger)
                TransferMessage(reason).text.multilineTextAlignment(.center)
            }
        case .cancelled:
            TransferHeadline("minus.circle", "transfers.result.cancelled", nil, DSColor.textSecondary)
        case .outcomeUnknown:
            TransferHeadline(
                "questionmark.circle", "transfers.result.unknown", "transfers.result.unknown.detail", DSColor.warning
            )
        default: EmptyView()
        }
    }

    @ViewBuilder private var actions: some View {
        switch viewModel.state {
        case .outcomeUnknown:
            Button { Task { await viewModel.checkStatus() } } label: { Text(
                "transfers.result.checkStatus",
                bundle: .module
            ) }
            .buttonStyle(.ds(.primary, isLoading: viewModel.isBusy))
            .disabled(viewModel.isBusy)
            .accessibilityIdentifier("transfer.checkStatus")
        case .failed(.rejected):
            Button { viewModel.dismissFailure() } label: { Text("transfers.result.backToEdit", bundle: .module) }
                .buttonStyle(.ds(.primary))
                .accessibilityIdentifier("transfer.backToEdit")
        default:
            Button { viewModel.startOver() } label: { Text("transfers.result.new", bundle: .module) }
                .buttonStyle(.ds(.secondary))
                .accessibilityIdentifier("transfer.new")
        }
    }
}

/// Which transfer the question is about. After a restart nobody remembers what they typed.
struct UnansweredCard: View {
    let review: TransferReview
    @Environment(\.locale) private var locale

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                ReceiptLine("transfers.review.theyGet", Text(review.transfer.amount.formatted(locale: locale)))
                ReceiptLine("transfers.review.youSend", Text(review.quote.debit.formatted(locale: locale)))
                ReceiptLine("transfers.review.to", Text(verbatim: review.transfer.recipientName))
            }
        }
    }
}

struct TransferReceiptCard: View {
    let receipt: TransferReceipt
    var hidesAmounts = false
    @Environment(\.locale) private var locale

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                if !hidesAmounts { amounts }
                ReceiptLine("transfers.review.to", Text(verbatim: receipt.recipientName))
                ReceiptLine("transfers.receipt.id", Text(verbatim: receipt.id).monospaced().speechSpellsOutCharacters())
                ReceiptLine("transfers.receipt.date", Text(receipt.createdAt.formatted(
                    Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
                )))
            }
        }
    }

    @ViewBuilder private var amounts: some View {
        ReceiptLine("transfers.review.theyGet", Text(receipt.amount.formatted(locale: locale)))
        ReceiptLine("transfers.review.fee", Text(receipt.fee.formatted(locale: locale)))
        ReceiptLine("transfers.review.youSend", Text(receipt.debit.formatted(locale: locale)))
    }
}

private struct ReceiptLine: View {
    let label: LocalizedStringKey
    let value: Text

    init(_ label: LocalizedStringKey, _ value: Text) {
        self.label = label
        self.value = value
    }

    var body: some View {
        AdaptiveRow { Text(label, bundle: .module) } value: { value.foregroundStyle(DSColor.textPrimary) }
    }
}
