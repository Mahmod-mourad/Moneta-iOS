import Core
import Foundation

extension TransferFlowViewModel {
    /// Asks the device owner, and only if they pass, sends exactly the review they saw.
    ///
    /// `isBusy` is set before the first `await`, so a second tap while the prompt is open, or while
    /// the transfer is on its way, does nothing. If the person edited a field while the prompt was
    /// open the state is already `draft`, the confirmation is refused, and nothing is sent.
    func confirm(locale: Locale) async {
        guard !isBusy, case let .awaitingAuth(shown) = state else { return }
        isBusy = true
        defer { isBusy = false }
        notice = nil
        let reason = TransferStrings.confirmationReason(for: shown, locale: locale)
        switch await askOwner(reason) {
        case .passed: break
        case .cancelled: return
        case .failed:
            notice = .ownerFailed
            return
        case .unavailable:
            notice = .ownerUnavailable
            return
        }
        guard apply(.ownerConfirmed(quoteID: shown.quote.id, key: nextKey())),
              case let .submitting(confirmed) = state
        else {
            notice = .changedWhileConfirming
            return
        }
        await finish(submit.execute(confirmed), confirmed)
    }

    /// For an unknown outcome: ask the server by key, and send again only if it never saw the key.
    func checkStatus() async {
        guard !isBusy, case let .outcomeUnknown(confirmed) = state else { return }
        isBusy = true
        defer { isBusy = false }
        notice = nil
        switch await submit.checkStatus(confirmed) {
        case let .found(receipt): await accepted(receipt)
        case .unavailable: notice = .statusUnavailable
        case .notFound:
            guard apply(.resent), case let .submitting(again) = state else { return }
            await finish(submit.execute(again), again)
        }
    }

    func finish(_ outcome: SubmitOutcome, _ confirmed: ConfirmedTransfer) async {
        switch outcome {
        case let .accepted(receipt): await accepted(receipt)
        case let .rejected(reason): apply(.rejected(reason))
        case let .conflict(expired): await priceChanged(confirmed, expired: expired)
        case .unknown: apply(.outcomeUnknown)
        case let .notSent(error):
            apply(.notSent)
            notice = .notSent(error)
        }
        // A screen stuck on the spinner during a money move is worse than an honest "not sure".
        if case .submitting = state { apply(.outcomeUnknown) }
    }

    /// The server has the transfer, so a balance has changed: tell the rest of the app.
    private func accepted(_ receipt: TransferReceipt) async {
        guard apply(.accepted(receipt)) else { return }
        if receipt.status == .pending { trackingRound += 1 }
        await onBalancesChanged()
        await loadAccounts(reportFailure: false)
    }

    /// 409: the balance moved or the quote ran out. Fresh balances, a fresh price, a fresh confirmation.
    private func priceChanged(_ confirmed: ConfirmedTransfer, expired: Bool) async {
        await onBalancesChanged()
        await loadAccounts(reportFailure: false)
        let fresh = await quote.requote(confirmed.review)
        apply(.conflicted(fresh))
        notice = expired ? .quoteExpired : .balanceChanged
    }
}
