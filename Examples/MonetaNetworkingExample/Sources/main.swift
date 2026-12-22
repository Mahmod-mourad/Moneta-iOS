// Shows the client end to end with no server: a stub transport plays the bank.
// Run it with: cd Examples/MonetaNetworkingExample && swift run
import Foundation
import MonetaNetworking
import Synchronization

struct Profile: Decodable, Sendable { let id: String; let name: String }

/// Stands in for the network. It accepts only the "fresh" access token, so the first call gets a 401.
actor StubBank: HTTPTransport {
    private(set) var requests: [String] = []

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let token = request.value(forHTTPHeaderField: "Authorization") ?? "no token"
        requests.append("\(request.httpMethod ?? "?") \(request.url?.path ?? "?") [\(token)]")
        switch (request.url?.path, token) {
        case ("/me", "Bearer fresh"):
            return HTTPResponse(status: 200, data: Data(#"{"id":"u1","name":"Amira"}"#.utf8))
        case ("/me", _):
            return HTTPResponse(status: 401)
        default:
            return HTTPResponse(status: 404, data: Data(#"{"code":"not_found"}"#.utf8))
        }
    }
}

/// Keeps the session in memory. The app uses the Keychain instead.
/// `Mutex` makes the class safe to share, and the compiler checks it (no `@unchecked`).
final class MemoryPersistence: TokenPersistence {
    private let pair = Mutex<TokenPair?>(nil)
    func load() throws -> TokenPair? { pair.withLock { $0 } }
    func save(_ pair: TokenPair) throws { self.pair.withLock { $0 = pair } }
    func clear() throws { pair.withLock { $0 = nil } }
}

let bank = StubBank()
let store = TokenStore(persistence: MemoryPersistence()) { _ in
    TokenPair(accessToken: "fresh", refreshToken: "next-refresh")
}

try await store.startSession(with: TokenPair(accessToken: "old", refreshToken: "first-refresh"))

var configuration = APIClientConfiguration(baseURL: URL(string: "https://bank.example")!)
configuration.retryPolicy = .none
let client = APIClient(configuration: configuration, transport: bank, tokenStore: store)

print("1. A request with an expired token:")
let profile = try await client.send(Endpoint<Profile>.get("/me"))
print("   got \(profile.name) after the client renewed the token on its own")

print("2. A request for something that does not exist:")
do {
    _ = try await client.send(Endpoint<Profile>.get("/missing"))
} catch let error as APIError {
    print("   threw \(error)")
}

print("3. What went over the (fake) wire:")
for line in await bank.requests { print("   \(line)") }
