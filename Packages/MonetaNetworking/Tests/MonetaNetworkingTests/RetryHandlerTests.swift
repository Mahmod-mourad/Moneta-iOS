import Foundation
@testable import MonetaNetworking
import Testing

struct RetryHandlerTests {
    private struct Rig {
        let handler: RetryHandler
        let transport: FakeTransport
        let sleeps: SleepRecorder
        let attempts: AttemptRecorder
    }

    private func makeRig(_ replies: [FakeTransport.Reply], policy: RetryPolicy = RetryPolicy()) -> Rig {
        let transport = FakeTransport(replies)
        let sleeps = SleepRecorder()
        let attempts = AttemptRecorder(next: TransportHandler(transport: transport))
        let handler = RetryHandler(next: attempts, policy: policy, sleep: { try await sleeps.sleep($0) }, random: { 1 })
        return Rig(handler: handler, transport: transport, sleeps: sleeps, attempts: attempts)
    }

    private func request(_ method: HTTPMethod = .get) throws -> (URLRequest, RequestContext) {
        guard let url = URL(string: "http://localhost:3000/accounts") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.setValue("req-1", forHTTPHeaderField: "X-Request-ID")
        return (request, RequestContext(method: method, requiresAuth: true))
    }

    private func send(_ rig: Rig, _ method: HTTPMethod = .get) async throws -> HTTPResponse {
        let (request, context) = try request(method)
        return try await rig.handler.handle(request, context: context)
    }

    // MARK: Recovering

    @Test func retriesAGetUntilItSucceeds() async throws {
        let rig = makeRig([.json(503), .json(503), .json(200, "ok")])
        let response = try await send(rig)
        #expect(response.status == 200)
        #expect(rig.transport.requests.count == 3)
        #expect(rig.attempts.recorded == [1, 2, 3])
        #expect(rig.sleeps.recorded.count == 2)
        #expect(isClose(rig.sleeps.recorded[0], .milliseconds(300)))
        #expect(isClose(rig.sleeps.recorded[1], .milliseconds(600)))
    }

    @Test func everyAttemptSendsTheSameRequestAndID() async throws {
        let rig = makeRig([.json(500), .json(200)])
        _ = try await send(rig)
        let ids = rig.transport.requests.map { $0.value(forHTTPHeaderField: "X-Request-ID") }
        #expect(ids == ["req-1", "req-1"])
    }

    @Test(arguments: [HTTPMethod.get, .head, .put, .delete])
    func retriesTheIdempotentMethods(method: HTTPMethod) async throws {
        let rig = makeRig([.json(503), .json(200)])
        _ = try await send(rig, method)
        #expect(rig.transport.requests.count == 2)
    }

    @Test func retriesAfterAnOfflineErrorThenSucceeds() async throws {
        let rig = makeRig([.failure(APIError.offline), .json(200)])
        let response = try await send(rig)
        #expect(response.status == 200)
        #expect(rig.sleeps.recorded.count == 1)
    }

    @Test func aTimeoutIsRetriedOnceThenSucceeds() async throws {
        let rig = makeRig([.failure(APIError.timeout), .json(200)])
        #expect(try await send(rig).status == 200)
    }

    // MARK: Never retrying

    @Test(arguments: [HTTPMethod.post, .patch])
    func neverRetriesAMethodThatIsNotIdempotent(method: HTTPMethod) async throws {
        let rig = makeRig([.json(503), .json(200)])
        let response = try await send(rig, method)
        #expect(response.status == 503)
        #expect(rig.transport.requests.count == 1)
        #expect(rig.sleeps.recorded.isEmpty)
    }

    @Test func aNonIdempotentMethodAlsoGetsItsFailureBack() async {
        let rig = makeRig([.failure(APIError.offline), .json(200)])
        await #expect(throws: APIError.offline) { try await send(rig, .post) }
        #expect(rig.transport.requests.count == 1)
    }

    @Test(arguments: [400, 401, 403, 404, 409, 422, 501])
    func doesNotRetryAnAnswerThatWillNotChange(status: Int) async throws {
        let rig = makeRig([.json(status), .json(200)])
        #expect(try await send(rig).status == status)
        #expect(rig.transport.requests.count == 1)
    }

    @Test(arguments: [
        APIError.transport(code: -1200) as any Error,
        APIError.invalidResponse as any Error,
        APIError.decoding as any Error
    ])
    func doesNotRetryAnErrorThatWillNotChange(error: any Error) async {
        let rig = makeRig([.failure(error), .json(200)])
        await #expect(throws: APIError.self) { try await send(rig) }
        #expect(rig.transport.requests.count == 1)
    }

    @Test func aPolicyOfOneAttemptSendsOnce() async throws {
        let rig = makeRig([.json(503), .json(200)], policy: .none)
        #expect(try await send(rig).status == 503)
        #expect(rig.transport.requests.count == 1)
    }

    // MARK: Giving up

