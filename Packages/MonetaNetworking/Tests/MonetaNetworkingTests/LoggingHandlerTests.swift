import Foundation
@testable import MonetaNetworking
import OSLog
import Testing

/// Reads back what the client really wrote to the unified log, not just what `LogLine` builds.
struct LoggingHandlerTests {
    private struct LoginBody: Encodable, Sendable {
        let email: String
        let password: String
    }

    private let secrets = ["hunter2-password", "needle-search-text", "demo@moneta.test"]

    private func messages(subsystem: String, since start: Date) throws -> [String] {
        let store = try OSLogStore(scope: .currentProcessIdentifier)
        let predicate = NSPredicate(format: "subsystem == %@", subsystem)
        let entries = try store.getEntries(at: store.position(date: start), matching: predicate)
        return entries.compactMap { ($0 as? OSLogEntryLog)?.composedMessage }
    }

    @Test func theLoggedLineHasTheFactsAndNoSecrets() async throws {
        let subsystem = "com.moneta.tests.\(UUID().uuidString)"
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.logSubsystem = subsystem
        let client = APIClient(configuration: configuration, transport: FakeTransport([.json(204)]))

        var endpoint = Endpoint<EmptyResponse>.post(
            "/accounts/acc_main/transactions",
            body: LoginBody(email: "demo@moneta.test", password: "hunter2-password")
        )
        endpoint.query = [URLQueryItem(name: "q", value: "needle-search-text")]

        let start = Date().addingTimeInterval(-1)
        _ = try await client.send(endpoint)

        let lines = try messages(subsystem: subsystem, since: start)
        let line = try #require(lines.first, "nothing was logged")
        #expect(lines.count == 1)
        #expect(line.contains("POST"))
        #expect(line.contains("204"))
        #expect(line.contains("try 1"))
        for secret in secrets {
            #expect(!line.contains(secret), "the log leaked \(secret)")
        }
    }

    @Test func aFailureIsLoggedByKindOnly() async throws {
        let subsystem = "com.moneta.tests.\(UUID().uuidString)"
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.logSubsystem = subsystem
        configuration.retryPolicy = .none
        let transport = FakeTransport([.failure(URLError(.timedOut))])
        let client = APIClient(configuration: configuration, transport: transport)

        let start = Date().addingTimeInterval(-1)
        await #expect(throws: APIError.self) { try await client.send(Endpoint<EmptyResponse>.get("/me")) }

        let line = try #require(try messages(subsystem: subsystem, since: start).first)
        #expect(line.contains("failed("))
    }
}
