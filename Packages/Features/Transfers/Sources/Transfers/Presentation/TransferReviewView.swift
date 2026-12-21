import Core
import DesignSystem
import SwiftUI

/// What the person is about to approve. The Face ID prompt repeats the amount and the recipient.
struct TransferReviewView: View {
    @Bindable var viewModel: TransferFlowViewModel
    let review: TransferReview
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                NoticeBanner(notice: viewModel.notice)
                Text("transfers.review.title", bundle: .module).font(DSFont.title)
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.md) {
                        row("transfers.review.youSend", AmountLabel(review.quote.debit))
                        row("transfers.review.theyGet", AmountLabel(review.quote.amount))
                        if let rate = review.quote.rate { row("transfers.review.rate", Text(rateText(rate))) }
                        row("transfers.review.fee", Text(review.quote.fee.formatted(locale: locale)))
                        Divider()
                        row("transfers.review.to", Text(verbatim: review.transfer.recipientName))
                        row("transfers.review.iban", Text(verbatim: review.transfer.iban.grouped).monospaced())
                        if !review.transfer.reference.isEmpty {
                            row("transfers.review.reference", Text(verbatim: review.transfer.reference))
                        }
                    }
                }
                Text("transfers.review.demo", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                actions
            }
            .padding(DSSpacing.md)
        }
    }

    private var actions: some View {
        VStack(spacing: DSSpacing.sm) {
            Button { Task { await viewModel.confirm(locale: locale) } } label: {
                Label { Text("transfers.review.confirm", bundle: .module) } icon: { Image(systemName: "faceid") }
            }
            .buttonStyle(.ds(.primary, isLoading: viewModel.isBusy))
            .disabled(viewModel.isBusy)
            .accessibilityIdentifier("transfer.confirm")
            Button { viewModel.backToEdit() } label: { Text("transfers.review.edit", bundle: .module) }
                .buttonStyle(.ds(.secondary))
                .disabled(viewModel.isBusy)
                .accessibilityIdentifier("transfer.edit")
            Button(role: .cancel) { viewModel.cancel() } label: { Text("transfers.review.cancel", bundle: .module) }
                .frame(minHeight: DSTarget.minimum)
                .disabled(viewModel.isBusy)
                .accessibilityIdentifier("transfer.cancel")
        }
    }

    private func row(_ key: LocalizedStringKey, _ value: some View) -> some View {
        LabeledContent {
            value.multilineTextAlignment(.trailing)
        } label: {
            Text(key, bundle: .module)
        }
        .accessibilityElement(children: .combine)
    }

    /// "1 USD = 0.92 EUR".
    private func rateText(_ rate: Decimal) -> String {
        let number = rate.formatted(.number.precision(.fractionLength(2 ... 6)).locale(locale))
        return "1 \(review.quote.amount.currency.rawValue) = \(number) \(review.quote.debit.currency.rawValue)"
    }
}
