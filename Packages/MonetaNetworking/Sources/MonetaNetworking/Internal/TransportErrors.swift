import Foundation

/// Turns whatever a transport throws into the small set the client promises: ``APIError`` or
/// `CancellationError`.
enum TransportErrors {
    static func normalize(_ error: any Error) -> any Error {
        switch error {
        case is CancellationError, is APIError: error
        case let urlError as URLError: map(urlError)
        default: APIError.transport(code: 0)
        }
    }

    private static func map(_ error: URLError) -> any Error {
        switch error.code {
        case .cancelled:
            CancellationError()
        case .timedOut:
            APIError.timeout
        case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost,
             .cannotFindHost, .dnsLookupFailed, .dataNotAllowed:
            APIError.offline
        default:
            APIError.transport(code: error.code.rawValue)
        }
    }
}