    @Test func whenTheAttemptsRunOutTheLastAnswerComesBack() async throws {
        let rig = makeRig([.json(503, "a"), .json(502, "b"), .json(500, "c"), .json(200)])
        let response = try await send(rig)
        #expect(response.status == 500)
        #expect(rig.transport.requests.count == 3)
        #expect(rig.sleeps.recorded.count == 2, "no sleep after the last attempt")
    }

    @Test func whenTheAttemptsRunOutTheLastErrorComesBack() async {
        let rig = makeRig([.failure(APIError.offline), .failure(APIError.offline), .failure(APIError.offline)])
        await #expect(throws: APIError.offline) { try await send(rig) }
        #expect(rig.transport.requests.count == 3)
    }

    @Test func aSecondTimeoutStopsEvenWithAttemptsLeft() async {
        var generous = RetryPolicy()
        generous.maxAttempts = 5
        let rig = makeRig([.failure(APIError.timeout), .failure(APIError.timeout), .json(200)], policy: generous)
        await #expect(throws: APIError.timeout) { try await send(rig) }
        #expect(rig.transport.requests.count == 2)
        #expect(rig.sleeps.recorded.count == 1)
    }

    // MARK: Rate limits

    @Test func waitsExactlyAsLongAsTheServerAsked() async throws {
        let rig = makeRig([.json(429, headers: ["Retry-After": "2"]), .json(200)])
        #expect(try await send(rig).status == 200)
        #expect(rig.sleeps.recorded == [.seconds(2)])
    }

    @Test func doesNotRetryWhenTheServerAsksForALongWait() async throws {
        let rig = makeRig([.json(429, headers: ["Retry-After": "30"]), .json(200)])
        let response = try await send(rig)
        #expect(response.status == 429)
        #expect(response.header("retry-after") == "30")
        #expect(rig.transport.requests.count == 1)
    }

    // MARK: Cancellation

    @Test func cancelledByTheTransportIsNeverRetried() async {
        let rig = makeRig([.failure(CancellationError()), .json(200)])
        await #expect(throws: CancellationError.self) { try await send(rig) }
        #expect(rig.transport.requests.count == 1)
    }

    @Test func cancellingDuringTheBackoffStopsAtOnce() async throws {
        let (slept, signal) = AsyncStream<Void>.makeStream()
        let transport = FakeTransport([.json(503), .json(200)])
        let handler = RetryHandler(
            next: TransportHandler(transport: transport),
            policy: RetryPolicy(),
            sleep: { _ in
                signal.yield()
                try await Task.sleep(for: .seconds(3600))
            },
            random: { 1 }
        )
        let (request, context) = try request()
        let task = Task { try await handler.handle(request, context: context) }
        for await _ in slept { break }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(transport.requests.count == 1, "no second attempt after cancelling")
    }

    @Test func aSleepThatIgnoresCancellationStillCannotStartAnotherAttempt() async throws {
        let transport = FakeTransport([.json(503), .json(200)])
        let handler = RetryHandler(
            next: TransportHandler(transport: transport),
            policy: RetryPolicy(),
            sleep: { _ in withUnsafeCurrentTask { $0?.cancel() } },
            random: { 1 }
        )
        let (request, context) = try request()
        let task = Task { try await handler.handle(request, context: context) }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(transport.requests.count == 1)
    }

    // MARK: Through the client

    @Test func theClientRetriesAGetByDefault() async throws {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        let sleeps = SleepRecorder()
        configuration.sleep = { try await sleeps.sleep($0) }
        let transport = FakeTransport([.json(503), .json(503), .json(200, #"{"id":"u1"}"#)])
        let client = APIClient(configuration: configuration, transport: transport)
        struct Reply: Decodable, Sendable { let id: String }
        let reply = try await client.send(Endpoint<Reply>.get("/me"))
        #expect(reply.id == "u1")
        #expect(transport.requests.count == 3)
    }

    @Test func theClientReportsTheLastFailureAfterTheRetries() async throws {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.sleep = { _ in }
        let transport = FakeTransport([.json(503), .json(503), .json(503)])
        let client = APIClient(configuration: configuration, transport: transport)
        await #expect(throws: APIError.server(status: 503)) { try await client.send(Endpoint<EmptyResponse>.get("/me"))
        }
        #expect(transport.requests.count == 3)
    }

    @Test func theClientNeverRetriesAPost() async throws {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.sleep = { _ in }
        let transport = FakeTransport([.json(503), .json(200)])
        let client = APIClient(configuration: configuration, transport: transport)
        await #expect(throws: APIError.server(status: 503)) {
            try await client.send(Endpoint<EmptyResponse>.post("/pay"))
        }
        #expect(transport.requests.count == 1)
    }

    @Test func retryCanBeSwitchedOffInTheConfiguration() async throws {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.retryPolicy = .none
        let transport = FakeTransport([.json(503), .json(200)])
        let client = APIClient(configuration: configuration, transport: transport)
        await #expect(throws: APIError.server(status: 503)) { try await client.send(Endpoint<EmptyResponse>.get("/me"))
        }
        #expect(transport.requests.count == 1)
    }
}
