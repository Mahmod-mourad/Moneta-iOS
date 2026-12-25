import Core
import Foundation
import MonetaNetworking
import Synchronization
@testable import Accounts

func amount(_ text: String, _ currency: Currency = .eur) -> Money {
    Money(decimalString: text, currency: currency) ?? Money(amount: -999_999, currency: currency)
}

func account(_ id: String, _ balance: String, _ currency: Currency = .eur) -> Account {
    Account(id: id, name: id, kind: .current, balance: amount(balance, currency))
}

/// A server whose next answer the test sets.
final class FakeServer: HTTPTransport {
    private let answer: Mutex<Result<HTTPResponse, URLError>>

    init(json: String = #"{"items":[]}"#) {
        answer = Mutex(.success(HTTPResponse(status: 200, data: Data(json.utf8))))
    }

    func respond(json: String, status: Int = 200) {
        answer.withLock { $0 = .success(HTTPResponse(status: status, data: Data(json.utf8))) }
    }

    func fail(_ code: URLError.Code) {
        answer.withLock { $0 = .failure(URLError(code)) }
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        try answer.withLock { $0 }.get()
    }

    var client: APIClient { APIClient(self) }
}

private extension APIClient {
    /// Asks once.
    convenience init(_ transport: any HTTPTransport) {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        self.init(configuration: configuration, transport: transport)
    }
}

/// A server that answers when the test says so, in any order.
final class HeldServer: HTTPTransport {
    private let waiting = Mutex<[CheckedContinuation<String, Never>]>([])

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        let json = await withCheckedContinuation { continuation in waiting.withLock { $0.append(continuation) } }
        return HTTPResponse(status: 200, data: Data(json.utf8))
    }

    var client: APIClient { APIClient(self) }

    /// Returns once this many requests have reached the server.
    func requests(_ count: Int) async {
        while waiting.withLock({ $0.count }) < count { await Task.yield() }
    }

    /// - Parameter request: Counted from 0, in the order in which they arrived.
    func answer(_ request: Int, balance: String) {
        let json = """
        {"items":[{"id":"a","name":"Main","type":"current","currency":"EUR","balance":"\(balance)"}]}
        """
        waiting.withLock { $0[request] }.resume(returning: json)
    }
}

let twoAccounts = """
{"items":[
{"id":"a","name":"Main","type":"current","currency":"EUR","balance":"100.00"},
{"id":"b","name":"Travel","type":"travel","currency":"USD","balance":"10.50"}
]}
"""
