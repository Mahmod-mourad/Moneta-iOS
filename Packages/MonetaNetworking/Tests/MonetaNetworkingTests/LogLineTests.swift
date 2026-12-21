import Foundation
@testable import MonetaNetworking
import Testing

struct LogLineTests {
    private let secrets = ["eyJ-secret-token-value", "hunter2-password", "needle-search-text", "demo@moneta.test"]

    private func hostileRequest() throws -> URLRequest {
        guard let url =
            URL(string: "http://localhost:3000/accounts/acc_main/transactions?q=needle-search-text&cursor=abc")
        else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer eyJ-secret-token-value", forHTTPHeaderField: "Authorization")
        request.setValue("req-42", forHTTPHeaderField: "X-Request-ID")
        request.httpBody = Data(#"{"email":"demo@moneta.test","password":"hunter2-password"}"#.utf8)
        return request
    }

    @Test func keepsOnlyWhatIsSafeToLog() throws {
        let line = try LogLine.make(
            request: hostileRequest(),
            attempt: 2,
            outcome: .status(200),
            elapsed: .milliseconds(37)
        )
        #expect(line.requestID == "req-42")
        #expect(line.method == "POST")
        #expect(line.path == "/accounts/acc_main/transactions")
        #expect(line.attempt == 2)
        #expect(line.durationMilliseconds == 37)
        #expect(line.outcome == .status(200))
    }

    @Test func neverContainsATokenABodyOrAQueryValue() throws {
        let line = try LogLine.make(request: hostileRequest(), attempt: 1, outcome: .status(401), elapsed: .zero)
        let everything = String(describing: line) + line.outcomeText
        for secret in secrets {
            #expect(!everything.contains(secret), "the log line leaked \(secret)")
        }
        #expect(!everything.contains("cursor"))
        #expect(!everything.contains("Authorization"))
    }

    @Test func aMissingRequestIDIsMarked() throws {
        var request = try hostileRequest()
        request.setValue(nil, forHTTPHeaderField: "X-Request-ID")
        let line = LogLine.make(request: request, attempt: 1, outcome: .status(200), elapsed: .zero)
        #expect(line.requestID == "-")
    }

    @Test(arguments: [
        (Duration.milliseconds(0), 0),
        (.milliseconds(1), 1),
        (.microseconds(1499), 1),
        (.microseconds(1500), 2),
        (.seconds(2), 2000)
    ])
    func roundsDurationToWholeMilliseconds(elapsed: Duration, expected: Int) throws {
        let line = try LogLine.make(request: hostileRequest(), attempt: 1, outcome: .status(200), elapsed: elapsed)
        #expect(line.durationMilliseconds == expected)
    }

    // MARK: Failures

    @Test(arguments: [
        (APIError.timeout as any Error, "timeout"),
        (APIError.offline as any Error, "offline"),
        (APIError.transport(code: -1200) as any Error, "transport"),
        (CancellationError() as any Error, "cancelled"),
        (URLError(.badURL) as any Error, "other")
    ])
    func namesAFailureByKindOnly(error: any Error, kind: String) {
        #expect(LogLine.Outcome.failure(of: error) == .failure(kind: kind))
    }

    @Test func outcomeTextShowsTheStatusOrTheKind() {
        #expect(LogLine.Outcome.status(404).text == "404")
        #expect(LogLine.Outcome.failure(kind: "timeout").text == "failed(timeout)")
    }

    @Test func kindsCarryNoDetail() {
        #expect(APIError.server(status: 500).kind == APIError.server(status: 503).kind)
        #expect(APIError.rateLimited(retryAfter: .seconds(9)).kind == APIError.rateLimited(retryAfter: nil).kind)
        let samples: [APIError] = [
            .invalidRequest, .validation(status: 400, code: nil), .unauthorized, .sessionExpired, .forbidden, .notFound,
            .conflict(code: nil), .rateLimited(retryAfter: nil), .server(status: 500), .unexpectedStatus(418),
            .decoding,
            .timeout, .offline, .transport(code: -1), .invalidResponse
        ]
        let kinds = samples.map(\.kind)
        #expect(Set(kinds).count == samples.count)
        #expect(kinds.allSatisfy { $0.allSatisfy(\.isLetter) })
    }
}
