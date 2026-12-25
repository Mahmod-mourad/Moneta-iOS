import Foundation

/// A transfer the person confirmed with Face ID, bound to the exact review they saw.
///
/// The initializer is `fileprivate`, so the only code that can make one is the `ownerConfirmed`
/// transition below. The sending code accepts nothing else, so a transfer cannot be sent without a
/// confirmation, and the compiler enforces it.
struct ConfirmedTransfer: Equatable, Sendable {
    let review: TransferReview
    let key: IdempotencyKey

    fileprivate init(review: TransferReview, key: IdempotencyKey) {
        self.review = review
        self.key = key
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
        case let .edited(edited): .draft(edited, notice: nil)
        case .cancelled: .cancelled
        default: nil
        }
    }

    private func fromAwaitingAuth(_ review: TransferReview, _ event: TransferEvent) -> TransferState? {
        switch event {
        case let .ownerConfirmed(quoteID, key) where quoteID == review.quote.id:
            .submitting(ConfirmedTransfer(review: review, key: key))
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
