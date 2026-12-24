import Foundation
@testable import MonetaNetworking
import Synchronization

/// A transport that behaves like a server with one valid access token: it answers 204 for that
/// token and 401 for any other. It remembers every request and how many 401s it sent.
final class FakeAuthServer: HTTPTransport {
    private struct State {
        var validToken: String?
        var override: Int?
        var authorizations: [String?] = []
        var rejected = 0
        var beforeNextAnswer: (@Sendable () async throws -> Void)?
    }

    private let state: Mutex<State>

    /// - Parameters:
    ///   - validToken: The access token the server accepts. `nil` rejects everything.
    ///   - override: A status to answer with no matter what (for example 403 or 500).
    init(validToken: String? = "access-1", override: Int? = nil) {
        state = Mutex(State(validToken: validToken, override: override))
    }

    var authorizations: [String?] { state.withLock { $0.authorizations } }
    var rejected: Int { state.withLock { $0.rejected } }
    var requestCount: Int { state.withLock { $0.authorizations.count } }

    /// Something that happens while the next request is on its way.
    func beforeNextAnswer(_ action: @escaping @Sendable () async throws -> Void) {
        state.withLock { $0.beforeNextAnswer = action }
    }

    func accept(_ token: String?) {
        state.withLock { $0.validToken = token }
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        if let action = state.withLock({ state in
            defer { state.beforeNextAnswer = nil }
            return state.beforeNextAnswer
        }) { try await action() }
        let status: Int = state.withLock { state in
            let header = request.value(forHTTPHeaderField: "Authorization")
            state.authorizations.append(header)
            if let override = state.override { return override }
            if let token = state.validToken, header == "Bearer \(token)" { return 204 }
            state.rejected += 1
            return 401
        }
        return HTTPResponse(status: status)
    }
}
