import Foundation
@testable import MonetaNetworking
import Testing

struct URLSessionTransportTests {
    private func makeTransport() -> URLSessionTransport {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSessionTransport(configuration: configuration)
    }

    private func stubbed(_ stub: StubURLProtocol.Stub, method: String = "GET") throws -> (URLRequest, String) {
        let id = StubURLProtocol.register(stub)
        return try (StubURLProtocol.makeRequest(stubID: id, method: method), id)
    }

    // MARK: Answers

    @Test func returnsStatusHeadersAndBody() async throws {
        let stub = StubURLProtocol.Stub.response(status: 201, headers: ["Retry-After": "7"], body: Data("hello".utf8))
        let (request, _) = try stubbed(stub)
        let response = try await makeTransport().send(request)
        #expect(response.status == 201)
        #expect(response.header("retry-after") == "7")
        #expect(response.data == Data("hello".utf8))
    }

    @Test func anErrorStatusIsAnAnswerNotAnError() async throws {
        let (request, _) = try stubbed(.response(status: 503, headers: [:], body: Data()))
        let response = try await makeTransport().send(request)
        #expect(response.status == 503)
    }

    @Test func sendsTheRequestAsGiven() async throws {
        var (request, id) = try stubbed(.response(status: 200, headers: [:], body: Data()), method: "POST")
        request.httpBody = Data("payload".utf8)
        request.setValue("req-9", forHTTPHeaderField: "X-Request-ID")
        _ = try await makeTransport().send(request)
        let seen = try #require(StubURLProtocol.captured(id))
        #expect(seen.method == "POST")
        #expect(seen.headers["X-Request-ID"] == "req-9")
        #expect(seen.body == Data("payload".utf8))
    }

    // MARK: Failures

    @Test(arguments: [
        (URLError.Code.timedOut, APIError.timeout),
        (.notConnectedToInternet, .offline),
        (.networkConnectionLost, .offline),
        (.cannotConnectToHost, .offline),
        (.cannotFindHost, .offline),
        (.dnsLookupFailed, .offline),
        (.dataNotAllowed, .offline),
        (.secureConnectionFailed, .transport(code: -1200)),
        (.serverCertificateUntrusted, .transport(code: -1202))
    ])
    func mapsNetworkFailures(code: URLError.Code, expected: APIError) async throws {
        let (request, _) = try stubbed(.failure(code))
        await #expect(throws: expected) { try await makeTransport().send(request) }
    }

    @Test func aCancelledURLErrorIsCancellationNotAnAPIError() async throws {
        let (request, _) = try stubbed(.failure(.cancelled))
        await #expect(throws: CancellationError.self) { try await makeTransport().send(request) }
    }

    @Test func aNonHTTPAnswerIsInvalid() async throws {
        let (request, _) = try stubbed(.nonHTTP)
        await #expect(throws: APIError.invalidResponse) { try await makeTransport().send(request) }
    }

    @Test func cancellingTheTaskStopsTheRequest() async throws {
        let (started, signal) = AsyncStream<Void>.makeStream()
        let (request, _) = try stubbed(.hang(onStart: { signal.yield() }))
        let transport = makeTransport()
        let task = Task { try await transport.send(request) }
        for await _ in started { break }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    // MARK: Safety

    @Test(.timeLimit(.minutes(1)))
    func doesNotFollowARedirect() async throws {
        guard let target = URL(string: "http://other.test/elsewhere") else { throw URLError(.badURL) }
        let (request, _) = try stubbed(.redirect(to: target))
        let response = try await makeTransport().send(request)
        // A bearer token must never travel to another address, so the 3xx is returned as is.
        #expect(response.status == 302)
        #expect(response.header("location") == target.absoluteString)
    }

    @Test func theSessionKeepsNothingOnDisk() {
        let configuration = makeTransport().configuration
        #expect(configuration.httpCookieStorage == nil)
        #expect(configuration.urlCache == nil)
        #expect(configuration.requestCachePolicy == .reloadIgnoringLocalCacheData)
        #expect(configuration.timeoutIntervalForResource == 30)
        #expect(configuration.tlsMinimumSupportedProtocolVersion == .TLSv12)
        #expect(configuration.waitsForConnectivity == false)
    }
}
