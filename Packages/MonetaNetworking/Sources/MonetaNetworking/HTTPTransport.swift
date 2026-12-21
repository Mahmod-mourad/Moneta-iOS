import Foundation

/// Sends one request over the network and returns the raw answer.
///
/// ``URLSessionTransport`` is the real one. Pass your own to ``APIClient`` to test without a network.
///
/// A conforming type should throw ``APIError`` (for example `.timeout` or `.offline`) or
/// `CancellationError`. Anything else is turned into ``APIError/transport(code:)`` by the client.
/// A response with an error status such as 404 is not an error here: return it as is.
public protocol HTTPTransport: Sendable {
    func send(_ request: URLRequest) async throws -> HTTPResponse
}
