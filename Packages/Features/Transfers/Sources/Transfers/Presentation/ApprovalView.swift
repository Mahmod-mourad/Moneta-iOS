import Core
import DesignSystem
import SwiftUI

/// "Confirm", or what has to be done before this phone can approve anything.
struct ApprovalView: View {
    /// Every string key of this file. A test checks that each one exists in every language.
    nonisolated static let keys = [
        "transfers.review.confirm", "transfers.review.developmentKey", "transfers.approval.retry",
        "transfers.approval.newKey.title", "transfers.approval.newKey.note", "transfers.approval.newKey.submit",
        "transfers.approval.invalidated.title", "transfers.approval.invalidated.note",
        "transfers.approval.password", "transfers.approval.wrongPassword"
    ]

    let viewModel: TransferFlowViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        switch viewModel.approval {
        case .checking: confirmButton(isLoading: true)
        case .ready:
            if viewModel.approve.signer.keepsKeyInSoftware {
                Text("transfers.review.developmentKey", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            confirmButton(isLoading: viewModel.isBusy)
        case let .needsPassword(reason, problem):
            ApprovalSetUpView(viewModel: viewModel, reason: reason, problem: problem)
        case let .unavailable(problem): blocked(TransferMessage(problem))
        case let .failed(error): blocked(TransferMessage(approvalFailed: error))
        }
    }

    private func confirmButton(isLoading: Bool) -> some View {
        Button { Task { await viewModel.confirm(locale: locale) } } label: {
            Label { Text("transfers.review.confirm", bundle: .module) } icon: { Image(systemName: "faceid") }
        }
        .buttonStyle(.ds(.primary, isLoading: isLoading))
        .disabled(isLoading)
        .accessibilityIdentifier("transfer.confirm")
    }

    private func blocked(_ message: TransferMessage) -> some View {
        VStack(spacing: DSSpacing.sm) {
            StatusBanner(systemImage: "exclamationmark.triangle", message: message.text)
            Button { Task { await viewModel.prepareApprovalAgain() } } label: {
                Text("transfers.approval.retry", bundle: .module)
            }
            .buttonStyle(.ds(.primary))
            .accessibilityIdentifier("transfer.approval.retry")
        }
        .onAppear {
            AccessibilityNotification.Announcement(TransferStrings.string(message.key, locale: locale)).post()
        }
    }
}

/// The bank takes a new key only with the password. In place of "Confirm" until that is done.
private struct ApprovalSetUpView: View {
    let viewModel: TransferFlowViewModel
    let reason: PasswordReason
    let problem: PasswordProblem?
    @State private var password = ""
    @AccessibilityFocusState private var isTitleFocused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text(title, bundle: .module)
                    .font(DSFont.headline)
                    .foregroundStyle(DSColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityFocused($isTitleFocused)
                Text(note, bundle: .module)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textSecondary)
            }
            DSTextField(
                title: Text("transfers.approval.password", bundle: .module), text: $password, kind: .password,
                error: viewModel.isBusy ? nil : problemKey.map { Text(LocalizedStringKey($0), bundle: .module) }
            )
            .submitLabel(.go)
            .onSubmit(submit)
            Button(action: submit) { Text("transfers.approval.newKey.submit", bundle: .module) }
                .buttonStyle(.ds(.primary, isLoading: viewModel.isBusy))
                .disabled(password.isEmpty || viewModel.isBusy)
                .accessibilityIdentifier("transfer.approval.submit")
        }
        .padding(.top, DSSpacing.sm)
        .onAppear { isTitleFocused = true }
        .onChange(of: viewModel.isBusy) { _, isBusy in
            guard !isBusy, let problemKey else { return }
            AccessibilityNotification.Announcement(TransferStrings.string(problemKey, locale: locale)).post()
        }
    }

    private var title: LocalizedStringKey {
        reason == .newKey ? "transfers.approval.newKey.title" : "transfers.approval.invalidated.title"
    }

    private var note: LocalizedStringKey {
        reason == .newKey ? "transfers.approval.newKey.note" : "transfers.approval.invalidated.note"
    }

    private var problemKey: String? {
        switch problem {
        case nil: nil
        case .wrong: "transfers.approval.wrongPassword"
        case let .notChecked(error): TransferMessage(approvalFailed: error).key
        }
    }

    private func submit() {
        let typed = password
        Task { await viewModel.setUpApproval(password: typed) }
    }
}
