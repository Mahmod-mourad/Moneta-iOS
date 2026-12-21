/// When and how often ``APIClient`` tries a failed request again.
///
/// Only requests that are safe to repeat are retried: `GET`, `HEAD`, `PUT` and `DELETE`. A `POST`
/// is never retried, because a second one could do the same thing twice, such as paying twice.
///
/// A request is retried after a server failure (500, 502, 503, 504), a rate limit (429), a lost
/// connection, or a timeout. Other answers, such as 404 or 422, will not change, so they are not.
///
/// ```swift
/// var configuration = APIClientConfiguration(baseURL: serverURL)
/// configuration.retryPolicy.maxAttempts = 5
/// configuration.retryPolicy = .none   // or turn retrying off
/// ```
public struct RetryPolicy: Sendable, Equatable {
    /// How many times a request is sent in total, the first try included. `1` means never retry.
    public var maxAttempts = 3

    /// The wait before the first retry. Each later wait doubles, up to ``maxDelay``.
    public var baseDelay: Duration = .milliseconds(300)

    /// The longest wait between two tries. It also limits what the server may ask for: if a
    /// `Retry-After` is longer than this, the request is not retried and the caller gets the 429.
    public var maxDelay: Duration = .seconds(4)

    /// How many timeouts may be retried. A server that did not answer in time is unlikely to
    /// answer the second time, and each timeout costs the user the full wait.
    public var timeoutRetries = 1

    public init() {}

    /// Never retry.
    public static let none: RetryPolicy = {
        var policy = RetryPolicy()
        policy.maxAttempts = 1
        return policy
    }()
}
