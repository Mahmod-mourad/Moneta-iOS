import Core
import DesignSystem
import SwiftUI

/// The sign-in screen: email, password, one button, and a visible message for every failure.
struct LoginView: View {
    @Bindable var viewModel: LoginViewModel
    let showsSessionEnded: Bool
    @AccessibilityFocusState private var failureFocused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.lg) {
                header
                if showsSessionEnded { sessionEndedBanner }
                DSTextField(
                    title: Text("auth.field.email", bundle: .module),
                    text: $viewModel.email,
                    kind: .email,
                    error: fieldError(for: .email)
                )
                DSTextField(
                    title: Text("auth.field.password", bundle: .module),
                    text: $viewModel.password,
                    kind: .password,
                    error: fieldError(for: .password)
                )
                if let failure = viewModel.failure { failureMessage(failure) }
                Button { Task { await viewModel.submit() } } label: {
                    Text("auth.login.submit", bundle: .module)
                }
                .buttonStyle(.ds(.primary, isLoading: viewModel.isSubmitting))
                .disabled(!viewModel.canSubmit)
            }
            .padding(DSSpacing.md)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(DSColor.background)
        .submitLabel(.go)
        .onSubmit { Task { await viewModel.submit() } }
        .onChange(of: viewModel.failure) { _, failure in
            // Move VoiceOver to the message, so a failure is heard and not only seen.
            if failure != nil { failureFocused = true }
        }
        .onChange(of: viewModel.fieldError) { _, error in
            // The message appears under a field, away from the button, so say it.
            guard let error else { return }
            let message = AuthStrings.string(AuthMessage(error).key, locale: locale)
            AccessibilityNotification.Announcement(message).post()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text("auth.login.title", bundle: .module)
                .font(DSFont.title)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("auth.login.subtitle", bundle: .module)
                .font(DSFont.body)
                .foregroundStyle(DSColor.textSecondary)
        }
    }

    private var sessionEndedBanner: some View {
        Label {
            Text("auth.banner.expired", bundle: .module)
        } icon: {
            Image(systemName: "clock.badge.exclamationmark")
        }
        .font(DSFont.body)
        .foregroundStyle(DSColor.textPrimary)
        .padding(DSSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DSColor.surface, in: RoundedRectangle(cornerRadius: DSRadius.md))
        .overlay(RoundedRectangle(cornerRadius: DSRadius.md).stroke(DSColor.border, lineWidth: 1))
    }

    private func failureMessage(_ error: AppError) -> some View {
        Label {
            AuthMessage(error).text
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
        }
        .font(DSFont.body)
        .foregroundStyle(DSColor.danger)
        .accessibilityFocused($failureFocused)
    }

    private func fieldError(for field: CredentialsField) -> Text? {
        guard let error = viewModel.fieldError, error.field == field else { return nil }
        return AuthMessage(error).text
    }
}
