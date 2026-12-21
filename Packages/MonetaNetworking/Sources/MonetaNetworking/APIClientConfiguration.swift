import Foundation

/// Settings for an ``APIClient``.
public struct APIClientConfiguration: Sendable {
    /// The server address. A path on it, such as `https://host/v1`, is kept and requests are added after it.
    public var baseURL: URL

    /// How long to wait for the server to answer one request. An ``Endpoint`` can override it.
    public var requestTimeout: Duration = .seconds(10)

    /// When to send a failed request again. Retries only happen for requests that are safe to repeat.
    public var retryPolicy = RetryPolicy()

    /// The `os.Logger` subsystem for one log line per request, or `nil` for no logging.
    /// The line has the method, path, status, time and attempt. Never headers, bodies, query values or tokens.
    public var logSubsystem: String?

    /// How the client waits between retries. Tests replace it so they do not really wait.
    var sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    /// A random number from 0 to 1 for the retry jitter. Tests replace it to get exact delays.
    var random: @Sendable () -> Double = { Double.random(in: 0 ... 1) }

    public init(baseURL: URL) {
        self.baseURL = baseURL
    }
}
