import Foundation

/// A short reason shown above a form that was sent back to the person.
enum TransferNotice: Equatable, Sendable {
    case balanceChanged
    case quoteExpired
    /// Nobody can say any more what became of the last transfer.
    case checkTransactions
}

enum TransferFailure: Equatable, Sendable {
    /// The server refused it before moving money. The draft is kept so it can be fixed.
    case rejected(TransferRejection, TransferDraft)
    /// The server accepted it and later declined it. The money is booked back.
    case declined(TransferReceipt)
}

/// Where one transfer is. `draft`, `awaitingAuth` and `submitting` are the moments before the
/// server has a transfer; `pending`, `completed` and `failed` come after. `outcomeUnknown` is the
/// moment between: a request was sent and nobody knows if the server got it.
enum TransferState: Equatable, Sendable {
    case draft(TransferDraft, notice: TransferNotice?)
    case awaitingAuth(TransferReview)
    case submitting(ConfirmedTransfer)
    case outcomeUnknown(ConfirmedTransfer)
    case pending(TransferReceipt)
    case completed(TransferReceipt)
    case failed(TransferFailure)
    case cancelled

    var name: String {
        switch self {
        case .draft: "draft"
        case .awaitingAuth: "awaitingAuth"
        case .submitting: "submitting"
        case .outcomeUnknown: "outcomeUnknown"
        case .pending: "pending"
        case .completed: "completed"
        case .failed: "failed"
        case .cancelled: "cancelled"
        }
    }

    /// No transition leaves a state the server decided, except starting a new transfer.
    var isFinished: Bool {
        switch self {
        case .completed, .failed, .cancelled: true
        default: false
        }
    }
}

enum TransferEvent: Equatable, Sendable {
    /// Found on the device at the start of the app: sent earlier, and never answered.
    case restored(SentTransfer)
    /// The draft passed the rules and has a price.
    case reviewed(TransferReview)
    /// The person changed a field, or went back from the review. Drops any confirmation.
    case edited(TransferDraft)
    /// The person passed the device check for this quote, and the key of the phone signed it.
    case ownerConfirmed(quoteID: String, key: IdempotencyKey, approval: TransferApproval)
    case accepted(TransferReceipt)
    case rejected(TransferRejection)
    /// 409: the balance changed. Carries the new review when a new price could be fetched.
    case conflicted(TransferReview?)
    case outcomeUnknown
    /// The request certainly never reached the server (no session, rate limited). Back to the review.
    case notSent
    /// Nothing was found for the key, so the same request goes out again.
    case resent
    /// Nothing was found for the key, but after so long that proves nothing. It is not sent again.
    case forgotten
    /// A status check came back for a transfer that is already pending.
    case settled(TransferReceipt)
    case cancelled
    /// After a refusal, back to the form with the same fields.
    case backToDraft
    /// A new empty draft, after a finished transfer or while the server still settles the last one.
    case startedOver(TransferDraft)

    var name: String {
        switch self {
        case .restored: "restored"
        case .reviewed: "reviewed"
        case .edited: "edited"
        case .ownerConfirmed: "ownerConfirmed"
        case .accepted: "accepted"
        case .rejected: "rejected"
        case .conflicted: "conflicted"
        case .outcomeUnknown: "outcomeUnknown"
        case .notSent: "notSent"
        case .resent: "resent"
        case .forgotten: "forgotten"
        case .settled: "settled"
        case .cancelled: "cancelled"
        case .backToDraft: "backToDraft"
        case .startedOver: "startedOver"
        }
    }
}

/// An event that does not fit the state. Names only, so it is safe to log.
struct IllegalTransition: Error, Equatable, Sendable {
    let state: String
    let event: String
}
