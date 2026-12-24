import Core

/// What went wrong when deleting the account. Keys, not text, as in ``AccountNotice``.
enum DeletionNotice: CaseIterable {
    case wrongPassword
    case transferPending
    case tooManyTries
    /// The server could not be reached or failed, so the account may still exist.
    case notConfirmed

    init(_ refusal: DeletionRefusal) {
        switch refusal {
        case .wrongPassword: self = .wrongPassword
        case .transferPending: self = .transferPending
        }
    }

    init(_ error: AppError) {
        self = error == .rateLimited ? .tooManyTries : .notConfirmed
    }

    var key: String {
        switch self {
        case .wrongPassword: "auth.delete.notice.wrongPassword"
        case .transferPending: "auth.delete.notice.transferPending"
        case .tooManyTries: "auth.error.rateLimited"
        case .notConfirmed: "auth.delete.notice.notConfirmed"
        }
    }
}
