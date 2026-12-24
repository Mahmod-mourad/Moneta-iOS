import DesignSystem
import SwiftUI

/// Explains what deleting the account means, with a button that opens the last step.
struct DeleteAccountView: View {
    /// Every string key of this file. A test checks that each one exists in every language.
    nonisolated static let keys = [
        "auth.delete.title", "auth.delete.message", "auth.delete.open", "auth.delete.confirmTitle",
        "auth.delete.confirmMessage", "auth.delete.confirm", "auth.delete.cancel"
    ]

    let viewModel: DeleteAccountViewModel
    @State private var isOpen = false

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Text("auth.delete.title", bundle: .module)
                .font(DSFont.headline)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("auth.delete.message", bundle: .module)
                .font(DSFont.body)
                .foregroundStyle(DSColor.textSecondary)
            Button {
                // The view may have gone away with the sheet open, for example when the app locked.
                viewModel.reset()
                isOpen = true
            } label: { Text("auth.delete.open", bundle: .module) }
                .buttonStyle(.ds(.secondary))
                .accessibilityIdentifier("privacy.delete.open")
        }
        .dsSheet(isPresented: $isOpen, onDismiss: viewModel.reset) { DeleteAccountSheet(viewModel: viewModel) }
        .onDisappear { viewModel.reset() }
    }
}

/// The last step. The password is asked again, so an unlocked phone is not enough.
private struct DeleteAccountSheet: View {
    @Bindable var viewModel: DeleteAccountViewModel
    @Environment(\.dismiss) private var dismiss
    @AccessibilityFocusState private var noticeFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                Text("auth.delete.confirmTitle", bundle: .module)
                    .font(DSFont.title)
                    .foregroundStyle(DSColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("auth.delete.confirmMessage", bundle: .module)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textPrimary)
                DSTextField(
                    title: Text("auth.field.password", bundle: .module), text: $viewModel.password, kind: .password
                )
                if let notice = viewModel.notice { message(notice) }
                Button { Task { await viewModel.submit() } } label: {
                    Text("auth.delete.confirm", bundle: .module)
                }
                .buttonStyle(.ds(.destructive, isLoading: viewModel.isDeleting))
                .disabled(!viewModel.canSubmit)
                .accessibilityIdentifier("privacy.delete.confirm")
                Button { dismiss() } label: { Text("auth.delete.cancel", bundle: .module) }
                    .buttonStyle(.ds(.secondary))
                    .disabled(viewModel.isDeleting)
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
        // The request cannot be taken back, so the sheet stays until there is an answer.
        .interactiveDismissDisabled(viewModel.isDeleting)
        .onChange(of: viewModel.notice) { _, notice in
            if notice != nil { noticeFocused = true }
        }
    }

    private func message(_ notice: DeletionNotice) -> some View {
        Label {
            Text(LocalizedStringKey(notice.key), bundle: .module)
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
        }
        .font(DSFont.body)
        .foregroundStyle(DSColor.danger)
        .accessibilityFocused($noticeFocused)
    }
}
