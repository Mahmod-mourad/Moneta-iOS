import Core
import DesignSystem
import SwiftUI

struct TransferFormView: View {
    @Bindable var viewModel: TransferFlowViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                NoticeBanner(notice: viewModel.notice)
                accountSection
                amountSection
                recipientSection
                Text("transfers.form.demo", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                Button { Task { await viewModel.review() } } label: { Text("transfers.form.review", bundle: .module) }
                    .buttonStyle(.ds(.primary, isLoading: viewModel.isBusy))
                    .disabled(viewModel.isBusy || viewModel.accountsLoad != .loaded)
                    .accessibilityIdentifier("transfer.review")
            }
            .padding(DSSpacing.md)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private var accountSection: some View {
        if viewModel.accountsLoad == .failed {
            Button { Task { await viewModel.loadAccounts() } } label: { Text(
                "transfers.form.retryAccounts",
                bundle: .module
            ) }
            .buttonStyle(.ds(.secondary))
        } else {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text("transfers.form.from", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                    .accessibilityHidden(true)
                Picker(selection: accountBinding) {
                    ForEach(viewModel.accounts) { account in
                        Text(verbatim: "\(account.name) · \(account.balance.formatted(locale: locale))").tag(account.id)
                    }
                } label: {
                    Text("transfers.form.from", bundle: .module)
                }
                .pickerStyle(.menu)
                .frame(minHeight: DSTarget.minimum)
                .accessibilityIdentifier("transfer.account")
                issueLine(.account)
            }
        }
    }

    private var amountSection: some View {
        HStack(alignment: .top, spacing: DSSpacing.sm) {
            DSTextField(
                title: Text("transfers.form.amount", bundle: .module), text: $viewModel.draft.amountText,
                kind: .decimal, error: error(.amount)
            )
            .accessibilityIdentifier("transfer.amount")
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text("transfers.form.currency", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                    .accessibilityHidden(true)
                Picker(selection: $viewModel.draft.currency) {
                    ForEach(Currency.allCases, id: \.self) { Text(verbatim: $0.rawValue).tag($0) }
                } label: {
                    Text("transfers.form.currency", bundle: .module)
                }
                .pickerStyle(.menu)
                .frame(minHeight: DSTarget.minimum)
                .accessibilityIdentifier("transfer.currency")
            }
        }
    }

    private var recipientSection: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            DSTextField(
                title: Text("transfers.form.name", bundle: .module), text: $viewModel.draft.recipientName,
                error: error(.recipientName)
            )
            .accessibilityIdentifier("transfer.name")
            DSTextField(
                title: Text("transfers.form.iban", bundle: .module), text: $viewModel.draft.ibanText,
                kind: .code, error: error(.iban)
            )
            .accessibilityIdentifier("transfer.iban")
            DSTextField(
                title: Text("transfers.form.reference", bundle: .module), text: $viewModel.draft.reference,
                error: error(.reference)
            )
            .accessibilityIdentifier("transfer.reference")
        }
    }

    private var accountBinding: Binding<String> {
        Binding(
            get: { viewModel.draft.fromAccountID },
            set: { id in viewModel.accounts.first { $0.id == id }.map(viewModel.select) }
        )
    }

    private func error(_ field: TransferField) -> Text? {
        viewModel.issues[field].map { TransferMessage($0).text }
    }

    @ViewBuilder private func issueLine(_ field: TransferField) -> some View {
        if let message = error(field) {
            Label { message } icon: { Image(systemName: "exclamationmark.circle.fill") }
                .font(DSFont.caption)
                .foregroundStyle(DSColor.danger)
        }
    }
}
