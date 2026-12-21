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
    case notSent(AppError)
    case statusUnavailable
    case stillPending
}

/// The words for each notice and each refusal. Keys, not text: the catalog has English and Arabic.
struct TransferMessage: Equatable {
    let key: String

    init(_ notice: FlowNotice) {
        switch notice {
        case let .accountsFailed(error): key = Self.networkKey(error, base: "transfers.notice.accounts")
        case let .quoteFailed(error): key = Self.networkKey(error, base: "transfers.notice.quote")
        case let .notSent(error): key = Self.networkKey(error, base: "transfers.notice.notSent")
        case .ownerFailed: key = "transfers.notice.ownerFailed"
        case .ownerUnavailable: key = "transfers.notice.ownerUnavailable"
        case .changedWhileConfirming: key = "transfers.notice.changed"
        case .balanceChanged: key = "transfers.notice.balanceChanged"
        case .quoteExpired: key = "transfers.notice.quoteExpired"
        case .statusUnavailable: key = "transfers.notice.statusUnavailable"
        case .stillPending: key = "transfers.notice.stillPending"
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
               .statusUnavailable, .stillPending]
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
