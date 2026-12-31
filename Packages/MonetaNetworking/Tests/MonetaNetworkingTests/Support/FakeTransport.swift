import Foundation
@testable import MonetaNetworking
import Synchronization

/// A scripted `HTTPTransport`: it answers with the next reply in the list and remembers every
/// request it was given.
final class FakeTransport: HTTPTransport {
    enum Reply: Sendable {
        case response(HTTPResponse)
        case failure(any Error)
        /// Waits until the calling task is cancelled. `onStart` runs once the request arrived.
        case waitUntilCancelled(onStart: @Sendable () -> Void)

        static func json(_ status: Int, _ body: String = "", headers: [String: String] = [:]) -> Reply {
            .response(HTTPResponse(status: status, headers: headers, data: Data(body.utf8)))
        }
    }

    private struct State {
        var replies: [Reply]
        var requests: [URLRequest] = []
    }

    private let state: Mutex<State>

    init(_ replies: [Reply]) {
        state = Mutex(State(replies: replies))
    }

    var requests: [URLRequest] { state.withLock { $0.requests } }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let reply: Reply? = state.withLock { state in
            state.requests.append(request)
            return state.replies.isEmpty ? nil : state.replies.removeFirst()
        }
        switch reply {
        case let .response(response): return response
        case let .failure(error): throw error
        case let .waitUntilCancelled(onStart):
            onStart()
            try await Task.sleep(for: .seconds(3600))
            throw APIError.invalidResponse
        case nil: throw ScriptExhausted()
        }
    }

    struct ScriptExhausted: Error {}
}

/// Remembers the pieces of an answer.
final class Pieces: Sendable {
    private let pieces = Mutex<[Data]>([])
    var all: [Data] { pieces.withLock { $0 } }
    func add(_ piece: Data) { pieces.withLock { $0.append(piece) } }
}
