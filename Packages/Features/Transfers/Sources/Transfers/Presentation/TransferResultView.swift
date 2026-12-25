import DesignSystem
import SwiftUI

/// Everything after Face ID: processing, done, declined, refused, cancelled, or not known yet.
private typealias Key = LocalizedStringKey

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
        case .pending: banner(
                "clock",
                "transfers.result.pending",
                "transfers.result.pending.detail",
                DSColor.textPrimary
            )
        case .completed: banner("checkmark.circle.fill", "transfers.result.completed", nil, DSColor.success)
        case .failed(.declined): banner(
                "xmark.octagon.fill",
                "transfers.result.declined",
                "transfers.result.declined.detail",
                DSColor.danger
            )
        case let .failed(.rejected(reason, _)):
            VStack(spacing: DSSpacing.sm) {
                banner("xmark.octagon.fill", "transfers.result.rejected", nil, DSColor.danger)
                TransferMessage(reason).text.multilineTextAlignment(.center)
            }
        case .cancelled: banner("minus.circle", "transfers.result.cancelled", nil, DSColor.textSecondary)
        case .outcomeUnknown: banner(
                "questionmark.circle",
                "transfers.result.unknown",
                "transfers.result.unknown.detail",
                DSColor.warning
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

    private func banner(_ icon: String, _ title: Key, _ detail: Key?, _ color: Color) -> some View {
        VStack(spacing: DSSpacing.sm) {
            Image(systemName: icon).font(.largeTitle).foregroundStyle(color).accessibilityHidden(true)
            Text(title, bundle: .module).font(DSFont.title).multilineTextAlignment(.center)
            if let detail {
                Text(detail, bundle: .module)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transfer.result")
        .accessibilityAddTraits(.isHeader)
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
    @Environment(\.locale) private var locale

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                ReceiptLine("transfers.review.theyGet", Text(receipt.amount.formatted(locale: locale)))
                ReceiptLine("transfers.review.fee", Text(receipt.fee.formatted(locale: locale)))
                ReceiptLine("transfers.review.youSend", Text(receipt.debit.formatted(locale: locale)))
                ReceiptLine("transfers.review.to", Text(verbatim: receipt.recipientName))
                ReceiptLine("transfers.receipt.id", Text(verbatim: receipt.id).monospaced().speechSpellsOutCharacters())
                ReceiptLine("transfers.receipt.date", Text(receipt.createdAt.formatted(
                    Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale)
                )))
            }
        }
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
