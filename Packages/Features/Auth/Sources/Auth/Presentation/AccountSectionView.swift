import DesignSystem
import SwiftUI

/// The account part of Settings: the app lock switch and Log out.
struct AccountSectionView: View {
    /// Every string key this view uses. A test checks each one has an English and an Arabic string.
    nonisolated static let keys = [
        "auth.account.title", "auth.account.appLock.title", "auth.account.appLock.subtitle",
        "auth.account.appLock.reason", "auth.account.appLock.retry", "auth.account.logout",
        "auth.account.logout.confirmTitle", "auth.account.logout.confirmMessage",
        "auth.account.logout.confirm"
    ]

    let viewModel: AccountSectionViewModel
    @Environment(\.locale) private var locale
    @AccessibilityFocusState private var noticeFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Text("auth.account.title", bundle: .module)
                .font(DSFont.headline)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            DSCard { lockRow }
            // When the setting cannot be read the row already says so, with a way to try again.
            if let notice = viewModel.shownLockNotice, notice != .lockUnreadable {
                AccountNoticeLabel(notice: notice).accessibilityFocused($noticeFocused)
            }
            LogoutButton(viewModel: viewModel)
        }
        .onAppear { viewModel.load() }
        .onChange(of: viewModel.lockNotice) { _, notice in
            // Move VoiceOver to the message, so a failure is heard and not only seen.
            if notice != nil { noticeFocused = true }
        }
    }

    @ViewBuilder private var lockRow: some View {
        if viewModel.setting == nil {
            Button { viewModel.load() } label: {
                Text("auth.account.appLock.retry", bundle: .module)
                    .frame(maxWidth: .infinity, minHeight: DSTarget.minimum, alignment: .leading)
            }
            .buttonStyle(.plain)
            .foregroundStyle(DSColor.accent)
        } else {
            Toggle(isOn: lockBinding) {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    Text("auth.account.appLock.title", bundle: .module)
                        .font(DSFont.body)
                        .foregroundStyle(DSColor.textPrimary)
                    Text("auth.account.appLock.subtitle", bundle: .module)
                        .font(DSFont.caption)
                        .foregroundStyle(DSColor.textSecondary)
                }
            }
            .frame(minHeight: DSTarget.minimum)
            .disabled(!viewModel.canChangeLock)
            .accessibilityIdentifier("account.lock.toggle")
        }
    }

    private var lockBinding: Binding<Bool> {
        Binding(
            get: { viewModel.setting?.isEnabled ?? false },
            set: { enabled in
                let reason = AuthStrings.string("auth.account.appLock.reason", locale: locale)
                Task { await viewModel.setLock(enabled: enabled, reason: reason) }
            }
        )
    }
}
