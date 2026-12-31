import Foundation
@testable import MonetaNetworking
import Testing

struct RequestBuilderTests {
    private struct LoginBody: Encodable, Sendable {
        let email: String
        let password: String
    }

    private func makeBuilder(
        base: String = "http://localhost:3000",
        timeout: Duration = .seconds(10)
    ) throws -> RequestBuilder {
        try RequestBuilder(baseURL: #require(URL(string: base)), defaultTimeout: timeout)
    }

    // MARK: Basics

    @Test func buildsASimpleGet() throws {
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.get("/me"), requestID: "req-1")
        #expect(request.url?.absoluteString == "http://localhost:3000/me")
        #expect(request.httpMethod == "GET")
        #expect(request.httpBody == nil)
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == nil)
        #expect(request.value(forHTTPHeaderField: "X-Request-ID") == "req-1")
    }

    @Test func beginsATraceWithTheDigitsOfTheRequestID() throws {
        let id = "0B2F6C1E-1111-4222-8333-444455556666"
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.get("/me"), requestID: id)
        #expect(
            request.value(forHTTPHeaderField: "traceparent")
                == "00-0b2f6c1e111142228333444455556666-8333444455556666-01"
        )
    }

    @Test func sendsNoTraceForAnIDThatIsNotAUUID() throws {
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.get("/me"), requestID: "req-1")
        #expect(request.value(forHTTPHeaderField: "traceparent") == nil)
    }

    @Test func sendsCustomHeaders() throws {
        let key = "0b2f6c1e-1111-4222-8333-444455556666"
        let endpoint = Endpoint<EmptyResponse>.post("/transfers", headers: ["Idempotency-Key": key])
        let request = try makeBuilder().build(endpoint, requestID: "r")
        #expect(request.value(forHTTPHeaderField: "Idempotency-Key") == key)
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test(arguments: [
        "Authorization", "authorization", "Accept", "Content-Type", "X-Request-ID", "Host", "Content-Length",
        "traceparent"
    ])
    func refusesToReplaceAHeaderTheClientOwns(name: String) {
        let endpoint = Endpoint<EmptyResponse>.post("/x", headers: [name: "bad"])
        #expect(throws: APIError.invalidRequest) { try makeBuilder().build(endpoint, requestID: "r") }
    }

    @Test(arguments: [
        ("", "v"), ("Bad Name", "v"), ("Bad:Name", "v"), ("Name", "line\r\nInjected: yes"), ("Name", "nul\u{0}")
    ])
    func refusesAMalformedHeader(name: String, value: String) {
        let endpoint = Endpoint<EmptyResponse>.post("/x", headers: [name: value])
        #expect(throws: APIError.invalidRequest) { try makeBuilder().build(endpoint, requestID: "r") }
    }

    @Test func neverAddsAnAuthorizationHeader() throws {
        // The auth interceptor owns that header. The builder must not leak or invent one.
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.get("/me"), requestID: "r")
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
    }

    @Test(arguments: [
        ("http://localhost:3000", "http://localhost:3000/me"),
        ("http://localhost:3000/", "http://localhost:3000/me"),
        ("https://api.example.com/v1", "https://api.example.com/v1/me"),
        ("https://api.example.com/v1/", "https://api.example.com/v1/me")
    ])
    func joinsTheBaseAndThePath(base: String, expected: String) throws {
        let request = try makeBuilder(base: base).build(Endpoint<EmptyResponse>.get("/me"), requestID: "r")
        #expect(request.url?.absoluteString == expected)
    }

    // MARK: Path

    @Test func percentEncodesPathCharactersThatWouldChangeTheMeaning() throws {
        let endpoint = Endpoint<EmptyResponse>.get("/accounts/a b?x#y/transactions")
        let request = try makeBuilder().build(endpoint, requestID: "r")
        #expect(request.url?.absoluteString == "http://localhost:3000/accounts/a%20b%3Fx%23y/transactions")
    }

    @Test(arguments: ["me", "", "/a/../b", "/..", "/a/./b"])
    func rejectsUnsafePaths(path: String) {
        #expect(throws: APIError.invalidRequest) {
            try makeBuilder().build(Endpoint<EmptyResponse>.get(path), requestID: "r")
        }
    }

    // MARK: Query

    @Test func appendsQueryItemsInOrder() throws {
        var endpoint = Endpoint<EmptyResponse>.get("/accounts/1/transactions")
        endpoint.query = [URLQueryItem(name: "limit", value: "50"), URLQueryItem(name: "cursor", value: "abc")]
        let request = try makeBuilder().build(endpoint, requestID: "r")
        #expect(request.url?.query == "limit=50&cursor=abc")
    }

    @Test func encodesSearchTextSoItCannotChangeTheQuery() throws {
        var endpoint = Endpoint<EmptyResponse>.get("/t")
        endpoint.query = [URLQueryItem(name: "q", value: "a+b&c=d é#")]
        let request = try makeBuilder().build(endpoint, requestID: "r")
        // "+" must be %2B, or the server reads it as a space. "&" and "=" must not split the pair.
        #expect(request.url?.query == "q=a%2Bb%26c%3Dd%20%C3%A9%23")
    }

    @Test func aQueryItemWithoutAValueIsJustItsName() throws {
        var endpoint = Endpoint<EmptyResponse>.get("/t")
        endpoint.query = [URLQueryItem(name: "flag", value: nil)]
        let request = try makeBuilder().build(endpoint, requestID: "r")
        #expect(request.url?.query == "flag")
    }

    @Test func noQueryItemsMeansNoQuestionMark() throws {
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.get("/t"), requestID: "r")
        #expect(request.url?.absoluteString.contains("?") == false)
    }

    // MARK: Body

    @Test func postEncodesAJSONBody() throws {
        let body = LoginBody(email: "demo@moneta.test", password: "not-a-real-password")
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.post("/auth/login", body: body), requestID: "r")
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let data = try #require(request.httpBody)
        let text = try #require(String(bytes: data, encoding: .utf8))
        #expect(text == #"{"email":"demo@moneta.test","password":"not-a-real-password"}"#)
    }

    /// No request of the app sends a date yet. The server reads ISO 8601, and the default of `JSONEncoder` is a number.
    @Test func aDateInABodyIsSentAsText() throws {
        struct Booking: Encodable, Sendable { let at: Date }
        let body = Booking(at: Date(timeIntervalSince1970: 1_798_156_800))
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.post("/t", body: body), requestID: "r")
        #expect(request.httpBody == Data(#"{"at":"2026-12-25T00:00:00Z"}"#.utf8))
    }

    @Test func aPostWithoutABodyHasNoContentType() throws {
        let request = try makeBuilder().build(Endpoint<EmptyResponse>.post("/debug/ping"), requestID: "r")
        #expect(request.httpBody == nil)
        #expect(request.value(forHTTPHeaderField: "Content-Type") == nil)
    }

    @Test(arguments: [HTTPMethod.get, HTTPMethod.head])
    func methodsWithoutABodyRejectOne(method: HTTPMethod) {
        var endpoint = Endpoint<EmptyResponse>(method: method, path: "/t")
        endpoint.body = LoginBody(email: "a@b.c", password: "x")
        #expect(throws: APIError.invalidRequest) {
            try makeBuilder().build(endpoint, requestID: "r")
        }
    }

    @Test func aBodyThatCannotBeEncodedIsRejected() {
        struct Broken: Encodable, Sendable { let value: Double }
        let endpoint = Endpoint<EmptyResponse>.post("/t", body: Broken(value: .nan))
        #expect(throws: APIError.invalidRequest) {
            try makeBuilder().build(endpoint, requestID: "r")
        }
    }

    // MARK: Timeout

    @Test func usesTheDefaultTimeout() throws {
        let request = try makeBuilder(timeout: .seconds(10)).build(Endpoint<EmptyResponse>.get("/t"), requestID: "r")
        #expect(request.timeoutInterval == 10)
    }

    @Test func anEndpointCanOverrideTheTimeout() throws {
        var endpoint = Endpoint<EmptyResponse>.get("/t")
        endpoint.timeout = .milliseconds(1500)
        let request = try makeBuilder().build(endpoint, requestID: "r")
        #expect(request.timeoutInterval == 1.5)
    }
}
