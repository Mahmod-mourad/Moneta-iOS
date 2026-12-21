/// Why a call failed. Each case is something a caller can decide what to do about.
///
/// Cancellation is not in this list: a cancelled call throws Swift's `CancellationError`.
/// The error never carries the server's message or the request, so it is safe to log.
public enum APIError: Error, Equatable, Sendable {
    /// The request could not be built: a bad path, a body that cannot be encoded, or a body on a GET.
    case invalidRequest
    /// The server rejected the input (400 or 422). `code` is the server's short error code, such as
    /// `insufficient_funds`, when the body had a well-formed one. Never the server's message.
    case validation(status: Int, code: String?)
    /// The server did not accept the credentials (401 on a call that does not use a session).
    case unauthorized
    /// The session ended and could not be renewed. The user must sign in again.
    case sessionExpired
    /// The user may not do this (403).
    case forbidden
    /// The thing does not exist, or does not belong to this user (404).
    case notFound
    /// The request clashes with the current state (409). `code` as for ``validation(status:code:)``.
    case conflict(code: String?)
    /// Too many requests (429). `retryAfter` is the server's hint, when it gave one.
    case rateLimited(retryAfter: Duration?)
    /// The server failed (5xx).
    case server(status: Int)
    /// A status code this client has no meaning for (for example 3xx, 405 or 418).
    case unexpectedStatus(Int)
    /// The server answered successfully, but the body is not what the caller expected.
    case decoding
    /// The server did not answer in time.
    case timeout
    /// There is no usable connection to the server.
    case offline
    /// Another network failure, for example a TLS problem. Carries the `URLError` code.
    case transport(code: Int)
    /// The answer was not an HTTP response.
    case invalidResponse
}
