import Core
import Foundation
import MonetaNetworking
import Sync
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
        /// Rows whose amount (and currency) the bank sends in a form the app cannot read.
        var unreadable: [String: [Int: (amount: String, currency: String)]] = [:]
        var failure: URLError.Code?
        var requests: [String] = []
        var holdsCursorRequests = false
        var held: CheckedContinuation<Void, Never>?
    }

    private let state = Mutex(State())
    let notes = FakeNotes()
    let pageSize: Int

    init(pageSize: Int = 3) {
        self.pageSize = pageSize
    }

    /// The minutes at which the account has a transaction.
    func set(_ minutes: [Int], for account: String) {
        state.withLock { $0.rows[account] = minutes.sorted(by: >) }
    }

    /// Makes the bank send these rows with an `amount` or `currency` the app must refuse.
    func corrupt(_ minutes: [Int], for account: String, amount: String = "-1.00", currency: String = "EUR") {
        state.withLock { state in
            for minute in minutes { state.unreadable[account, default: [:]][minute] = (amount, currency) }
        }
    }

    func fail(_ code: URLError.Code?) {
        state.withLock { $0.failure = code }
    }

    var requests: [String] { state.withLock { $0.requests } }

    /// The next request for an older page waits for `release()`. Its answer is made first, so it
    /// describes the history as it was when the request was sent.
    func holdNextOlderPage() {
        state.withLock { $0.holdsCursorRequests = true }
    }

    var isHolding: Bool { state.withLock { $0.held != nil } }

    func release() {
        state.withLock { $0.held.take() }?.resume()
    }

    private func waitIfHeld(_ isOlderPage: Bool) async {
        guard isOlderPage else { return }
        await withCheckedContinuation { continuation in
            let held = state.withLock { state in
                guard state.holdsCursorRequests else { return false }
                (state.holdsCursorRequests, state.held) = (false, continuation)
                return true
            }
            if !held { continuation.resume() }
        }
    }

    var client: APIClient {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return APIClient(configuration: configuration, transport: self)
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        guard let url = request.url else { throw URLError(.badURL) }
        if url.path.hasPrefix("/changes") || url.path.hasPrefix("/transactions/") {
            if let failure = state.withLock({ $0.failure }) { throw URLError(failure) }
            return try notes.answer(request, url)
        }
        let account = url.pathComponents[2]
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let cursor = items.first { $0.name == "cursor" }?.value.flatMap(Int.init)
        let (rows, failure, unreadable) = state.withLock { state in
            state.requests.append(url.absoluteString)
            return (state.rows[account] ?? [], state.failure, state.unreadable[account] ?? [:])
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
            "merchant":"Shop","category":"Dining","amount":"\(unreadable[minute]?.amount ?? "-1.00")",\
            "currency":"\(unreadable[minute]?.currency ?? "EUR")"}
            """
        }
        let body = "{\"items\":[\(json.joined(separator: ","))],\"nextCursor\":\(next)}"
        await waitIfHeld(cursor != nil)
        return HTTPResponse(status: 200, data: Data(body.utf8))
    }
}

extension CachedTransactionsRepository {
    /// With a sync of its own, in memory unless the test keeps files.
    init(client: APIClient, storeURL: URL?) {
        let queue = storeURL?.deletingLastPathComponent().appending(path: "queue-\(storeURL?.lastPathComponent ?? "")")
        self.init(client: client, storeURL: storeURL, sync: SyncEngine(url: queue))
    }
}
