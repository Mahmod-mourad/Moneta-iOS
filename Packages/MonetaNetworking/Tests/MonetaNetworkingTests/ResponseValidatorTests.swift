import Foundation
@testable import MonetaNetworking
import Testing

struct ResponseValidatorTests {
    private struct Profile: Decodable, Sendable, Equatable {
        let id: String
        let displayName: String
    }

    private struct Stamped: Decodable, Sendable {
        let bookedAt: Date
    }

    private func response(_ status: Int, _ json: String = "", headers: [String: String] = [:]) -> HTTPResponse {
        HTTPResponse(status: status, headers: headers, data: Data(json.utf8))
    }

    // MARK: The status table

    @Test(arguments: [
        (400, APIError.validation(status: 400, code: nil)),
        (422, APIError.validation(status: 422, code: nil)),
        (401, APIError.unauthorized),
        (403, APIError.forbidden),
        (404, APIError.notFound),
        (409, APIError.conflict(code: nil)),
        (429, APIError.rateLimited(retryAfter: nil)),
        (500, APIError.server(status: 500)),
        (502, APIError.server(status: 502)),
        (503, APIError.server(status: 503)),
        (599, APIError.server(status: 599)),
        (405, APIError.unexpectedStatus(405)),
        (410, APIError.unexpectedStatus(410)),
        (418, APIError.unexpectedStatus(418)),
        (301, APIError.unexpectedStatus(301)),
        (304, APIError.unexpectedStatus(304)),
        (600, APIError.unexpectedStatus(600)),
        (0, APIError.unexpectedStatus(0))
    ])
    func mapsEveryFailureStatus(status: Int, expected: APIError) {
        // The message is ignored on purpose: an error page must never become data or text on screen.
        // This code has capitals and a space, so it is not kept either.
        let body = #"{"error":{"code":"Not A Code","message":"server said this","requestId":"r"}}"#
        #expect(ResponseValidator.error(for: response(status, body)) == expected)
        #expect(throws: expected) {
            try ResponseValidator.decode(response(status, body), as: Profile.self)
        }
    }

    // MARK: The server's error code

    @Test(arguments: [(400, "invalid_request"), (422, "insufficient_funds")])
    func keepsAWellFormedCodeOnValidation(status: Int, code: String) {
        let body = #"{"error":{"code":"\#(code)","message":"Not enough money, Layla","requestId":"r"}}"#
        #expect(ResponseValidator.error(for: response(status, body)) == .validation(status: status, code: code))
    }

    @Test func keepsTheCodeOnAConflict() {
        let body = #"{"error":{"code":"balance_changed","message":"m","requestId":"r"}}"#
        #expect(ResponseValidator.error(for: response(409, body)) == .conflict(code: "balance_changed"))
    }

    @Test(arguments: [
        "", "not json", "{}", #"{"error":"flat"}"#, #"{"error":{"code":42}}"#, #"{"error":{"code":""}}"#,
        #"{"error":{"code":"UPPER"}}"#, #"{"error":{"code":"has space"}}"#, #"{"error":{"code":"line\nbreak"}}"#,
        #"{"error":{"code":"a_code_that_is_much_too_long_to_be_a_real_one_ok"}}"#
    ])
    func dropsACodeThatIsMissingOrOdd(body: String) {
        #expect(ResponseValidator.error(for: response(422, body)) == .validation(status: 422, code: nil))
    }

    @Test(arguments: [200, 201, 202, 204, 299])
    func everyTwoHundredStatusIsASuccess(status: Int) throws {
        let json = #"{"id":"u1","displayName":"Layla"}"#
        let value = try ResponseValidator.decode(response(status, json), as: Profile.self)
        #expect(value == Profile(id: "u1", displayName: "Layla"))
    }

    // MARK: Decoding

    @Test(arguments: [
        "",
        "not json",
        #"{"id":"u1"}"#,
        #"{"id":1,"displayName":"x"}"#,
        "[]"
    ])
    func aBadSuccessBodyIsADecodingError(json: String) {
        #expect(throws: APIError.decoding) {
            try ResponseValidator.decode(response(200, json), as: Profile.self)
        }
    }

    @Test(arguments: [204, 200])
    func anEmptyResponseTypeAcceptsAnEmptyBody(status: Int) throws {
        let value = try ResponseValidator.decode(response(status), as: EmptyResponse.self)
        #expect(value == EmptyResponse())
    }

    @Test func anEmptyResponseTypeIgnoresAnyBody() throws {
        let value = try ResponseValidator.decode(response(200, #"{"anything":true}"#), as: EmptyResponse.self)
        #expect(value == EmptyResponse())
    }

    @Test func anEmptyResponseTypeStillFailsOnAnErrorStatus() {
        #expect(throws: APIError.notFound) {
            try ResponseValidator.decode(response(404), as: EmptyResponse.self)
        }
    }

    @Test func keysAreNotRewritten() {
        // The mock API uses camelCase. A snake_case guess would silently turn this into a failure.
        #expect(throws: APIError.decoding) {
            try ResponseValidator.decode(response(200, #"{"id":"u1","display_name":"x"}"#), as: Profile.self)
        }
    }

    // MARK: Dates

    @Test(arguments: [
        #"{"bookedAt":"2026-12-17T17:14:03.426Z"}"#,
        #"{"bookedAt":"2026-12-17T17:14:03Z"}"#,
        #"{"bookedAt":"2026-12-17T18:14:03.426+01:00"}"#
    ])
    func decodesISO8601WithAndWithoutFractionalSeconds(json: String) throws {
        let value = try ResponseValidator.decode(response(200, json), as: Stamped.self)
        let expected = Date(timeIntervalSince1970: 1_797_527_643)
        #expect(abs(value.bookedAt.timeIntervalSince(expected)) < 1)
    }

    @Test func fractionalSecondsAreKept() throws {
        let value = try ResponseValidator.decode(response(200, #"{"bookedAt":"2026-12-17T17:14:03.426Z"}"#),
                                                 as: Stamped.self)
        #expect(abs(value.bookedAt.timeIntervalSince1970 - 1_797_527_643.426) < 0.001)
    }

    @Test(arguments: ["yesterday", "2026-12-17", "", "1797527643"])
    func aDateThatIsNotISO8601IsADecodingError(text: String) {
        #expect(throws: APIError.decoding) {
            try ResponseValidator.decode(response(200, #"{"bookedAt":"\#(text)"}"#), as: Stamped.self)
        }
    }

    // MARK: Retry-After

    @Test(arguments: [
        ("30", Duration.seconds(30)),
        ("0", Duration.seconds(0)),
        (" 7 ", Duration.seconds(7)),
        ("120", Duration.seconds(120))
    ])
    func readsRetryAfterInSeconds(header: String, expected: Duration) {
        let result = ResponseValidator.error(for: response(429, headers: ["Retry-After": header]))
        #expect(result == .rateLimited(retryAfter: expected))
    }

    @Test(arguments: ["-5", "abc", "1.5", "Wed, 21 Oct 2026 07:28:00 GMT", "", "99999999999999999999999", "٣"])
    func ignoresRetryAfterValuesItCannotUse(header: String) {
        let result = ResponseValidator.error(for: response(429, headers: ["Retry-After": header]))
        #expect(result == .rateLimited(retryAfter: nil))
    }

    @Test func retryAfterIsFoundWhateverTheHeaderCase() {
        for name in ["retry-after", "RETRY-AFTER", "Retry-After"] {
            let result = ResponseValidator.error(for: response(429, headers: [name: "9"]))
            #expect(result == .rateLimited(retryAfter: .seconds(9)))
        }
    }
}
