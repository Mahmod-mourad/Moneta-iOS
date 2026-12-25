import Core
import SwiftUI

/// Something the person should know about the flow, shown above the current screen.
enum FlowNotice: Equatable {
    case accountsFailed(AppError)
    case quoteFailed(AppError)
    case ownerFailed
    case ownerUnavailable
    case changedWhileConfirming
    case balanceChanged
    case quoteExpired
    /// The last transfer cannot be checked any more, so only the list of transactions can tell.
    case checkTransactions
    case notSent(AppError)
    case statusUnavailable
    case stillPending

    init(_ reason: TransferNotice) {
        self = switch reason {
        case .balanceChanged: .balanceChanged
        case .quoteExpired: .quoteExpired
        case .checkTransactions: .checkTransactions
        }
    }
}

/// The words for each notice and each refusal. Keys, not text: the catalog has English and Arabic.
struct TransferMessage: Equatable {
    let key: String

    init(_ notice: FlowNotice) {
        switch notice {
        case let .accountsFailed(error): key = Self.networkKey(error, base: "transfers.notice.accounts")
        case let .quoteFailed(error): key = Self.networkKey(error, base: "transfers.notice.quote")
        case let .notSent(error): key = Self.networkKey(error, base: "transfers.notice.notSent")
        default: key = Self.plainKey(notice)
        }
    }

    private static func plainKey(_ notice: FlowNotice) -> String {
        switch notice {
        // These have a word for each error, above.
        case .accountsFailed, .quoteFailed, .notSent: "transfers.notice.notSent.unknown"
        case .ownerFailed: "transfers.notice.ownerFailed"
        case .ownerUnavailable: "transfers.notice.ownerUnavailable"
        case .changedWhileConfirming: "transfers.notice.changed"
        case .balanceChanged: "transfers.notice.balanceChanged"
        case .quoteExpired: "transfers.notice.quoteExpired"
        case .checkTransactions: "transfers.notice.checkTransactions"
        case .statusUnavailable: "transfers.notice.statusUnavailable"
        case .stillPending: "transfers.notice.stillPending"
        }
    }

    init(_ rejection: TransferRejection) {
        switch rejection {
        case .insufficientFunds: key = "transfers.rejection.insufficientFunds"
        case .invalidIBAN: key = "transfers.rejection.invalidIBAN"
        case .limitExceeded: key = "transfers.rejection.limitExceeded"
        case .sameAccount: key = "transfers.rejection.sameAccount"
        case .quoteUnusable: key = "transfers.rejection.quoteUnusable"
        case .invalidRequest, .other: key = "transfers.rejection.other"
        }
    }

    init(_ issue: FieldIssue) {
        switch issue {
        case .accountMissing: key = "transfers.field.account.missing"
        case .amountMissing: key = "transfers.field.amount.missing"
        case .amountInvalid: key = "transfers.field.amount.invalid"
        case .amountNotPositive: key = "transfers.field.amount.notPositive"
        case .amountTooLarge: key = "transfers.field.amount.tooLarge"
        case .nameMissing: key = "transfers.field.name.missing"
        case .nameTooLong: key = "transfers.field.name.tooLong"
        case .ibanMissing: key = "transfers.field.iban.missing"
        case .ibanInvalid: key = "transfers.field.iban.invalid"
        case .referenceTooLong: key = "transfers.field.reference.tooLong"
        }
    }

    var text: Text {
        Text(LocalizedStringKey(key), bundle: .module)
    }

    private static func networkKey(_ error: AppError, base: String) -> String {
        switch error {
        case .offline: "\(base).offline"
        case .timeout: "\(base).timeout"
        case .sessionExpired, .unauthorized: "\(base).session"
        case .rateLimited: "\(base).rateLimited"
        default: "\(base).unknown"
        }
    }

    /// Every key this type can produce, so a test can check each has an English and an Arabic string.
    static let allKeys: [String] = {
        let errors: [AppError] = [.offline, .timeout, .sessionExpired, .rateLimited, .unknown]
        let notices: [FlowNotice] = errors.flatMap { [.accountsFailed($0), .quoteFailed($0), .notSent($0)] }
            + [.ownerFailed, .ownerUnavailable, .changedWhileConfirming, .balanceChanged, .quoteExpired,
               .checkTransactions, .statusUnavailable, .stillPending]
        let rejections: [TransferRejection] = [
            .insufficientFunds, .invalidIBAN, .limitExceeded, .sameAccount, .quoteUnusable, .other
        ]
        let issues: [FieldIssue] = [
            .accountMissing, .amountMissing, .amountInvalid, .amountNotPositive, .amountTooLarge, .nameMissing,
            .nameTooLong, .ibanMissing, .ibanInvalid(.invalidChecksum), .referenceTooLong
        ]
        let all = notices.map { TransferMessage($0).key } + rejections.map { TransferMessage($0).key }
            + issues.map { TransferMessage($0).key }
        return Array(Set(all)).sorted()
    }()
}
