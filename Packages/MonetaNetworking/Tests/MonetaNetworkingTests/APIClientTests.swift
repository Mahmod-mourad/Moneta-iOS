import Foundation
@testable import MonetaNetworking
import Testing

struct APIClientTests {
    private struct Profile: Decodable, Sendable, Equatable {
        let id: String
        let displayName: String
    }

    private struct CustomFailure: Error {}

    private func makeClient(
        _ replies: [FakeTransport.Reply],
        timeout: Duration = .seconds(10)
    ) throws -> (APIClient, FakeTransport) {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.requestTimeout = timeout
        // These tests are about mapping one answer. Retrying is tested in RetryHandlerTests.
        configuration.retryPolicy = .none
        let transport = FakeTransport(replies)
        return (APIClient(configuration: configuration, transport: transport), transport)
    }

    private let profileJSON = #"{"id":"u1","displayName":"Layla"}"#

    // MARK: Success

    @Test func decodesASuccessfulResponse() async throws {
        let (client, transport) = try makeClient([.json(200, profileJSON)])
        let profile = try await client.send(Endpoint<Profile>.get("/me"))
        #expect(profile == Profile(id: "u1", displayName: "Layla"))
        #expect(transport.requests.first?.url?.absoluteString == "http://localhost:3000/me")
    }

    @Test func aNoContentAnswerWorksForEmptyResponse() async throws {
        let (client, _) = try makeClient([.json(204)])
        let value = try await client.send(Endpoint<EmptyResponse>.delete("/session"))
        #expect(value == EmptyResponse())
    }

    @Test func everyRequestGetsItsOwnID() async throws {
        let (client, transport) = try makeClient([.json(200, profileJSON), .json(200, profileJSON)])
        _ = try await client.send(Endpoint<Profile>.get("/me"))
        _ = try await client.send(Endpoint<Profile>.get("/me"))
        let ids = transport.requests.compactMap { $0.value(forHTTPHeaderField: "X-Request-ID") }
        #expect(ids.count == 2)
        #expect(Set(ids).count == 2)
    }

    // MARK: HTTP failures

    @Test(arguments: [
        (404, "", APIError.notFound),
        (500, "", APIError.server(status: 500)),
        (401, "", APIError.unauthorized),
        (429, "12", APIError.rateLimited(retryAfter: .seconds(12)))
    ])
    func mapsFailureStatuses(status: Int, retryAfter: String, expected: APIError) async throws {
        let headers = retryAfter.isEmpty ? [:] : ["Retry-After": retryAfter]
        let (client, _) = try makeClient([.json(status, "{}", headers: headers)])
        await #expect(throws: expected) { try await client.send(Endpoint<Profile>.get("/me")) }
    }

    @Test func aSuccessWithTheWrongBodyIsADecodingError() async throws {
        let (client, _) = try makeClient([.json(200, #"{"unexpected":true}"#)])
        await #expect(throws: APIError.decoding) { try await client.send(Endpoint<Profile>.get("/me")) }
    }

    // MARK: Transport failures

    @Test(arguments: [
        (URLError(.timedOut) as any Error, APIError.timeout),
        (URLError(.notConnectedToInternet) as any Error, APIError.offline),
        (URLError(.secureConnectionFailed) as any Error, APIError.transport(code: -1200)),
        (APIError.invalidResponse as any Error, APIError.invalidResponse),
        (CustomFailure() as any Error, APIError.transport(code: 0))
    ])
    func normalisesWhateverTheTransportThrows(thrown: any Error, expected: APIError) async throws {
        let (client, _) = try makeClient([.failure(thrown)])
        await #expect(throws: expected) { try await client.send(Endpoint<Profile>.get("/me")) }
    }

    @Test(arguments: [CancellationError() as any Error, URLError(.cancelled) as any Error])
    func cancellationIsNeverAnAPIError(thrown: any Error) async throws {
        let (client, _) = try makeClient([.failure(thrown)])
        await #expect(throws: CancellationError.self) { try await client.send(Endpoint<Profile>.get("/me")) }
    }

    // MARK: Cancellation

    @Test func cancellingWhileWaitingThrowsCancellation() async throws {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let (client, _) = try makeClient([.waitUntilCancelled(onStart: { signal.yield() })])
        let task = Task { try await client.send(Endpoint<Profile>.get("/me")) }
        for await _ in started { break }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test func aCancelledTaskNeverReachesTheTransport() async throws {
        let (client, transport) = try makeClient([.json(200, profileJSON)])
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await client.send(Endpoint<Profile>.get("/me"))
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(transport.requests.isEmpty)
    }

    // MARK: Request building

    @Test func anInvalidEndpointNeverReachesTheTransport() async throws {
        let (client, transport) = try makeClient([.json(200, profileJSON)])
        await #expect(throws: APIError.invalidRequest) { try await client.send(Endpoint<Profile>.get("me")) }
        #expect(transport.requests.isEmpty)
    }

    @Test func theConfiguredTimeoutReachesTheRequest() async throws {
        let (client, transport) = try makeClient(
            [.json(200, profileJSON), .json(200, profileJSON)],
            timeout: .seconds(4)
        )
        _ = try await client.send(Endpoint<Profile>.get("/me"))
        var slow = Endpoint<Profile>.get("/me")
        slow.timeout = .seconds(30)
        _ = try await client.send(slow)
        #expect(transport.requests.map(\.timeoutInterval) == [4, 30])
    }

    @Test func theDefaultTimeoutIsTenSeconds() throws {
        let configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        #expect(configuration.requestTimeout == .seconds(10))
        #expect(configuration.logSubsystem == nil)
    }
}
