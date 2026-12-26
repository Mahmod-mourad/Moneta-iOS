import Core
import DesignSystem
import SwiftUI

/// Loading, empty, error and the list of cards.
struct AccountsContentView<Action: View>: View {
    let viewModel: AccountsHomeViewModel
    let action: Action
    let onSelect: (String) -> Void

    var body: some View {
        if let overview = viewModel.overview {
            if let notice = viewModel.notice { banner(notice) }
            if overview.accounts.isEmpty {
                EmptyStateView(
                    systemImage: "wallet.bifold",
                    title: Text("accounts.empty.title", bundle: .module),
                    message: Text("accounts.empty.message", bundle: .module)
                )
                .frame(minHeight: 280)
            } else {
                PortfolioTotalView(total: overview.total)
                action
                AccountsCard(accounts: overview.accounts, onSelect: onSelect)
                Text("accounts.updated \(overview.updatedAt, format: .relative(presentation: .named))", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                    // The time text changes every few seconds. Let it grow in height, never cut it.
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else if viewModel.failure != nil {
            ErrorStateView(
                title: Text("accounts.error.title", bundle: .module),
                message: Text("accounts.error.message", bundle: .module),
                onRetry: { Task { await viewModel.load() } }
            )
            .frame(minHeight: 320)
        } else {
            LoadingView(message: Text("accounts.loading", bundle: .module))
                .frame(minHeight: 200)
        }
    }

    private func banner(_ notice: AccountsNotice) -> some View {
        StatusBanner(
            systemImage: notice == .offline ? "wifi.slash" : "exclamationmark.icloud",
            message: Text(notice.message, bundle: .module)
        )
    }
}

private extension AccountsNotice {
    var message: LocalizedStringKey {
        switch self {
        case .offline: "accounts.notice.offline"
        case .serverUnreachable: "accounts.notice.unreachable"
        case .refreshFailed: "accounts.notice.failed"
        }
    }
}
