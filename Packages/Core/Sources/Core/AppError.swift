import Foundation

/// Typed errors shared across features. Each case carries a stable code for logs,
/// never user data.
///
/// This is the one closed set of expected failures for the whole app. Networking has its
/// own error type and each feature maps it to one of these at its data layer.
public enum AppError: Error, Equatable, Sendable {
    /// Input failed a rule. `field` names the field, never its value.
    case validation(field: String)
    case notFound
    /// No usable connection to the server.
    case offline
    /// The server did not answer in time.
    case timeout
    /// The credentials were rejected (wrong email or password).
    case unauthorized
    /// The signed-in session ended and cannot be renewed. The user must sign in again.
    case sessionExpired
    /// Too many requests. Try again later.
    case rateLimited
    /// The server failed (5xx). Trying again later may work.
    case serverUnavailable
    case unknown

    public var code: String {
        switch self {
        case let .validation(field): "validation.\(field)"
        case .notFound: "not_found"
        case .offline: "offline"
        case .timeout: "timeout"
        case .unauthorized: "unauthorized"
        case .sessionExpired: "session_expired"
        case .rateLimited: "rate_limited"
        case .serverUnavailable: "server_unavailable"
        case .unknown: "unknown"
        }
    }
}
