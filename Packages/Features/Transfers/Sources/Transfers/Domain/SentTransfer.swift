import Foundation

/// A transfer that was sent, or was about to be, and has no answer yet. It outlives the app: with the key gone, asking
/// "did it arrive?" is impossible, and sending again would be a second transfer.
struct SentTransfer: Equatable, Sendable {
    let draft: TransferDraft
    let quote: Quote
    let key: IdempotencyKey
    /// The bank checks it again when the transfer is sent again.
    let approval: TransferApproval
    let sentAt: Date

    init(draft: TransferDraft, quote: Quote, key: IdempotencyKey, approval: TransferApproval, sentAt: Date) {
        self.draft = draft
        self.quote = quote
        self.key = key
        self.approval = approval
        self.sentAt = sentAt
    }

    init(_ confirmed: ConfirmedTransfer, sentAt: Date) {
        self.init(
            draft: confirmed.review.draft, quote: confirmed.review.quote, key: confirmed.key,
            approval: confirmed.approval, sentAt: sentAt
        )
    }

    /// How long "never seen" proves that a transfer was not made. Servers forget old keys, most of them after 24 hours,
    /// and the hour in between is for a clock that is a little off.
    static let keyLifetime: TimeInterval = 23 * 3600

    /// A time in the future means that the clock was changed, and then nothing is known about the age.
    func provesAbsence(at now: Date) -> Bool {
        (0 ... Self.keyLifetime).contains(now.timeIntervalSince(sentAt))
    }
}
