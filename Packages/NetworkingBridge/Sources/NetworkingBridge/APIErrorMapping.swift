import Core
import MonetaNetworking

/// Turns what the networking package throws into the app's closed set of errors, so no driver or
/// transport error escapes the Data layer.
public enum APIErrorMapping {
    /// Cancellation is passed on unchanged. Anything that is not a known error becomes `.unknown`.
    public static func translate(_ error: any Error) -> any Error {
        if error is CancellationError { return error }
        if let known = error as? AppError { return known }
        guard let api = error as? APIError else { return AppError.unknown }
        return appError(for: api)
    }

    /// Exhaustive on purpose: a new `APIError` case must be given a meaning here before this compiles.
    public static func appError(for error: APIError) -> AppError {
        switch error {
        case .unauthorized: .unauthorized
        case .sessionExpired: .sessionExpired
        case .rateLimited: .rateLimited
        case .server: .serverUnavailable
        case .timeout: .timeout
        case .offline: .offline
        case .notFound: .notFound
        case .validation: .validation(field: "request")
        case .forbidden, .conflict, .invalidRequest, .unexpectedStatus, .decoding, .transport, .invalidResponse:
            .unknown
        }
    }
}
