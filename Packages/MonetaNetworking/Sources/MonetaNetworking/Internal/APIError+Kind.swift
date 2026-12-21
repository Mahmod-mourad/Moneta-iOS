extension APIError {
    /// A short name for logs. It has no status code, hint or other detail, only the kind.
    /// The `switch` has no `default`, so a new case must be named here.
    var kind: String {
        switch self {
        case .invalidRequest: "invalidRequest"
        case .validation: "validation"
        case .unauthorized: "unauthorized"
        case .sessionExpired: "sessionExpired"
        case .forbidden: "forbidden"
        case .notFound: "notFound"
        case .conflict: "conflict"
        case .rateLimited: "rateLimited"
        case .server: "server"
        case .unexpectedStatus: "unexpectedStatus"
        case .decoding: "decoding"
        case .timeout: "timeout"
        case .offline: "offline"
        case .transport: "transport"
        case .invalidResponse: "invalidResponse"
        }
    }
}
