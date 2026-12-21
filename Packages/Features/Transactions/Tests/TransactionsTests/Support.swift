import Core
import Foundation
import MonetaNetworking
import Synchronization
@testable import Transactions

func row(_ id: String, at minute: Int, account: String = "a", summary: String = "Coffee") -> Transaction {
    Transaction(
        id: id,
        accountID: account,
        bookedAt: Date(timeIntervalSince1970: Double(minute) * 60),
        summary: summary,
        merchant: "Cafe",
        category: "Dining",
        amount: Money(minorUnits: -250, currency: .eur)
    )
}

/// A bank with a history per account that pages and searches like the real one.
final class FakeBank: HTTPTransport {
    private struct State {
        var rows: [String: [Int]] = [:]
        var failure: URLError.Code?
        var requests: [String] = []
    }

    private let state = Mutex(State())
    let pageSize: Int

    init(pageSize: Int = 3) {
        self.pageSize = pageSize
    }

    /// The minutes at which the account has a transaction.
    func set(_ minutes: [Int], for account: String) {
        state.withLock { $0.rows[account] = minutes.sorted(by: >) }
    }

    func fail(_ code: URLError.Code?) {
        state.withLock { $0.failure = code }
    }

    var requests: [String] { state.withLock { $0.requests } }

    var client: APIClient {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return APIClient(configuration: configuration, transport: self)
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        guard let url = request.url else { throw URLError(.badURL) }
        let account = url.pathComponents[2]
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let cursor = items.first { $0.name == "cursor" }?.value.flatMap(Int.init)
        let (rows, failure) = state.withLock { state in
            state.requests.append(url.absoluteString)
            return (state.rows[account] ?? [], state.failure)
        }
        if let failure { throw URLError(failure) }
        let older = rows.filter { $0 < cursor ?? .max }
        let page = Array(older.prefix(pageSize))
        let next = older.count > page.count ? "\"\(page.last ?? 0)\"" : "null"
        let json = page.map { minute in
            let date = Date(timeIntervalSince1970: Double(minute) * 60)
                .formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            return """
            {"id":"\(account)-\(minute)","accountId":"\(account)","bookedAt":"\(date)","description":"Row \(minute)",\
            "merchant":"Shop","category":"Dining","amount":"-1.00","currency":"EUR"}
            """
        }
        let body = "{\"items\":[\(json.joined(separator: ","))],\"nextCursor\":\(next)}"
        return HTTPResponse(status: 200, data: Data(body.utf8))
    }
}
