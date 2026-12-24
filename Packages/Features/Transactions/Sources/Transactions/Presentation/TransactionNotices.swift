import DesignSystem
import SwiftUI

/// One notice as a banner.
struct NoticeBanner: View {
    let notice: TransactionNotice

    var body: some View {
        switch notice {
        case .offline:
            banner("wifi.slash", Text("transactions.notice.offline", bundle: .module))
        case let .loadingHistory(since):
            banner("clock.arrow.circlepath", Text(
                "transactions.history.through \(since, format: .dateTime.month().year())", bundle: .module
            ))
        case let .historyFailed(since):
            banner("exclamationmark.triangle", Text(
                "transactions.history.covers \(since, format: .dateTime.day().month().year())", bundle: .module
            ))
        case .savedData:
            banner("exclamationmark.icloud", Text("transactions.notice.saved", bundle: .module))
        case .searchNewest:
            banner("ellipsis.circle", Text("transactions.notice.searchNewest", bundle: .module))
        case .searchSaved:
            banner("wifi.slash", Text("transactions.notice.searchSaved", bundle: .module))
        case let .unsent(count, isSending):
            banner("arrow.triangle.2.circlepath", Text(
                isSending ? "transactions.sync.sending \(count)" : "transactions.sync.waiting \(count)",
                bundle: .module
            ))
        case .notesNotUpdated:
            banner("exclamationmark.icloud", Text("transactions.sync.notUpdated", bundle: .module))
        case let .needsAttention(count, _):
            banner("exclamationmark.bubble", Text("transactions.sync.attention \(count)", bundle: .module))
        }
    }

    private func banner(_ systemImage: String, _ message: Text) -> some View {
        StatusBanner(systemImage: systemImage, message: message)
    }
}

/// The spinner or the retry button under the last row.
struct TransactionFooterView: View {
    let footer: TransactionFooter
    let onRetry: () -> Void

    var body: some View {
        switch footer {
        case .loading:
            ProgressView().frame(maxWidth: .infinity)
        case .retry:
            Button(action: onRetry) { Text("transactions.more.retry", bundle: .module) }
                .buttonStyle(.ds(.secondary))
        }
    }
}
