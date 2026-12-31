import Foundation

/// One call to the server: where it goes, what it sends and what type it expects back.
///
/// Create one with ``get(_:query:requiresAuth:timeout:)``, ``post(_:body:headers:requiresAuth:timeout:)``
/// or ``delete(_:requiresAuth:timeout:)``, then change any property you need.
///
/// ```swift
/// var search = Endpoint<TransactionPage>.get("/accounts/\(id)/transactions")
/// search.query = [URLQueryItem(name: "q", value: text)]
/// ```
public struct Endpoint<Response: Decodable & Sendable>: Sendable {
    public var method: HTTPMethod

    /// The path, starting with `/`. Write it as plain text: characters that would change its
    /// meaning (`?`, `#`, spaces) are percent-encoded for you. Do not pre-encode it.
    public var path: String

    /// Query items, added in order. Values are percent-encoded, including `+` and `&`.
    public var query: [URLQueryItem] = []

    /// The body, sent as JSON. Only methods that allow a body may set it.
    public var body: (any Encodable & Sendable)?

    /// Extra headers, for example `Idempotency-Key`. The client owns `Authorization`, `Accept`,
    /// `Content-Type`, `X-Request-ID`, `traceparent`, `Host` and `Content-Length`: naming one makes the
    /// call fail with ``APIError/invalidRequest`` instead of being silently ignored.
    public var headers: [String: String] = [:]

    /// Whether the request needs a signed-in session. Login and refresh set this to `false`.
    public var requiresAuth = true

    /// Overrides the client's default timeout for this call.
    public var timeout: Duration?

    public init(method: HTTPMethod, path: String) {
        self.method = method
        self.path = path
    }

    public static func get(
        _ path: String,
        query: [URLQueryItem] = [],
        requiresAuth: Bool = true,
        timeout: Duration? = nil
    ) -> Endpoint {
        var endpoint = Endpoint(method: .get, path: path)
        endpoint.query = query
        endpoint.requiresAuth = requiresAuth
        endpoint.timeout = timeout
        return endpoint
    }

    public static func post(
        _ path: String,
        body: (any Encodable & Sendable)? = nil,
        headers: [String: String] = [:],
        requiresAuth: Bool = true,
        timeout: Duration? = nil
    ) -> Endpoint {
        var endpoint = Endpoint(method: .post, path: path)
        endpoint.body = body
        endpoint.headers = headers
        endpoint.requiresAuth = requiresAuth
        endpoint.timeout = timeout
        return endpoint
    }

    public static func delete(
        _ path: String,
        requiresAuth: Bool = true,
        timeout: Duration? = nil
    ) -> Endpoint {
        var endpoint = Endpoint(method: .delete, path: path)
        endpoint.requiresAuth = requiresAuth
        endpoint.timeout = timeout
        return endpoint
    }
}
