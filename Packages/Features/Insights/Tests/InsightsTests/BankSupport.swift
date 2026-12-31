import Core
import Foundation
import MonetaNetworking
import Synchronization
import Testing
@testable import Insights

/// Answers every question the same way and keeps what it was asked.
final class BankServer: HTTPTransport {
    private let answer: Result<HTTPResponse, APIError>
    private let received = Mutex<[URLRequest]>([])
    var requests: [URLRequest] { received.withLock { $0 } }

    init(_ status: Int = 200, _ body: String = "") {
        answer = .success(HTTPResponse(status: status, headers: [:], data: Data(body.utf8)))
    }

    init(failing error: APIError) { answer = .failure(error) }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        received.withLock { $0.append(request) }
        return try answer.get()
    }

    func assistant() throws -> RemoteBankAssistant {
        let url = try #require(URL(string: "http://bank.test"))
        return RemoteBankAssistant(client: APIClient(
            configuration: APIClientConfiguration(baseURL: url), transport: self
        ))
    }
}

func answerEvent(_ cards: String, text: String = #""Here you are.""#) -> String {
    "event: answer\ndata: {\"text\":\(text),\"cards\":[\(cards)]}\n\n"
}

func money(_ text: String, _ currency: Currency = .eur) -> Money {
    Money(decimalString: text, currency: currency) ?? Money(amount: -1, currency: currency)
}

let oneBalance = BankFigures.balances(
    accounts: [BankAccountBalance(name: "Main Account", balance: money("4820.35"))], totals: [money("4820.35")]
)
