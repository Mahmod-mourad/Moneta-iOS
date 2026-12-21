import Foundation
@testable import MonetaNetworking
import Testing

struct ValueTypeTests {
    // MARK: HTTPMethod

    @Test(arguments: [
        (HTTPMethod.get, "GET", true),
        (HTTPMethod.head, "HEAD", true),
        (HTTPMethod.put, "PUT", true),
        (HTTPMethod.delete, "DELETE", true),
        (HTTPMethod.post, "POST", false),
        (HTTPMethod.patch, "PATCH", false)
    ])
    func methodNamesAndIdempotency(method: HTTPMethod, name: String, idempotent: Bool) {
        #expect(method.rawValue == name)
        #expect(method.isIdempotent == idempotent)
    }

    // MARK: Endpoint

    @Test func factoriesSetTheMethodAndDefaults() {
        let get = Endpoint<EmptyResponse>.get("/a")
        #expect(get.method == .get)
        #expect(get.requiresAuth)
        #expect(get.body == nil)
        #expect(get.query.isEmpty)
        #expect(get.timeout == nil)
        #expect(Endpoint<EmptyResponse>.post("/a").method == .post)
        #expect(Endpoint<EmptyResponse>.delete("/a").method == .delete)
    }

    @Test func authCanBeSwitchedOffForLoginStyleEndpoints() {
        var login = Endpoint<EmptyResponse>.post("/auth/login")
        login.requiresAuth = false
        #expect(login.requiresAuth == false)
    }

    // MARK: HTTPResponse

    @Test func headerLookupIgnoresCase() {
        let response = HTTPResponse(status: 200, headers: ["Content-Type": "application/json"], data: Data())
        #expect(response.header("content-type") == "application/json")
        #expect(response.header("CONTENT-TYPE") == "application/json")
        #expect(response.header("x-missing") == nil)
    }

    // MARK: APIError

    @Test func errorsWithDifferentDetailAreDifferent() {
        #expect(APIError.server(status: 500) != APIError.server(status: 503))
        #expect(APIError.rateLimited(retryAfter: .seconds(1)) != APIError.rateLimited(retryAfter: nil))
        #expect(APIError.unauthorized != APIError.sessionExpired)
    }
}
