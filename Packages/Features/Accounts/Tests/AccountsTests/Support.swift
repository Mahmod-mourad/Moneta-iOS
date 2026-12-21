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

    var client: APIClient {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return APIClient(configuration: configuration, transport: self)
    }
}

let twoAccounts = """
{"items":[
{"id":"a","name":"Main","type":"current","currency":"EUR","balance":"100.00"},
{"id":"b","name":"Travel","type":"travel","currency":"USD","balance":"10.50"}
]}
"""
