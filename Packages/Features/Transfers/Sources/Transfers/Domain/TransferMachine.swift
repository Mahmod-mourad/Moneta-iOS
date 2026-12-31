import Foundation

/// A transfer the person confirmed with Face ID, bound to the exact review they saw and signed for it.
///
/// The initializers are `fileprivate`, so only two transitions below can make one: `ownerConfirmed`, and `restored` for
/// one that was confirmed before the app was closed. The sending code accepts nothing else, so a transfer cannot be
/// sent
/// without a confirmation, and the compiler enforces it.
struct ConfirmedTransfer: Equatable, Sendable {
    let review: TransferReview
    let key: IdempotencyKey
    let approval: TransferApproval

    fileprivate init(review: TransferReview, key: IdempotencyKey, approval: TransferApproval) {
        self.review = review
        self.key = key
        self.approval = approval
    }

    /// Nil when what was saved does not pass the rules any more, or the price is not for this transfer.
    fileprivate init?(restoring sent: SentTransfer) {
        guard case let .valid(transfer) = TransferRules.validate(sent.draft),
              sent.quote.amount == transfer.amount, sent.quote.fromAccountID == transfer.fromAccountID
        else { return nil }
        self.init(
            review: TransferReview(draft: sent.draft, transfer: transfer, quote: sent.quote), key: sent.key,
            approval: sent.approval
        )
    }
}

extension TransferState {
    /// The next state, or ``IllegalTransition``. Every state has its own function, so the table of
    /// what may happen next reads top to bottom, and anything not listed is refused.
    func applying(_ event: TransferEvent) throws(IllegalTransition) -> TransferState {
        let next: TransferState? = switch self {
        case let .draft(draft, _): fromDraft(draft, event)
        case let .awaitingAuth(review): fromAwaitingAuth(review, event)
        case let .submitting(confirmed): fromSubmitting(confirmed, event)
        case let .outcomeUnknown(confirmed): fromOutcomeUnknown(confirmed, event)
        case let .pending(receipt): fromPending(receipt, event)
        case .completed, .cancelled: fromFinished(event)
        case let .failed(failure): fromFailed(failure, event)
        }
        guard let next else { throw IllegalTransition(state: name, event: event.name) }
        return next
    }

    private func fromDraft(_: TransferDraft, _ event: TransferEvent) -> TransferState? {
        switch event {
        case let .reviewed(review): .awaitingAuth(review)
        // Never straight to `submitting`: only the person may have it sent again.
        case let .restored(sent): ConfirmedTransfer(restoring: sent).map { .outcomeUnknown($0) }
        case let .edited(edited): .draft(edited, notice: nil)
        case .cancelled: .cancelled
        default: nil
        }
    }

    private func fromAwaitingAuth(_ review: TransferReview, _ event: TransferEvent) -> TransferState? {
        switch event {
        case let .ownerConfirmed(quoteID, key, approval) where quoteID == review.quote.id:
            .submitting(ConfirmedTransfer(review: review, key: key, approval: approval))
        case let .edited(edited): .draft(edited, notice: nil)
        case .cancelled: .cancelled
        default: nil
        }
    }

    private func fromSubmitting(_ confirmed: ConfirmedTransfer, _ event: TransferEvent) -> TransferState? {
        switch event {
        case let .accepted(receipt): Self.after(receipt)
        case let .rejected(reason): .failed(.rejected(reason, confirmed.review.draft))
        case let .conflicted(review?): .awaitingAuth(review)
        case .conflicted(nil): .draft(confirmed.review.draft, notice: .balanceChanged)
        case .outcomeUnknown: .outcomeUnknown(confirmed)
        case .notSent: .awaitingAuth(confirmed.review)
        default: nil
        }
    }

    private func fromOutcomeUnknown(_ confirmed: ConfirmedTransfer, _ event: TransferEvent) -> TransferState? {
        switch event {
        case let .accepted(receipt): Self.after(receipt)
        case .resent: .submitting(confirmed)
        case .forgotten: .draft(confirmed.review.draft, notice: .checkTransactions)
        default: nil
        }
    }

    private func fromPending(_ receipt: TransferReceipt, _ event: TransferEvent) -> TransferState? {
        switch event {
        case let .settled(update) where update.id == receipt.id: Self.after(update)
        // The server has it and will settle it, which can take long. Nobody has to wait for that on this screen.
        case let .startedOver(draft): .draft(draft, notice: nil)
        default: nil
        }
    }

    private func fromFinished(_ event: TransferEvent) -> TransferState? {
        guard case let .startedOver(draft) = event else { return nil }
        return .draft(draft, notice: nil)
    }

    private func fromFailed(_ failure: TransferFailure, _ event: TransferEvent) -> TransferState? {
        switch (failure, event) {
        case let (.rejected(_, draft), .backToDraft): .draft(draft, notice: nil)
        case let (_, .startedOver(draft)): .draft(draft, notice: nil)
        default: nil
        }
    }

    private static func after(_ receipt: TransferReceipt) -> TransferState {
        switch receipt.status {
        case .pending: .pending(receipt)
        case .completed: .completed(receipt)
        case .failed: .failed(.declined(receipt))
        }
    }
}
