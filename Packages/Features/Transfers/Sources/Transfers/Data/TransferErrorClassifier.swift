import Core
import Foundation
import MonetaNetworking
import NetworkingBridge

/// Sorts what the networking layer threw into the one thing the feature needs to know: did the
/// server refuse it, is it a conflict, may the transfer exist anyway, or did nothing leave the phone.
enum TransferErrorClassifier {
    /// For calls that do not create anything (quotes, status, lookup).
    static func classifyRead(_ error: any Error) -> TransferError {
        if let known = known(error) { return known }
        return .notSent(appError(error))
    }

    /// For the call that creates the transfer. A lost or unreadable answer is an unknown outcome.
    static func classifySubmit(_ error: any Error) -> TransferError {
        if let known = known(error) { return known }
        // Not an APIError, including a cancelled task: the request may already have left the phone,
        // so it is an unknown outcome, never "not sent".
        guard let api = error as? APIError else { return .unknownOutcome }
        switch api {
        case .server, .timeout, .offline, .transport, .decoding, .invalidResponse, .unexpectedStatus:
            return .unknownOutcome
        default:
            return .notSent(appError(error))
        }
    }

    /// The cases that mean the same whichever call they come from.
    private static func known(_ error: any Error) -> TransferError? {
        guard let api = error as? APIError else { return nil }
        switch api {
        case let .validation(_, code): return .rejected(rejection(for: code))
        case let .conflict(code): return .conflict(quoteExpired: code == "quote_expired")
        case .notFound: return .rejected(.quoteUnusable)
        default: return nil
        }
    }

    private static func appError(_ error: any Error) -> AppError {
        APIErrorMapping.translate(error) as? AppError ?? .unknown
    }

    static func rejection(for code: String?) -> TransferRejection {
        switch code {
        case "insufficient_funds": .insufficientFunds
        case "invalid_iban": .invalidIBAN
        case "limit_exceeded": .limitExceeded
        case "same_account": .sameAccount
        case "quote_mismatch", "quote_not_found", "idempotency_key_reused": .quoteUnusable
        case "signature_invalid": .approvalInvalid
        case "invalid_request", "idempotency_key_required": .invalidRequest
        default: .other
        }
    }
}
