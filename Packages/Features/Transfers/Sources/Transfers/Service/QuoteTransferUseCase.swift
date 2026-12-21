enum QuoteOutcome: Equatable, Sendable {
    case review(TransferReview)
    case invalid([TransferField: FieldIssue])
    case failed(TransferError)
}

/// Validates the draft and asks the server for its price. Nothing is sent that failed a rule.
struct QuoteTransferUseCase: Sendable {
    let validate: ValidateTransferUseCase
    let repository: any TransfersRepository

    func execute(_ draft: TransferDraft) async -> QuoteOutcome {
        switch validate.execute(draft) {
        case let .invalid(issues): .invalid(issues)
        case let .valid(transfer): await price(draft, transfer)
        }
    }

    /// The same transfer priced again, for after a 409. Nil when the server cannot be reached.
    func requote(_ review: TransferReview) async -> TransferReview? {
        guard let quote = try? await repository.quote(for: review.transfer) else { return nil }
        return TransferReview(draft: review.draft, transfer: review.transfer, quote: quote)
    }

    private func price(_ draft: TransferDraft, _ transfer: ValidatedTransfer) async -> QuoteOutcome {
        do {
            let quote = try await repository.quote(for: transfer)
            return .review(TransferReview(draft: draft, transfer: transfer, quote: quote))
        } catch {
            return .failed(error)
        }
    }
}
