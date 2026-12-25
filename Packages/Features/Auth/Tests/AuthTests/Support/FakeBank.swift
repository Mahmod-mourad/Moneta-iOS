@testable import Auth
import Foundation
import MonetaNetworking
import Synchronization

/// A transport that plays the mock bank: sign-in, refresh, sign-out and the profile. It accepts one
/// access token at a time, refuses everything else with 401, and records every request.
final class FakeBank: HTTPTransport {
    struct Config {
        var loginStatus = 200
        var refreshStatus = 200
        var logoutStatus = 204
        var deleteStatus = 204
        var deleteCode = "wrong_password"
        /// A status for `GET /me` no matter what token comes in. `nil` means "check the token".
        var meStatus: Int?
        var validAccessToken = "access-1"
        var memberSince = "2023-03-14"
        /// When set, every request fails with this error before it reaches the "server".
        var networkError: URLError?
        var person = Fixtures.layla
        /// The next answer to `GET /me` waits here. It is about the person who was signed in when it was asked for.
        var nextProfileWaits: AsyncGate?
    }

    private struct State {
        var config: Config
        var requests: [URLRequest] = []
    }

    private let state: Mutex<State>

    init(_ config: Config = Config()) {
        state = Mutex(State(config: config))
    }

    var requests: [URLRequest] { state.withLock { $0.requests } }

    func requests(to path: String) -> [URLRequest] {
        requests.filter { $0.url?.path == path }
    }

    func update(_ change: (inout Config) -> Void) {
        state.withLock { change(&$0.config) }
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let config: Config = state.withLock { state in
            state.requests.append(request)
            defer { if request.url?.path == "/me" { state.config.nextProfileWaits = nil } }
            return state.config
        }
        if let error = config.networkError { throw error }
        switch (request.httpMethod ?? "", request.url?.path ?? "") {
        case ("POST", "/auth/login"):
            return reply(config.loginStatus, pair: "access-1", "refresh-1")
        case ("POST", "/auth/refresh"):
            if config.refreshStatus == 200 { update { $0.validAccessToken = "access-2" } }
            return reply(config.refreshStatus, pair: "access-2", "refresh-2")
        case ("POST", "/auth/logout"):
            return HTTPResponse(status: config.logoutStatus)
        case ("DELETE", "/me"):
            let json = #"{"error":{"code":"\#(config.deleteCode)","message":"m","requestId":"r"}}"#
            return HTTPResponse(status: config.deleteStatus, data: Data(json.utf8))
        case ("GET", "/me"):
            await config.nextProfileWaits?.wait()
            return profile(for: request, config)
        default:
            return HTTPResponse(status: 404)
        }
    }

    private func reply(_ status: Int, pair access: String, _ refresh: String) -> HTTPResponse {
        guard status == 200 else { return HTTPResponse(status: status) }
        let json = #"{"accessToken":"\#(access)","refreshToken":"\#(refresh)","tokenType":"Bearer","expiresIn":120}"#
        return HTTPResponse(status: 200, data: Data(json.utf8))
    }

    private func profile(for request: URLRequest, _ config: Config) -> HTTPResponse {
        let header = request.value(forHTTPHeaderField: "Authorization")
        let status = config.meStatus ?? (header == "Bearer \(config.validAccessToken)" ? 200 : 401)
        guard status == 200 else { return HTTPResponse(status: status) }
        let json = """
        {"id":"\(config.person.id)","email":"\(config.person.email)","displayName":"\(config.person.displayName)",
        "memberSince":"\(config.memberSince)"}
        """
        return HTTPResponse(status: 200, data: Data(json.utf8))
    }
}
