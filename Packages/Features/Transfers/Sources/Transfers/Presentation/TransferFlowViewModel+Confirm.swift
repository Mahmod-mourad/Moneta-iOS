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
        if await askAndSend(shown, locale) { await onBalancesChanged() }
    }

    /// For an unknown outcome: ask the server by key, and send again only if it never saw the key.
    func checkStatus() async {
        guard !isBusy, case let .outcomeUnknown(confirmed) = state else { return }
        if await askServer(about: confirmed, mayResend: true) { await onBalancesChanged() }
    }

    // Each function below says whether the balances are different now. The rest of the app loads again only after
    // `isBusy` is false: that can take long on a slow phone, and nobody should look at a spinner for it.

    private func askAndSend(_ shown: TransferReview, _ locale: Locale) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        notice = nil
        let reason = TransferStrings.confirmationReason(for: shown, locale: locale)
        switch await askOwner(reason) {
        case .passed: break
        case .cancelled: return false
        case .failed:
            notice = .ownerFailed
            return false
        case .unavailable:
            notice = .ownerUnavailable
            return false
        }
        guard apply(.ownerConfirmed(quoteID: shown.quote.id, key: nextKey())),
              case let .submitting(confirmed) = state
        else {
            notice = .changedWhileConfirming
            return false
        }
        return await finish(submit.execute(confirmed), confirmed)
    }

    func askServer(about confirmed: ConfirmedTransfer, mayResend: Bool) async -> Bool {
        isBusy = true
        defer { isBusy = false }
        notice = nil
        switch await submit.checkStatus(confirmed) {
        case let .found(receipt): return await accepted(receipt)
        case .unavailable:
            // Nobody asked for the check at the start of the app, so its failure is no news. The button is still there.
            if mayResend { notice = .statusUnavailable }
            return false
        case .forgotten:
            apply(.forgotten)
            return false
        case .notFound:
            guard mayResend, apply(.resent), case let .submitting(again) = state else { return false }
            let balancesChanged = await finish(submit.resend(again), again)
            // The same screen as before the tap, so say that there was no answer.
            if case .outcomeUnknown = state { notice = .statusUnavailable }
            return balancesChanged
        }
    }

    private func finish(_ outcome: SubmitOutcome, _ confirmed: ConfirmedTransfer) async -> Bool {
        var balancesChanged = false
        switch outcome {
        case let .accepted(receipt): balancesChanged = await accepted(receipt)
        case let .rejected(reason): apply(.rejected(reason))
        case let .conflict(expired):
            await priceChanged(confirmed, expired: expired)
            balancesChanged = true
        case .unknown: apply(.outcomeUnknown)
        case let .notSent(error):
            apply(.notSent)
            notice = .notSent(error)
        }
        // A screen stuck on the spinner during a money move is worse than an honest "not sure".
        if case .submitting = state { apply(.outcomeUnknown) }
        return balancesChanged
    }

    /// The server has the transfer, so a balance has changed.
    private func accepted(_ receipt: TransferReceipt) async -> Bool {
        guard apply(.accepted(receipt)) else { return false }
        if receipt.status == .pending { trackingRound += 1 }
        await loadAccounts(reportFailure: false)
        return true
    }

    /// 409: the balance moved or the quote ran out. Fresh balances, a fresh price, a fresh confirmation.
    private func priceChanged(_ confirmed: ConfirmedTransfer, expired: Bool) async {
        await loadAccounts(reportFailure: false)
        let fresh = await quote.requote(confirmed.review)
        apply(.conflicted(fresh))
        notice = expired ? .quoteExpired : .balanceChanged
    }
}
