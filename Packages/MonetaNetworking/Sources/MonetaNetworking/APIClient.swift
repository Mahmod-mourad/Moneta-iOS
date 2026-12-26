import Foundation
import OSLog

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
        try Task.checkCancellation()
        let request = try builder.build(endpoint, requestID: UUID().uuidString)
        var context = RequestContext(method: endpoint.method, requiresAuth: endpoint.requiresAuth)
        let answer: HTTPResponse
        do {
            // Read once, before the first attempt, so that no retry can belong to the next person.
            if endpoint.requiresAuth { context.session = try await tokenStore?.currentAccess()?.session }
            answer = try await handler.handle(request, context: context)
        } catch {
            throw TransportErrors.normalize(error)
        }
        return try ResponseValidator.decode(answer, as: Response.self)
    }
}
