import DesignSystem
import SwiftUI

/// Log out, after a confirmation, with the message shown when this device could not do it.
/// Used in Settings and on the lock screen.
struct LogoutButton: View {
    let viewModel: AccountSectionViewModel
    @State private var confirming = false
    @AccessibilityFocusState private var noticeFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Button { confirming = true } label: {
                Text("auth.account.logout", bundle: .module)
            }
            .buttonStyle(.ds(.secondary, isLoading: viewModel.isLoggingOut))
            .confirmationDialog(
                Text("auth.account.logout.confirmTitle", bundle: .module),
                isPresented: $confirming,
                titleVisibility: .visible
            ) {
                Button(role: .destructive) {
                    Task { await viewModel.logOut() }
                } label: {
                    Text("auth.account.logout.confirm", bundle: .module)
                }
            } message: {
                Text("auth.account.logout.confirmMessage", bundle: .module)
            }
            if let notice = viewModel.logoutNotice {
                AccountNoticeLabel(notice: notice).accessibilityFocused($noticeFocused)
            }
        }
        .onChange(of: viewModel.logoutNotice) { _, notice in
            if notice != nil { noticeFocused = true }
        }
    }
}

/// A failure in the account section or under Log out.
struct AccountNoticeLabel: View {
    let notice: AccountNotice

    var body: some View {
        Label {
            Text(LocalizedStringKey(notice.key), bundle: .module)
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
        }
        .font(DSFont.caption)
        .foregroundStyle(DSColor.danger)
    }
}
