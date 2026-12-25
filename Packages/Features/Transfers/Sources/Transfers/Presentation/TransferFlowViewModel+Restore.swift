import Foundation

extension TransferFlowViewModel {
    /// True while a transfer has no answer.
    var hasUnanswered: Bool {
        if case .outcomeUnknown = state { true } else { false }
    }

    /// Brings back a transfer that was sent before the app was closed. Nothing is asked or sent here.
    func restore() async {
        if restoring == nil { restoring = Task { await bringBack() } }
        await restoring?.value
    }

    /// At the start of the app: the bank usually has the answer, and asking moves no money. Sending again is left to the
    /// person, because they may have paid some other way since.
    func settleUnanswered() async {
        await restore()
        guard !isBusy, case let .outcomeUnknown(confirmed) = state else { return }
        if await askServer(about: confirmed, mayResend: false) { await onBalancesChanged() }
    }

    private func bringBack() async {
        switch await submit.unanswered() {
        case .none: break
        case .unreadable: notice = .checkTransactions
        case let .transfer(sent):
            if !apply(.restored(sent)) { notice = .checkTransactions }
        }
    }
}
