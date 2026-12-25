import Foundation

/// What a handler needs to know about the call besides the request itself.
struct RequestContext: Sendable {
    let method: HTTPMethod
    let requiresAuth: Bool
    /// 1 for the first try, 2 for the first retry, and so on.
    var attempt = 1
    /// The session the call was made in. A later attempt must not go out in the session of someone else.
    var session: Int?
}

/// One link in the chain a request travels through. Each link wraps the next, and the last one
/// is the ``TransportHandler``.
protocol RequestHandler: Sendable {
    func handle(_ request: URLRequest, context: RequestContext) async throws -> HTTPResponse
}

/// The end of the chain: it hands the request to the transport.
struct TransportHandler: RequestHandler {
    let transport: any HTTPTransport

    func handle(_ request: URLRequest, context _: RequestContext) async throws -> HTTPResponse {
        try await transport.send(request)
    }
}
