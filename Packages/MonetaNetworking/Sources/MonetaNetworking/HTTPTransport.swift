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

    /// The same for an answer that comes in pieces. `onPiece` gets the body of a 2xx answer as it arrives, and the
    /// response has none then. The body of any other answer is in the response, as usual.
    func send(_ request: URLRequest, onPiece: @Sendable (Data) -> Void) async throws -> HTTPResponse
}

extension HTTPTransport {
    /// For a transport that gets the whole answer at once: it is one piece.
    public func send(_ request: URLRequest, onPiece: @Sendable (Data) -> Void) async throws -> HTTPResponse {
        let answer = try await send(request)
        guard answer.isSuccess else { return answer }
        onPiece(answer.data)
        return HTTPResponse(status: answer.status, headers: answer.headers)
    }
}
