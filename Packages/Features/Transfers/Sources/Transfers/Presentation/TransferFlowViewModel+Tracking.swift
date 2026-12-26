import Foundation

extension TransferFlowViewModel {
    /// Follows a pending transfer until the server settles it. It runs inside the task of the view
    /// that shows it, so leaving the screen cancels it before the next request.
    func trackPending() async {
        guard case let .pending(receipt) = state else { return }
        do {
            let last = try await poll.execute(receipt) { [weak self] update in
                await self?.settled(update)
            }
            // The person may have started another transfer since. This says nothing about that one.
            guard last.status == .pending, case let .pending(shown) = state, shown.id == last.id else { return }
            notice = .stillPending
        } catch {
            // Cancelled: the screen went away. The state stays `pending`, and the next visit starts again.
        }
    }

    private func settled(_ update: TransferReceipt) async {
        guard apply(.settled(update)), update.status != .pending else { return }
        await onBalancesChanged()
    }
}
