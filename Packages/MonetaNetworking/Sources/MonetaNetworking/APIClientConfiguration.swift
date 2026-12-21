import Foundation

/// Settings for an ``APIClient``.
public struct APIClientConfiguration: Sendable {
    /// The server address. A path on it, such as `https://host/v1`, is kept and requests are added after it.
    public var baseURL: URL

    /// How long to wait for the server to answer one request. An ``Endpoint`` can override it.
    public var requestTimeout: Duration = .seconds(10)

    /// The `os.Logger` subsystem for one log line per request, or `nil` for no logging.
    /// The line has the method, path, status, time and attempt. Never headers, bodies, query values or tokens.
    public var logSubsystem: String?

    public init(baseURL: URL) {
        self.baseURL = baseURL
    }
}
