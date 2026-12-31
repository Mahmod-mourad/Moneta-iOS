import Foundation
@testable import MonetaNetworking
import Testing

struct EventStreamTests {
    private let question = Endpoint<EmptyResponse>.post("/questions", requiresAuth: false)

    private func client(_ transport: any HTTPTransport, store: TokenStore? = nil) throws -> APIClient {
        let url = try #require(URL(string: "http://bank.test"))
        return APIClient(configuration: APIClientConfiguration(baseURL: url), transport: transport, tokenStore: store)
    }

    private func names(_ stream: AsyncThrowingStream<ServerEvent, any Error>) async throws -> [String] {
        try await stream.reduce(into: []) { $0.append($1.name) }
    }

    @Test func handsOutTheEventsAndAsksForThem() async throws {
        let transport = FakeTransport([.json(200, "event: step\ndata: {}\n\nevent: answer\ndata: {}\n\n")])
        #expect(try await names(client(transport).events(question)) == ["step", "answer"])
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Accept") == "text/event-stream")
    }

    @Test(arguments: [(404, APIError.notFound), (429, .rateLimited(retryAfter: nil)), (503, .server(status: 503))])
    func anErrorIsTheSameAsForAnyOtherCall(status: Int, expected: APIError) async throws {
        let transport = FakeTransport([.json(status), .json(200)])
        await #expect(throws: expected) { try await names(client(transport).events(question)) }
        #expect(transport.requests.count == 1)
    }

    /// Its events were handed out already, and a second answer would repeat them.
    @Test func isNeverStartedAgainNotEvenAGet() async throws {
        let transport = FakeTransport([.failure(APIError.offline), .json(200)])
        let get = Endpoint<EmptyResponse>.get("/questions", requiresAuth: false)
        await #expect(throws: APIError.offline) { try await names(client(transport).events(get)) }
        #expect(transport.requests.count == 1)
    }

    @Test(.timeLimit(.minutes(1))) func whoeverStopsReadingStopsTheRequest() async throws {
        let (started, start) = AsyncStream.makeStream(of: Void.self)
        let transport = FakeTransport([.waitUntilCancelled { start.yield() }])
        let client = try client(transport)
        let reading = Task { try await names(client.events(question)) }
        for await _ in started { break }
        reading.cancel()
        // An `AsyncThrowingStream` ends without an error for a reader that was cancelled.
        #expect(try await reading.value.isEmpty)
    }

    @Test func theRealTransportHandsOutLinesAndKeepsTheBodyOfAnError() async throws {
        let body = Data("event: answer\ndata: {\"text\":\"أنفقت\"}\n\nrest".utf8)
        let good = StubURLProtocol.register(.response(status: 200, headers: [:], body: body))
        let pieces = Pieces()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let transport = URLSessionTransport(configuration: configuration)
        let answer = try await transport.send(StubURLProtocol.makeRequest(stubID: good)) { pieces.add($0) }
        #expect(answer.status == 200 && answer.data.isEmpty)
        #expect(pieces.all.count == 4)
        #expect(Data(pieces.all.joined()) == body)

        let bad = StubURLProtocol.register(.response(status: 409, headers: [:], body: Data("a\nb".utf8)))
        let refused = try await transport.send(StubURLProtocol.makeRequest(stubID: bad)) { _ in
            Issue.record("A piece of a refused answer")
        }
        #expect(refused.data == Data("a\nb".utf8))
    }
}
