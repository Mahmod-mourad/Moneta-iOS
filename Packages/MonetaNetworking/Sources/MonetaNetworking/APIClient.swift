import Foundation
import OSLog
import Synchronization

/// Sends ``Endpoint``s to the server and returns the decoded answer.
///
/// ```swift
/// let client = APIClient(configuration: APIClientConfiguration(baseURL: serverURL))
/// let profile = try await client.send(Endpoint<Profile>.get("/me"))
/// ```
///
/// Every call has a timeout, can be cancelled, and throws only ``APIError`` or `CancellationError`.
public final class APIClient: Sendable {
    private let builder: RequestBuilder
    private let handler: any RequestHandler
    private let tokenStore: TokenStore?

    /// - Parameters:
    ///   - configuration: The server's address and the timeout, retry and logging settings.
    ///   - transport: What really sends the request. Replace it in tests.
    ///   - tokenStore: The session. With one, requests that need auth carry the access token and
    ///     a 401 triggers a single shared refresh. Without one, `requiresAuth` is ignored.
    public init(
        configuration: APIClientConfiguration,
        transport: any HTTPTransport = URLSessionTransport(),
        tokenStore: TokenStore? = nil
    ) {
        self.tokenStore = tokenStore
        builder = RequestBuilder(baseURL: configuration.baseURL, defaultTimeout: configuration.requestTimeout)
        var chain: any RequestHandler = TransportHandler(transport: transport)
        if let subsystem = configuration.logSubsystem {
            chain = LoggingHandler(next: chain, logger: Logger(subsystem: subsystem, category: "network"))
        }
        if let tokenStore {
            chain = AuthHandler(next: chain, store: tokenStore)
        }
        if configuration.retryPolicy.maxAttempts > 1 {
            chain = RetryHandler(
                next: chain,
                policy: configuration.retryPolicy,
                sleep: configuration.sleep,
                random: configuration.random
            )
        }
        handler = chain
    }

    /// Sends the request and decodes the body as `Response`.
    /// - Throws: ``APIError``, or `CancellationError` when the calling task is cancelled.
    public func send<Response>(_ endpoint: Endpoint<Response>) async throws -> Response {
        let answer = try await answer(to: endpoint)
        return try ResponseValidator.decode(answer, as: Response.self)
    }

    /// Sends the request and hands out the events of the answer (`text/event-stream`) as they arrive.
    ///
    /// The stream ends when the server closes the connection, and throws what ``send(_:)`` would throw. When nobody
    /// reads it any more the request is cancelled. It is never sent again by itself. `timeout` of the endpoint is how
    /// long the server may be silent.
    public func events(_ endpoint: Endpoint<EmptyResponse>) -> AsyncThrowingStream<ServerEvent, any Error> {
        AsyncThrowingStream { continuation in
            let reader = Mutex(EventReader())
            let task = Task {
                do {
                    let answer = try await answer(to: endpoint) { piece in
                        for event in reader.withLock({ $0.read(piece) }) { continuation.yield(event) }
                    }
                    _ = try ResponseValidator.decode(answer, as: EmptyResponse.self)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    private func answer(
        to endpoint: Endpoint<some Any>, onPiece: (@Sendable (Data) -> Void)? = nil
    ) async throws -> HTTPResponse {
        try Task.checkCancellation()
        let accept = onPiece == nil ? "application/json" : "text/event-stream"
        let request = try builder.build(endpoint, requestID: UUID().uuidString, accept: accept)
        var context = RequestContext(method: endpoint.method, requiresAuth: endpoint.requiresAuth)
        context.onPiece = onPiece
        do {
            // Read once, before the first attempt, so that no retry can belong to the next person.
            if endpoint.requiresAuth { context.session = try await tokenStore?.currentAccess()?.session }
            return try await handler.handle(request, context: context)
        } catch {
            throw TransportErrors.normalize(error)
        }
    }
}
