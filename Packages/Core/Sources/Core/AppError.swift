import Foundation

/// Typed errors shared across features. Each case carries a stable code for logs,
/// never user data.
public enum AppError: Error, Equatable, Sendable {
    case validation(field: String)
    case notFound
    case offline
    case unknown

    public var code: String {
        switch self {
        case .validation(let field): "validation.\(field)"
        case .notFound: "not_found"
        case .offline: "offline"
        case .unknown: "unknown"
        }
    }
}
